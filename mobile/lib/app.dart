import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import 'data/api.dart';
import 'data/phone.dart';
import 'data/session.dart';
import 'data/store.dart';
import 'data/sync.dart';

/// The parts every screen uses.
class App extends ChangeNotifier with WidgetsBindingObserver {
  App(this.session, this.store) {
    sync = SyncEngine(store, () => api);
    lock = AppLock(store);
    files = FileBox(store);
    store.onLocalChange = () {
      sync.soon();
      if (signedIn) BackgroundSync.whenOnline();
    };
    store.addListener(_storeChanged);
    sync.addListener(() {
      if (sync.state != SyncState.idle) return;
      files.removeOrphans();
      if (api case final api?) Push.register(api);
    });
  }

  static late App instance;

  final Session session;
  final Store store;
  late final SyncEngine sync;
  late final AppLock lock;
  late final FileBox files;
  Timer? _timer;

  bool get signedIn => session.token != null;
  Api? get api => signedIn ? Api(session.server, session.token) : null;

  static Future<App> start() async {
    final session = Session();
    await session.load();
    final app = instance = App(session, await Session.openStore());
    if (app.signedIn) await app.lock.start();
    await Reminders.start();
    await Push.start();
    WidgetsBinding.instance.addObserver(app);
    Connectivity().onConnectivityChanged.listen((_) => app.sync.soon());
    app._timer = Timer.periodic(const Duration(minutes: 2), (_) => app.sync.run());
    if (app.signedIn) {
      await BackgroundSync.start();
      app.sync.soon();
    }
    return app;
  }

  void _storeChanged() => Reminders.update(store).catchError((Object e) => debugPrint('Reminders: $e'));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      lock.paused();
    } else if (state == AppLifecycleState.resumed) {
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(minutes: 2), (_) => sync.run());
      await lock.resumed();
      await store.reload(); // the background job may have changed it
      sync.soon();
    }
  }

  /// True if this phone still has another account's data, which signing in would remove.
  bool wouldReplaceData(String server, String email) {
    final account = store.settings['account'];
    return account != null && account != _account(server, email) && store.waiting > 0;
  }

  Future<void> signedInAs(String server, String token, String email) async {
    final account = _account(server, email);
    if (store.settings['account'] != account) {
      await _wipe();
      await store.setSetting('account', account);
    }
    await session.save(server, token);
    await BackgroundSync.start();
    notifyListeners();
    await sync.run();
  }

  String _account(String server, String email) => '${email.trim().toLowerCase()} $server';

  /// Removes everything from this phone. The website keeps its copy.
  Future<void> signOut() async {
    final client = api;
    await BackgroundSync.stop();
    await session.clear();
    await Push.stop();
    try {
      await client?.post('/app/logout', null, timeout: const Duration(seconds: 5));
    } on ApiException catch (e) {
      debugPrint('Sign out was not confirmed: $e'); // offline: the token can be removed on the website
    }
    await _wipe();
    notifyListeners();
  }

  Future<void> _wipe() async {
    await store.clear();
    await files.clear();
  }
}
