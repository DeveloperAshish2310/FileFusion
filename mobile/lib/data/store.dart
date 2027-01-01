import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// The fields the phone may change. Anything else from the server is read only.
const editableFields = {
  'categories': ['title', 'description', 'type', 'is_hidden'],
  'collections': ['name', 'color', 'icon', 'is_hidden'],
  'links': ['title', 'url', 'description', 'tags', 'category', 'is_hidden', 'is_starred'],
  'passwords': ['title', 'username', 'url', 'password', 'notes', 'is_hidden'],
  'tasks': [
    'title', 'notes', 'is_completed', 'is_starred', 'is_hidden', 'due_date', 'remind_at', //
    'repeat_interval', 'collection', 'steps',
  ],
  'files': ['name', 'is_hidden', 'is_starred'],
};

typedef Json = Map<String, dynamic>;

/// One link, task, password and so on.
///
/// [data] is what the phone shows. [base] is the last copy from the server, or
/// null if the server has never had it. Whatever differs still has to be sent.
class Item {
  Item(this.entity, this.uuid, this.data, {this.base, this.deleted = false, this.sent, this.error, this.conflict = false, this.server});

  factory Item.fromRow(Map<String, Object?> row) {
    Json? json(String key) => row[key] == null ? null : jsonDecode(row[key] as String) as Json;
    return Item(
      row['entity'] as String,
      row['uuid'] as String,
      json('data')!,
      base: json('base'),
      deleted: row['deleted'] == 1,
      sent: json('sent'),
      error: row['error'] as String?,
      conflict: row['conflict'] == 1,
      server: json('server'),
    );
  }

  final String entity;
  final String uuid;
  Json data;
  Json? base;
  bool deleted;

  /// A change that was sent but not confirmed. It is resent unchanged, because
  /// the server may already have applied it.
  Json? sent;

  /// Why the server refused the change.
  String? error;

  /// The same thing was changed on the website. [server] is that version, or
  /// null if it was deleted there.
  bool conflict;
  Json? server;

  Map<String, Object?> toRow() => {
    'entity': entity,
    'uuid': uuid,
    'data': jsonEncode(data),
    'base': base == null ? null : jsonEncode(base),
    'deleted': deleted ? 1 : 0,
    'sent': sent == null ? null : jsonEncode(sent),
    'error': error,
    'conflict': conflict ? 1 : 0,
    'server': server == null ? null : jsonEncode(server),
  };

  String text(String field) => (data[field] ?? '').toString();
  bool flag(String field) => data[field] == true;
  String get title => text(entity == 'collections' || entity == 'files' ? 'name' : 'title');
  bool get hidden => flag('is_hidden');
  bool get starred => flag('is_starred');
  bool get needsAttention => conflict || error != null;
  bool get pending => deleted || base == null || sent != null || changedFields.isNotEmpty;

  List<String> get changedFields => [
    for (final field in editableFields[entity]!)
      if (data.containsKey(field) && !sameValue(data[field], base?[field])) field,
  ];

  /// The next change to send.
  Json nextChange() {
    if (deleted) {
      return {'id': _uuid.v4(), 'entity': entity, 'uuid': uuid, 'action': 'delete', 'version': base?['version']};
    }
    final fields = changedFields;
    return {
      'id': _uuid.v4(),
      'entity': entity,
      'uuid': uuid,
      'action': 'save',
      'data': {for (final f in fields) f: data[f]},
      'original': base == null ? null : {for (final f in fields) f: base![f]},
    };
  }

  /// Takes in the server's copy, keeping what was changed on the phone since.
  void merge(Json fresh) {
    final mine = base == null ? <String>[] : changedFields;
    final oldBase = base;
    // The old value stays in base, so if the server's differs it is reported as a conflict when sent
    base = {...fresh, for (final f in mine) f: oldBase![f]};
    data = {...fresh, for (final f in mine) f: data[f]};
  }
}

/// JSON equality, where empty text and null count as the same.
bool sameValue(Object? a, Object? b) {
  if (a is List && b is List) {
    return a.length == b.length && [for (var i = 0; i < a.length; i++) sameValue(a[i], b[i])].every((same) => same);
  }
  if (a is Map && b is Map) {
    return {...a.keys, ...b.keys}.every((key) => sameValue(a[key], b[key]));
  }
  return (a == '' ? null : a) == (b == '' ? null : b);
}

/// A file waiting to be uploaded.
class Upload {
  Upload(this.uuid, this.path, this.name, this.size, {this.hidden = false, this.sentBytes = 0, this.error});

  factory Upload.fromRow(Map<String, Object?> r) => Upload(
    r['uuid'] as String,
    r['path'] as String,
    r['name'] as String,
    r['size'] as int,
    hidden: r['hidden'] == 1,
    sentBytes: r['sent_bytes'] as int,
    error: r['error'] as String?,
  );

  final String uuid, path, name;
  final int size;
  final bool hidden;
  final int sentBytes;
  final String? error;
}

/// A copy of a server file on this phone.
class LocalFile {
  LocalFile(this.uuid, this.path, this.size, this.pinned);
  final String uuid, path;
  final int size;

  /// Pinned files were picked by the user. The rest may be cleared to save space.
  final bool pinned;
}

/// Everything the app knows, in the phone's encrypted database.
class Store extends ChangeNotifier {
  Store(this.db);

  final Database db;
  final Map<String, Map<String, Item>> _items = {for (final e in editableFields.keys) e: {}};
  List<Upload> uploads = [];
  Map<String, LocalFile> localFiles = {};
  Map<String, String> settings = {};

  /// Runs after each edit made on the phone.
  VoidCallback? onLocalChange;

  static Future<void> createTables(Database db, int _) async {
    await db.execute('''CREATE TABLE items (entity TEXT, uuid TEXT, data TEXT NOT NULL, base TEXT, deleted INTEGER NOT NULL DEFAULT 0,
      sent TEXT, error TEXT, conflict INTEGER NOT NULL DEFAULT 0, server TEXT, PRIMARY KEY (entity, uuid))''');
    await db.execute('''CREATE TABLE uploads (uuid TEXT PRIMARY KEY, path TEXT NOT NULL, name TEXT NOT NULL, size INTEGER NOT NULL,
      hidden INTEGER NOT NULL DEFAULT 0, sent_bytes INTEGER NOT NULL DEFAULT 0, error TEXT)''');
    await db.execute('CREATE TABLE local_files (uuid TEXT PRIMARY KEY, path TEXT NOT NULL, size INTEGER NOT NULL, pinned INTEGER NOT NULL, used_at INTEGER NOT NULL)');
    await db.execute('CREATE TABLE settings (name TEXT PRIMARY KEY, value TEXT NOT NULL)');
    await db.execute("INSERT INTO settings VALUES ('sync_lock', '0')");
  }

  Future<void> reload() async {
    final rows = await db.query('items');
    final files = await db.query('local_files');
    uploads = [for (final r in await db.query('uploads')) Upload.fromRow(r)];
    settings = {for (final r in await db.query('settings')) r['name'] as String: r['value'] as String};
    for (final map in _items.values) {
      map.clear();
    }
    for (final row in rows) {
      final item = Item.fromRow(row);
      _items[item.entity]?[item.uuid] = item;
    }
    localFiles = {for (final r in files) r['uuid'] as String: LocalFile(r['uuid'] as String, r['path'] as String, r['size'] as int, r['pinned'] == 1)};
    notifyListeners();
  }

  /// Items to show, newest first.
  List<Item> list(String entity, {bool hidden = false, String search = ''}) {
    final words = search.toLowerCase().split(' ').where((w) => w.isNotEmpty).toList();
    return _items[entity]!.values.where((i) {
      if (i.deleted || (i.hidden && !hidden)) return false;
      if (words.isEmpty) return true;
      // Passwords themselves are never searched
      final haystack = ['title', 'name', 'url', 'description', 'tags', 'username', 'notes'].map(i.text).join(' ').toLowerCase();
      return words.every(haystack.contains);
    }).toList()..sort((a, b) => (b.data['created_at'] ?? '').toString().compareTo((a.data['created_at'] ?? '').toString()));
  }

  Item? find(String entity, String? uuid) {
    final item = _items[entity]?[uuid];
    return item == null || item.deleted ? null : item;
  }

  Iterable<Item> get _all => _items.values.expand((m) => m.values);
  List<Item> get needAttention => _all.where((i) => i.needsAttention).toList();
  int get waiting => _all.where((i) => i.pending).length + uploads.length;

  Future<Item> create(String entity, Json data) async {
    final now = DateTime.now().toString().substring(0, 16);
    final item = Item(entity, _uuid.v4(), {...data, 'created_at': now});
    await db.insert('items', item.toRow());
    await _changed();
    return item;
  }

  /// Reads the row again inside the transaction: a sync may have updated it since it was shown.
  Future<void> _edit(Item item, void Function(Item) change) async {
    await db.transaction((txn) async {
      final current = await readItem(txn, item.entity, item.uuid);
      if (current == null) return;
      change(current);
      current.error = null;
      await writeItem(txn, current);
    });
    await _changed();
  }

  Future<void> edit(Item item, Json changes) => _edit(item, (i) => i.data = {...i.data, ...changes});

  Future<void> delete(Item item) async {
    if (item.base == null && item.sent == null) {
      await db.delete('items', where: 'entity = ? AND uuid = ?', whereArgs: [item.entity, item.uuid]);
      return _changed();
    }
    await _edit(item, (i) => i.deleted = true);
  }

  /// Settles a conflict, or a change the server refused, in favour of the phone or the website.
  Future<void> resolve(Item item, {required bool keepMine}) async {
    await db.transaction((txn) async {
      final i = await readItem(txn, item.entity, item.uuid);
      if (i == null) return;
      final theirs = i.conflict ? i.server : i.base;
      final canKeep = keepMine && !(theirs == null && (i.entity == 'files' || i.deleted));

      if (!canKeep && theirs == null) {
        return deleteItem(txn, i);
      }
      if (canKeep && theirs == null) {
        // Deleted on the website, so it goes back as a new item
        await deleteItem(txn, i);
        final copy = Item(i.entity, _uuid.v4(), i.data);
        await writeItem(txn, copy);
        await _repoint(txn, i, copy.uuid);
        return;
      }
      if (canKeep) {
        final mine = i.changedFields;
        i.data = {...theirs!, for (final f in mine) f: i.data[f]};
      } else {
        i.data = theirs!;
        i.deleted = false;
      }
      i
        ..base = theirs
        ..conflict = false
        ..server = null
        ..sent = null
        ..error = null;
      await writeItem(txn, i);
    });
    await _changed();
  }

  /// Points links and tasks at a category or list that got a new id.
  Future<void> _repoint(DatabaseExecutor txn, Item parent, String newUuid) async {
    final (entity, field) = switch (parent.entity) {
      'categories' => ('links', 'category'),
      'collections' => ('tasks', 'collection'),
      _ => ('', ''),
    };
    for (final row in await txn.query('items', where: 'entity = ?', whereArgs: [entity])) {
      final child = Item.fromRow(row);
      if (child.data[field] == parent.uuid) {
        child.data[field] = newUuid;
        await writeItem(txn, child);
      }
    }
  }

  Future<void> addUpload(String path, String name, int size, {bool hidden = false}) async {
    await db.insert('uploads', {'uuid': _uuid.v4(), 'path': path, 'name': name, 'size': size, 'hidden': hidden ? 1 : 0});
    await _changed();
  }

  Future<void> removeUpload(String uuid) async {
    await db.delete('uploads', where: 'uuid = ?', whereArgs: [uuid]);
    await reload();
  }

  Future<void> retryUpload(String uuid) async {
    await db.update('uploads', {'error': null, 'sent_bytes': 0}, where: 'uuid = ?', whereArgs: [uuid]);
    await _changed();
  }

  Future<void> saveLocalFile(String uuid, String path, int size, {required bool pinned}) async {
    await db.insert('local_files', {
      'uuid': uuid,
      'path': path,
      'size': size,
      'pinned': pinned ? 1 : 0,
      'used_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await reload();
  }

  Future<void> removeLocalFile(String uuid) async {
    await db.delete('local_files', where: 'uuid = ?', whereArgs: [uuid]);
    await reload();
  }

  Future<void> setSetting(String name, String value) async {
    await db.insert('settings', {'name': name, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);
    if (settings[name] == value) return;
    settings[name] = value;
    notifyListeners();
  }

  /// Marked as read on this phone, and not yet on the website.
  List<int> get readNotifications => (jsonDecode(settings['read_notifications'] ?? '[]') as List).cast<int>();

  Future<void> setReadNotifications(Iterable<int> ids) => setSetting('read_notifications', jsonEncode(ids.toList()));

  Future<void> clear() async {
    for (final table in ['items', 'uploads', 'local_files']) {
      await db.delete(table);
    }
    await db.delete('settings', where: "name NOT IN ('sync_lock', 'theme')");
    await reload();
  }

  Future<void> _changed() async {
    await reload();
    onLocalChange?.call();
  }

  static Future<Item?> readItem(DatabaseExecutor db, String entity, String uuid) async {
    final rows = await db.query('items', where: 'entity = ? AND uuid = ?', whereArgs: [entity, uuid]);
    return rows.isEmpty ? null : Item.fromRow(rows.first);
  }

  static Future<void> writeItem(DatabaseExecutor db, Item item) => db.insert('items', item.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

  static Future<void> deleteItem(DatabaseExecutor db, Item item) => db.delete('items', where: 'entity = ? AND uuid = ?', whereArgs: [item.entity, item.uuid]);
}
