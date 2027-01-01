import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'api.dart';
import 'store.dart';

enum SyncState { idle, syncing, offline, signedOut, failed }

/// Sends what changed on the phone and takes in what changed on the website.
class SyncEngine extends ChangeNotifier {
  SyncEngine(this.store, this.api);

  static const _chunkSize = 1024 * 1024;
  static const _maxChangesPerRequest = 200;
  static const _lockTime = Duration(seconds: 60);

  final Store store;

  /// Null when signed out.
  final Api? Function() api;

  SyncState state = SyncState.idle;
  String? problem;
  double? uploadProgress;
  Future<void>? _running;
  bool _again = false;
  Timer? _soon;

  /// Syncs shortly, so a burst of edits goes in one request.
  void soon() {
    _soon?.cancel();
    _soon = Timer(const Duration(seconds: 2), run);
  }

  Future<void> run() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _runOnce();
    } while (_again && state == SyncState.idle);
  }

  Future<void> _runOnce() async {
    final client = api();
    if (client == null || !await _lock()) return;
    final heartbeat = Timer.periodic(_lockTime ~/ 3, (_) => _setLock(DateTime.now().add(_lockTime)));
    _set(SyncState.syncing);
    try {
      await _sendUploads(client);
      // Usually one round. More if something was edited while syncing.
      for (var round = 0; round < 10 && await _exchange(client); round++) {}
      await store.setSetting('last_sync', DateTime.now().toIso8601String());
      _set(SyncState.idle);
    } on ApiException catch (e) {
      _set(e.offline ? SyncState.offline : (e.status == 401 ? SyncState.signedOut : SyncState.failed), e.message);
    } catch (e, stack) {
      debugPrint('Sync failed: $e\n$stack');
      _set(SyncState.failed, 'Something went wrong while syncing.');
    } finally {
      heartbeat.cancel();
      uploadProgress = null;
      await _setLock(DateTime.fromMillisecondsSinceEpoch(0));
      await store.reload();
    }
  }

  void _set(SyncState value, [String? message]) {
    state = value;
    problem = message;
    notifyListeners();
  }

  /// The app and the background job may run together, and must not sync at the same time.
  Future<bool> _lock() async {
    final now = DateTime.now();
    final taken = await store.db.rawUpdate("UPDATE settings SET value = ? WHERE name = 'sync_lock' AND CAST(value AS INTEGER) < ?", [
      '${now.add(_lockTime).millisecondsSinceEpoch}',
      now.millisecondsSinceEpoch,
    ]);
    return taken == 1;
  }

  Future<void> _setLock(DateTime until) => store.db.update('settings', {'value': '${until.millisecondsSinceEpoch}'}, where: "name = 'sync_lock'");

  /// One request in each direction. True if there is more to send.
  Future<bool> _exchange(Api client) async {
    Future<Object?> account(DatabaseExecutor db) async => (await db.query('settings', where: "name = 'account'")).firstOrNull?['value'];
    final startedAs = await account(store.db);
    final changes = <Json>[];
    final known = {for (final e in editableFields.keys) e: <String, String>{}};
    await store.db.transaction((txn) async {
      for (final row in await txn.query('items')) {
        final item = Item.fromRow(row);
        if (item.base != null) known[item.entity]![item.uuid] = '${item.base!['version'] ?? ''}';
        if (!item.pending || item.needsAttention || changes.length >= _maxChangesPerRequest) continue;
        if (item.sent == null) {
          item.sent = item.nextChange();
          await Store.writeItem(txn, item);
        }
        changes.add(item.sent!);
      }
    });

    final reply = await client.post('/app/sync', {
      'changes': changes,
      'known': known,
      'notifications_read': store.readNotifications,
    });
    final more = await store.db.transaction((txn) async {
      // Signed out while waiting: this data must not land in the next account
      if (startedAs != await account(txn)) return null;
      return _apply(txn, changes, reply);
    });
    if (more == null) return false;
    final user = reply['user'] as Json;
    for (final field in user.entries) {
      await store.setSetting('user_${field.key}', '${field.value}');
    }
    final notifications = (reply['notifications'] as List? ?? []).cast<Json>();
    await store.setSetting('notifications', jsonEncode(notifications));
    // Kept until the website has them, also the ones marked during this request
    final unread = {for (final n in notifications) if (n['read'] != true) n['id']};
    await store.setReadNotifications(store.readNotifications.where(unread.contains));
    await store.reload();
    return more;
  }

  Future<bool> _apply(Transaction txn, List<Json> changes, Json reply) async {
    final sentById = {for (final c in changes) c['id']: c};
    final confirmed = <String>{};
    var progressed = false;

    for (final result in (reply['results'] as List).cast<Json>()) {
      final change = sentById[result['id']];
      if (change == null) continue;
      final item = await Store.readItem(txn, change['entity'] as String, change['uuid'] as String);
      if (item == null) continue;
      switch (result['status']) {
        case 'ok':
          progressed = true;
          if (change['action'] == 'delete') {
            await Store.deleteItem(txn, item);
            continue;
          }
          confirmed.add(item.uuid);
          item
            ..base = {...?item.base, ...change['data'] as Json}
            ..sent = null;
        case 'conflict':
          item
            ..sent = null
            ..conflict = true
            ..server = result['server'] as Json?;
        case 'rejected':
          item
            ..sent = null
            ..error = result['message'] as String;
        default: // the server had a problem with it, so it is sent again next time
          continue;
      }
      await Store.writeItem(txn, item);
    }

    final changed = reply['changed'] as Json;
    for (final entity in editableFields.keys) {
      for (final fresh in (changed[entity] as List).cast<Json>()) {
        final item = await Store.readItem(txn, entity, fresh['uuid'] as String) ?? Item(entity, fresh['uuid'] as String, fresh);
        if (item.conflict) {
          item.server = fresh;
        } else if (item.sent != null && item.base == null) {
          continue; // created here and not confirmed yet: the resend settles it
        } else if (item.deleted && !confirmed.contains(item.uuid)) {
          continue; // let the server decide on the delete, based on the version that was deleted
        } else {
          item.merge(fresh);
        }
        await Store.writeItem(txn, item);
      }
      for (final uuid in ((reply['removed'] as Json)[entity] as List).cast<String>()) {
        final item = await Store.readItem(txn, entity, uuid);
        if (item == null || item.conflict) continue;
        if (item.deleted || item.changedFields.isEmpty) {
          await Store.deleteItem(txn, item);
        } else {
          item
            ..sent = null
            ..conflict = true
            ..server = null;
          await Store.writeItem(txn, item);
        }
      }
    }

    final left = (await txn.query('items')).map(Item.fromRow).any((i) => i.pending && !i.needsAttention);
    return progressed && left;
  }

  Future<void> _sendUploads(Api client) async {
    while (true) {
      final rows = await store.db.query('uploads', where: 'error IS NULL', orderBy: 'rowid', limit: 1);
      if (rows.isEmpty) return;
      final upload = Upload.fromRow(rows.first);
      final error = await _send(client, upload);
      if (error == null) {
        await store.db.delete('uploads', where: 'uuid = ?', whereArgs: [upload.uuid]);
        await File(upload.path).delete().catchError((_) => File(upload.path));
      } else {
        await store.db.update('uploads', {'error': error}, where: 'uuid = ?', whereArgs: [upload.uuid]);
      }
      await store.reload();
    }
  }

  /// Returns why the upload cannot work, or null when it is done. Throws if it should be tried again later.
  Future<String?> _send(Api client, Upload upload) async {
    final file = File(upload.path);
    if (!await file.exists()) return 'The file is no longer on this phone.';
    final chunks = max(1, (upload.size / _chunkSize).ceil());
    var chunk = upload.sentBytes ~/ _chunkSize;
    var restarts = 0;
    final reader = await file.open();
    try {
      while (chunk < chunks) {
        // Stop if the user cancelled it
        if ((await store.db.query('uploads', where: 'uuid = ?', whereArgs: [upload.uuid])).isEmpty) return null;
        final offset = chunk * _chunkSize;
        await reader.setPosition(offset);
        final Json reply;
        try {
          reply = await client.uploadChunk(upload, await reader.read(_chunkSize), offset, chunk, chunks);
        } on ApiException catch (e) {
          if (e.status == 413 || e.status == 422) return e.message;
          rethrow;
        }
        if (reply['ok'] != 1) {
          if (reply['code'] == 409 && restarts++ < 2) {
            chunk = 0;
            continue;
          }
          return '${reply['info'] ?? 'Upload failed.'}';
        }
        if (reply['info'] == 'Already uploaded') return null;
        chunk++;
        uploadProgress = chunk / chunks;
        await store.db.update('uploads', {'sent_bytes': min(chunk * _chunkSize, upload.size)}, where: 'uuid = ?', whereArgs: [upload.uuid]);
        notifyListeners();
      }
      return null;
    } finally {
      await reader.close();
    }
  }
}
