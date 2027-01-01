import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'store.dart';

/// Set with --dart-define=SERVER=... for test builds.
const defaultServer = String.fromEnvironment('SERVER', defaultValue: 'https://files.ashishkumar.info');

/// Who is signed in, and the key of the phone database. Held in Android's secure storage.
class Session {
  static const _storage = FlutterSecureStorage();

  String server = defaultServer;
  String? token;

  Future<void> load() async {
    server = await _storage.read(key: 'server') ?? defaultServer;
    token = await _storage.read(key: 'token');
  }

  Future<void> save(String server, String token) async {
    this.server = server;
    this.token = token;
    await _storage.write(key: 'server', value: server);
    await _storage.write(key: 'token', value: token);
  }

  Future<void> clear() async {
    token = null;
    await _storage.delete(key: 'token');
  }

  static Future<Store> openStore() async {
    final path = p.join(await getDatabasesPath(), 'filefusion.db');
    var key = await _storage.read(key: 'db_key');
    if (key == null) {
      // Without its key an old database can never be opened
      if (await File(path).exists()) await deleteDatabase(path);
      final random = Random.secure();
      key = base64Url.encode(List.generate(32, (_) => random.nextInt(256)));
      await _storage.write(key: 'db_key', value: key);
    }
    final store = Store(await openDatabase(path, password: key, version: 1, onCreate: Store.createTables));
    await store.reload();
    return store;
  }

  /// Checks a typed server address. Returns it cleaned up, or null if it cannot be used.
  static String? cleanServer(String input) {
    var text = input.trim().replaceAll(RegExp(r'/+$'), '');
    if (!text.contains('://')) text = 'https://$text';
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    // Plain http would expose passwords, so only test builds and the app made for a local server allow it
    return uri.isScheme('https') || text == defaultServer || (!kReleaseMode && uri.isScheme('http')) ? text : null;
  }
}
