// Runs the phone's sync code against a real FileFusion server.
// Use a throwaway server and database:
//   flutter test --dart-define=SERVER=http://127.0.0.1:8123
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:filefusion_mobile/data/api.dart';
import 'package:filefusion_mobile/data/store.dart';
import 'package:filefusion_mobile/data/sync.dart';
import 'package:filefusion_mobile/screens/passwords.dart' show customFields;
import 'package:filefusion_mobile/screens/tools.dart' show makePassword;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

const server = String.fromEnvironment('SERVER');

class Phone {
  Phone(this.store, this.api) {
    sync = SyncEngine(store, () => online ? api : Api('http://127.0.0.1:9', api.token));
  }
  final Store store;
  final Api api;
  bool online = true;
  late final SyncEngine sync;

  static Future<Phone> start(String token) async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(version: 1, onCreate: Store.createTables, singleInstance: false));
    final store = Store(db);
    await store.reload();
    return Phone(store, Api(server, token));
  }

  Future<void> run() async {
    await sync.run();
    expect(sync.state, online ? SyncState.idle : SyncState.offline, reason: sync.problem);
  }

  Item only(String entity) => store.list(entity, hidden: true).single;
}

/// Loses the reply of the next request, after the server handled it.
class FlakyApi extends Api {
  FlakyApi(super.server, super.token);
  bool dropNext = false;
  @override
  Future<Json> post(String path, Object? body, {Duration? timeout}) async {
    final reply = await super.post(path, body, timeout: timeout);
    if (dropNext) {
      dropNext = false;
      throw ApiException('dropped');
    }
    return reply;
  }
}

Future<String> newAccount() async {
  final name = 'u${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(999)}';
  final reply = await Api(
    server,
  ).post('/app/register', {'name': 'Test', 'username': name, 'email': '$name@example.com', 'password': 'secret12', 'password_confirmation': 'secret12'});
  return reply['token'] as String;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  sqfliteFfiInit();

  test('generated passwords have every chosen kind and the right length', () {
    for (var i = 0; i < 200; i++) {
      final made = makePassword(8);
      expect(made.length, 8);
      for (final kind in ['[a-z]', '[A-Z]', '[0-9]', r'[^a-zA-Z0-9]']) {
        expect(made, contains(RegExp(kind)));
      }
    }
  });

  test('custom password fields are read in both shapes', () {
    expect(
      customFields([
        {'label': 'PIN', 'value': '1'},
        {'label': 'x', 'value': ''},
      ]),
      [('PIN', '1')],
    );
    expect(customFields({'PIN': '1'}), [('PIN', '1')]);
    expect(customFields(null), isEmpty);
  });

  group('sync', skip: server.isEmpty ? 'needs --dart-define=SERVER' : false, () {
    late Phone a, b;
    late String token;
    setUpAll(() async => token = await newAccount());
    setUp(() async {
      a = await Phone.start(token);
      b = await Phone.start(token);
      // Start each test empty
      await a.run();
      for (final entity in editableFields.keys) {
        for (final item in a.store.list(entity, hidden: true)) {
          await a.store.delete(item);
        }
      }
      await a.run();
      await b.run();
    });

    test('work done offline reaches the other phone', () async {
      a.online = false;
      final category = await a.store.create('categories', {'title': 'Work', 'type': 'links', 'is_hidden': false});
      await a.store.create('links', {'title': 'Site', 'url': 'https://example.com', 'category': category.uuid, 'is_hidden': false, 'is_starred': true});
      await a.store.create('passwords', {'title': 'Mail', 'password': ' spaced ', 'is_hidden': false});
      await a.store.create('tasks', {
        'title': 'Call',
        'due_date': '2027-02-01 09:30',
        'repeat_interval': 'none',
        'is_completed': false,
        'steps': [
          {'uuid': const Uuid().v4(), 'title': 'One', 'is_completed': false},
        ],
      });
      await a.run();
      expect(a.store.waiting, 4);
      a.online = true;
      await a.run();
      expect(a.store.waiting, 0);

      await b.run();
      expect(b.only('links').data['category'], category.uuid);
      expect(b.only('links').starred, true);
      expect(b.only('passwords').text('password'), ' spaced ');
      expect(b.only('tasks').text('due_date'), '2027-02-01 09:30');
      expect((b.only('tasks').data['steps'] as List).single['title'], 'One');
    });

    test('changes to different fields merge', () async {
      await a.store.create('links', {'title': 'L', 'url': 'https://a.test'});
      await a.run();
      await b.run();
      await a.store.edit(a.only('links'), {'title': 'New'});
      await b.store.edit(b.only('links'), {'is_starred': true});
      await a.run();
      await b.run();
      await a.run();
      for (final phone in [a, b]) {
        expect((phone.only('links').title, phone.only('links').starred, phone.store.waiting), ('New', true, 0));
      }
    });

    for (final keepMine in [true, false]) {
      test('same field changed on both sides, keep ${keepMine ? 'mine' : 'theirs'}', () async {
        await a.store.create('links', {'title': 'L', 'url': 'https://a.test', 'description': 'old'});
        await a.run();
        await b.run();
        await a.store.edit(a.only('links'), {'title': 'A', 'description': 'from A'});
        await b.store.edit(b.only('links'), {'title': 'B'});
        await a.run();
        await b.run();
        expect(b.only('links').conflict, true);
        expect(b.only('links').title, 'B', reason: 'the typed text stays until the user picks');
        expect(b.only('links').server!['title'], 'A');
        await b.store.resolve(b.only('links'), keepMine: keepMine);
        await b.run();
        await a.run();
        expect(a.only('links').title, keepMine ? 'B' : 'A');
        expect(a.only('links').text('description'), 'from A');
        expect(a.store.waiting + b.store.waiting, 0);
      });
    }

    test('edited here, deleted there: it can be added back', () async {
      final category = await a.store.create('categories', {'title': 'C', 'type': 'links'});
      await a.store.create('links', {'title': 'L', 'url': 'https://a.test', 'category': category.uuid});
      await a.run();
      await b.run();
      await a.store.delete(a.only('links'));
      await a.run();
      await b.store.edit(b.only('links'), {'title': 'Edited'});
      await b.run();
      expect(b.only('links').conflict, true);
      await b.store.resolve(b.only('links'), keepMine: true);
      await b.run();
      await a.run();
      expect(a.only('links').title, 'Edited');
      expect(a.only('links').data['category'], category.uuid);
    });

    test('deleted here, changed there: asks instead of deleting', () async {
      await a.store.create('passwords', {'title': 'P', 'password': 'x'});
      await a.run();
      await b.run();
      await a.store.edit(a.only('passwords'), {'password': 'y'});
      await a.run();
      await b.store.delete(b.only('passwords'));
      await b.run();
      final item = b.store.needAttention.single;
      await b.store.resolve(item, keepMine: false);
      expect(b.only('passwords').text('password'), 'y');
    });

    test('a delete reaches the other phone', () async {
      await a.store.create('tasks', {'title': 'T'});
      await a.run();
      await b.run();
      await a.store.delete(a.only('tasks'));
      await a.run();
      await b.run();
      expect(b.store.list('tasks'), isEmpty);
    });

    test('a lost reply does not repeat or lose anything, even with an edit in between', () async {
      final api = FlakyApi(server, token);
      final phone = Phone(a.store, api);
      await phone.store.create('tasks', {'title': 'Daily', 'due_date': '2027-02-01 00:00', 'repeat_interval': 'daily', 'is_completed': false});
      api.dropNext = true;
      await phone.sync.run();
      expect(phone.sync.state, SyncState.offline);
      await phone.store.edit(phone.only('tasks'), {'title': 'Daily 2'});
      await phone.run();
      expect(phone.store.needAttention, isEmpty);
      expect(phone.only('tasks').title, 'Daily 2');

      await phone.store.edit(phone.only('tasks'), {'is_completed': true});
      api.dropNext = true;
      await phone.sync.run();
      await phone.run();
      expect(phone.only('tasks').text('due_date'), '2027-02-02 00:00', reason: 'moved on exactly one day');
      expect(phone.only('tasks').flag('is_completed'), false);
      expect(phone.store.waiting, 0);
    });

    test('a refused change is shown, and can be undone or fixed', () async {
      await a.store.create('links', {'title': 'Good', 'url': 'https://a.test'});
      await a.run();
      await a.store.edit(a.only('links'), {'url': 'not a url'});
      await a.store.create('links', {'title': 'Other', 'url': 'https://b.test'});
      await a.run();
      expect(a.store.needAttention.single.error, isNotEmpty);
      expect(a.store.waiting, 1, reason: 'the other link still went');
      await a.store.edit(a.store.needAttention.single, {'url': 'https://fixed.test'});
      await a.run();
      expect(a.store.waiting, 0);
    });

    test('many changes go in several requests', () async {
      a.store.onLocalChange = null;
      for (var i = 0; i < 230; i++) {
        final item = Item('tasks', const Uuid().v4(), {'title': 'T$i'});
        await Store.writeItem(a.store.db, item);
      }
      await a.store.reload();
      await a.run();
      expect(a.store.waiting, 0);
      await b.run();
      expect(b.store.list('tasks').length, 230);
    });

    test('a file uploads in pieces after a break and downloads intact', () async {
      final folder = await Directory.systemTemp.createTemp('ff');
      final bytes = Uint8List.fromList(List.generate(2 * 1024 * 1024 + 777, (i) => (i * 31 + i ~/ 255) & 255));
      final file = await File('${folder.path}/up').writeAsBytes(bytes);
      await File('${folder.path}/empty').writeAsBytes([]);
      final api = FlakyApi(server, token)..dropNext = true; // the first piece arrives, but the phone never hears so
      final phone = Phone(a.store, api);
      await phone.store.addUpload(file.path, 'My file.bin', bytes.length, hidden: true);
      await phone.sync.run();
      expect(phone.store.uploads.single.error, isNull);
      await phone.run();
      expect(phone.store.uploads, isEmpty);
      final item = phone.only('files');
      expect((item.title, item.hidden, item.data['size']), ('My file.bin', true, bytes.length));
      await api.download(item.uuid, '${folder.path}/down');
      expect(await File('${folder.path}/down').readAsBytes(), bytes);
      await folder.delete(recursive: true);
    });

    test('data that arrives after signing out is dropped', () async {
      await a.store.create('links', {'title': 'L', 'url': 'https://a.test'});
      await a.run();
      await b.store.setSetting('account', 'me');
      final running = b.sync.run();
      await Future<void>.delayed(const Duration(milliseconds: 15));
      await b.store.clear();
      await running;
      expect(b.store.list('links'), isEmpty);
    });
  });
}
