// The website sends to push tokens. The new registration IDs would need another message format there.
// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'api.dart';
import 'session.dart';
import 'store.dart';
import 'sync.dart';

const _channel = MethodChannel('filefusion/phone');

/// Blocks screenshots while any screen asks for it.
class ScreenGuard {
  static int _count = 0;
  static void on() => _count++ == 0 ? _channel.invokeMethod('secure', true) : null;
  static void off() => --_count == 0 ? _channel.invokeMethod('secure', false) : null;
}

/// Things shared from other apps.
class SharedItems {
  static void listen(void Function() onShare) => _channel.setMethodCallHandler((call) async => call.method == 'shared' ? onShare() : null);

  /// The shared text, and the files as (path, name). Each share is given once.
  static Future<(String?, List<(String, String)>)> take() async {
    final shared = await _channel.invokeMapMethod<String, Object?>('takeShared');
    final files = (shared?['files'] as List? ?? []).cast<Map<Object?, Object?>>();
    return (shared?['text'] as String?, [for (final f in files) (f['path'] as String, f['name'] as String)]);
  }
}

/// Copies a secret without showing it in Android's clipboard preview, and clears it after a while.
class ClipboardGuard {
  static Timer? _timer;

  static Future<void> copy(String secret) async {
    await _channel.invokeMethod('copySecret', secret);
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 45), () => _channel.invokeMethod('clearSecret', secret));
  }
}

/// Fingerprint, face or the phone's own PIN.
class AppLock extends ChangeNotifier {
  AppLock(this.store);

  static const _relockAfter = Duration(minutes: 1);
  static const _stayOpenFor = Duration(minutes: 2);

  final Store store;
  final _auth = LocalAuthentication();
  bool locked = false;
  DateTime? _leftAt;
  DateTime? _provedAt;

  bool get enabled => store.settings['app_lock'] != 'off';

  Future<void> start() async => locked = enabled && await _auth.isDeviceSupported();

  Future<void> unlock() async {
    if (await _ask('Unlock FileFusion')) {
      locked = false;
      notifyListeners();
    }
  }

  void paused() => _leftAt ??= DateTime.now();

  Future<void> resumed() async {
    final left = _leftAt;
    _leftAt = null;
    if (left == null || DateTime.now().difference(left) < _relockAfter) return;
    _provedAt = null;
    if (enabled && await _auth.isDeviceSupported()) {
      locked = true;
      notifyListeners();
    }
  }

  /// Asks before showing passwords or hidden items. Throws a readable message if the phone has no screen lock.
  Future<bool> prove(String reason) async {
    if (_provedAt != null && DateTime.now().difference(_provedAt!) < _stayOpenFor) return true;
    if (!await _auth.isDeviceSupported()) {
      throw ApiException('Set a screen lock on this phone first. It protects your passwords and hidden items.', status: 0);
    }
    return _ask(reason);
  }

  Future<bool> _ask(String reason) async {
    try {
      final ok = await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
      if (ok) _provedAt = DateTime.now();
      return ok;
    } on LocalAuthException catch (e) {
      debugPrint('Unlock failed: ${e.code}');
      return false;
    }
  }
}

/// Files kept on this phone.
class FileBox {
  FileBox(this.store);

  /// Files opened but not kept offline are cleared, oldest first, above this size.
  static const _cacheLimit = 200 * 1024 * 1024;

  final Store store;

  static Future<Directory> _dir(String name) async => Directory(p.join((await getApplicationSupportDirectory()).path, name)).create(recursive: true);

  static String safeName(String name) {
    final clean = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
    return clean.length > 100 ? clean.substring(clean.length - 100) : (clean.isEmpty ? 'file' : clean);
  }

  /// The local copy, downloading it if needed.
  Future<String> open(Item file, Api? api, {bool pin = false, void Function(double)? onProgress}) async {
    final have = store.localFiles[file.uuid];
    if (have != null && await File(have.path).exists()) {
      await store.saveLocalFile(file.uuid, have.path, have.size, pinned: pin || have.pinned);
      return have.path;
    }
    if (api == null) throw ApiException('Sign in to download this file.');
    final folder = await Directory(p.join((await _dir('files')).path, file.uuid)).create();
    final path = p.join(folder.path, safeName(file.title));
    await api.download(file.uuid, '$path.part', onProgress: onProgress);
    await File('$path.part').rename(path);
    await store.saveLocalFile(file.uuid, path, await File(path).length(), pinned: pin);
    await _trim(file.uuid);
    return path;
  }

  Future<void> remove(String uuid) async {
    final file = store.localFiles[uuid];
    if (file == null) return;
    await store.removeLocalFile(uuid);
    final folder = File(file.path).parent;
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  Future<void> _trim(String keep) async {
    final rows = await store.db.query('local_files', where: 'pinned = 0', orderBy: 'used_at DESC');
    var total = 0;
    for (final row in rows) {
      total += row['size'] as int;
      if (total > _cacheLimit && row['uuid'] != keep) await remove(row['uuid'] as String);
    }
  }

  /// Removes copies of files that were deleted on the website.
  Future<void> removeOrphans() async {
    for (final uuid in store.localFiles.keys.toList()) {
      if (store.find('files', uuid) == null) await remove(uuid);
    }
  }

  /// Copies a picked or shared file first: Android may remove the original before it is uploaded.
  Future<void> queueUpload(Stream<List<int>> bytes, String name, {bool hidden = false}) async {
    final path = p.join((await _dir('uploads')).path, '${DateTime.now().microsecondsSinceEpoch}');
    final out = File(path).openWrite();
    await out.addStream(bytes);
    await out.close();
    await store.addUpload(path, name, await File(path).length(), hidden: hidden);
  }

  Future<void> cancelUpload(Upload upload) async {
    await store.removeUpload(upload.uuid);
    final file = File(upload.path);
    if (await file.exists()) await file.delete();
  }

  Future<void> clear() async {
    for (final name in ['files', 'uploads']) {
      await (await _dir(name)).delete(recursive: true);
    }
  }

  /// False on old Android versions, where the share menu is used instead.
  static Future<bool> saveToDownloads(String path, String name, String? type) async =>
      await _channel.invokeMethod<bool>('saveToDownloads', {'path': path, 'name': name, 'type': type}) ?? false;
}

/// Task reminders. They are set on the phone, so they also work offline.
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _limit = 50;
  static String _scheduled = '';

  static Future<void> start() => _plugin.initialize(
    settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_filefusion')),
    onDidReceiveNotificationResponse: (response) => response.payload == Push._payload ? Push._opened() : null,
  );

  static Future<void> askPermission() async => _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();

  static int _id(Item task) => task.uuid.hashCode & 0x7fffffff;

  static DateTime? _timeOf(Item task) {
    final due = task.text('due_date');
    return DateTime.tryParse(task.text('remind_at')) ?? (due.endsWith('00:00') ? null : DateTime.tryParse(due));
  }

  static bool _isJustDue(Item task) {
    final late = DateTime.now().difference(_timeOf(task) ?? DateTime(0));
    return !late.isNegative && late.inHours < 1;
  }

  static DateTime? timeFor(Item task) {
    final time = _timeOf(task);
    return task.flag('is_completed') || time == null || time.isBefore(DateTime.now()) ? null : time;
  }

  static Future<void> update(Store store) async {
    final tasks = [
      for (final t in store.list('tasks', hidden: true))
        if (timeFor(t) case final time?) (time, t),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final next = tasks.take(_limit).toList();
    final key = next.map((e) => '${e.$1}${e.$2.uuid}${e.$2.title}${e.$2.hidden}').join();
    if (key == _scheduled) return;
    _scheduled = key;
    // A reminder that is due right now may still be waiting for Android to show it, so it is left alone
    final keep = {
      for (final (_, task) in next) _id(task),
      for (final task in store.list('tasks', hidden: true))
        if (!task.flag('is_completed') && _isJustDue(task)) _id(task),
    };
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (!keep.contains(pending.id)) await _plugin.cancel(id: pending.id);
    }
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    for (final (time, task) in next) {
      await _plugin.zonedSchedule(
        id: _id(task),
        scheduledDate: tz.TZDateTime.from(time, tz.UTC),
        title: task.hidden ? 'Task reminder' : task.title,
        body: task.hidden ? 'Open FileFusion to see it.' : (task.text('notes').isEmpty ? 'Task reminder' : task.text('notes')),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('tasks', 'Task reminders', importance: Importance.high, priority: Priority.high),
        ),
        // Some phones (OPPO) delay even exact alarms, by hours for a far reminder. They only respect alarm clocks.
        androidScheduleMode: exact ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

/// Notifications sent by the website through Firebase: sign-ins, opened shares, storage, messages.
class Push {
  /// The names are fixed by the website.
  static const _channels = [
    AndroidNotificationChannel('filefusion_security', 'Security alerts', importance: Importance.max),
    AndroidNotificationChannel('filefusion_high_priority_v2', 'Account alerts and messages', importance: Importance.high),
  ];
  static const _payload = 'push';
  static bool _ready = false;
  static String? _registered;
  static void Function()? _onOpen;
  static void Function()? _onArrive;

  static void _opened() => _onOpen?.call();

  /// Calls [onOpen] when one is tapped, also if that started the app, and [onArrive] when one comes while the app is open.
  static Future<void> listen({required void Function() onOpen, required void Function() onArrive}) async {
    _onOpen = onOpen;
    _onArrive = onArrive;
    if (_ready && await FirebaseMessaging.instance.getInitialMessage() != null) onOpen();
  }

  static Future<void> start() async {
    try {
      await Firebase.initializeApp();
      final android = Reminders._plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      for (final channel in _channels) {
        await android?.createNotificationChannel(channel);
      }
      FirebaseMessaging.onMessage.listen(_show);
      FirebaseMessaging.onMessageOpenedApp.listen((_) => _opened());
      FirebaseMessaging.instance.onTokenRefresh.listen((_) => _registered = null);
      _ready = true;
    } catch (e) {
      debugPrint('Push is not available: $e'); // built without the Firebase file, or a phone without Google services
    }
  }

  /// Tells the website where to send this phone's notifications. Done once for each start and account.
  static Future<void> register(Api api) async {
    if (!_ready || _registered == api.token) return;
    _registered = api.token;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) throw ApiException('No push token');
      await api.post('/app/device', {'push_token': token});
    } catch (e) {
      _registered = null; // tried again after the next sync
      debugPrint('Push was not registered: $e');
    }
  }

  static Future<void> stop() async {
    _registered = null;
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Push token was not removed: $e');
    }
  }

  /// Android shows them by itself, except while the app is open.
  static Future<void> _show(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    _onArrive?.call();
    final channel = _channels.firstWhere((c) => c.id == notification.android?.channelId, orElse: () => _channels.last);
    await Reminders._plugin.show(
      id: message.messageId.hashCode & 0x7fffffff,
      title: notification.title,
      body: notification.body,
      payload: _payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(channel.id, channel.name, importance: channel.importance, priority: Priority.high),
      ),
    );
  }
}

/// Lets Android run a sync when the internet is back, even if the app is closed.
class BackgroundSync {
  static final _online = Constraints(networkType: NetworkType.connected);

  static Future<void> start() async {
    await Workmanager().initialize(backgroundMain);
    await Workmanager().registerPeriodicTask('sync', 'sync', frequency: const Duration(minutes: 30), constraints: _online, existingWorkPolicy: ExistingPeriodicWorkPolicy.keep);
  }

  static Future<void> whenOnline() =>
      Workmanager().registerOneOffTask('sync-once', 'sync', initialDelay: const Duration(seconds: 30), constraints: _online, existingWorkPolicy: ExistingWorkPolicy.replace);

  static Future<void> stop() => Workmanager().cancelAll();
}

@pragma('vm:entry-point')
void backgroundMain() {
  Workmanager().executeTask((_, _) async {
    final session = Session();
    await session.load();
    if (session.token == null) return true;
    final store = await Session.openStore();
    final sync = SyncEngine(store, () => Api(session.server, session.token));
    await sync.run();
    await Reminders.start();
    await Reminders.update(store);
    return sync.state != SyncState.offline; // false makes Android try again later
  });
}
