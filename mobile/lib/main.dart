import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'app.dart';
import 'data/phone.dart';
import 'data/sync.dart';
import 'screens/auth.dart';
import 'screens/files.dart';
import 'screens/home.dart';
import 'screens/links.dart';
import 'screens/notifications.dart';
import 'screens/passwords.dart';
import 'screens/tasks.dart';
import 'widgets/common.dart';
import 'widgets/panel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await App.start();
  runApp(const FileFusionApp());
}

class FileFusionApp extends StatelessWidget {
  const FileFusionApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: App.instance.store,
    builder: (context, _) => MaterialApp(
      title: 'FileFusion',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: switch (App.instance.store.settings['theme']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      // Above the navigator, so the lock also covers open screens and dialogs
      builder: (context, child) => ListenableBuilder(
        listenable: App.instance.lock,
        builder: (context, _) {
          final locked = App.instance.lock.locked && App.instance.signedIn;
          return Stack(
            children: [
              ExcludeFocus(
                excluding: locked,
                child: ExcludeSemantics(excluding: locked, child: child!),
              ),
              if (locked) const Positioned.fill(child: LockScreen()),
            ],
          );
        },
      ),
      home: ListenableBuilder(listenable: App.instance, builder: (context, _) => App.instance.signedIn ? const Shell() : const AuthScreen()),
    ),
  );
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  @override
  void initState() {
    super.initState();
    ScreenGuard.on();
    WidgetsBinding.instance.addPostFrameCallback((_) => App.instance.lock.unlock());
  }

  @override
  void dispose() {
    ScreenGuard.off();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const BrandMark(size: 60),
        const SizedBox(height: 20),
        const Text(
          'FileFusion is locked',
          style: TextStyle(fontFamily: headingFont, fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 24),
        GradientButton('Unlock', icon: LucideIcons.fingerprint, onTap: App.instance.lock.unlock),
      ],
    ),
  );
}

/// The panel: top bar, side menu, pages and the tabs at the bottom.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _panel = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    currentPage.value = Pages.home;
    currentPage.addListener(_closeKeyboard);
    SharedItems.listen(_takeShared);
    App.instance.lock.addListener(_takeShared);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Reminders.askPermission();
      await Push.listen(
        onOpen: () {
          App.instance.sync.soon();
          if (mounted) open<void>(context, const NotificationsScreen());
        },
        onArrive: App.instance.sync.soon,
      );
      await _takeShared();
    });
  }

  @override
  void dispose() {
    currentPage.removeListener(_closeKeyboard);
    App.instance.lock.removeListener(_takeShared);
    super.dispose();
  }

  /// Otherwise it stays open over the tabs when the menu or another page opens.
  void _closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  /// Files shared from other apps are uploaded, and web addresses become links. Waits for the unlock.
  Future<void> _takeShared() async {
    if (App.instance.lock.locked || !mounted) return;
    final shared = await attempt(context, SharedItems.take);
    if (shared == null || !mounted) return;
    final (text, files) = shared;
    if (files.isNotEmpty) {
      currentPage.value = Pages.files;
      await addFiles(context, files);
    } else if (text != null) {
      final url = RegExp(r'https?://\S+').firstMatch(text)?.group(0);
      if (url == null) return toast(context, 'Only files and web links can be shared to FileFusion');
      await open<void>(context, LinkForm(url: url, title: text.replaceFirst(url, '').trim()));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: currentPage,
    builder: (context, page, _) => PopScope(
      canPop: page == Pages.home,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        final panel = _panel.currentState;
        panel?.isDrawerOpen == true ? panel!.closeDrawer() : currentPage.value = Pages.home;
      },
      child: Scaffold(
        key: _panel,
        onDrawerChanged: (_) => _closeKeyboard(),
        appBar: const TopBar(),
        drawer: const SideMenu(),
        body: Column(
          children: [
            Expanded(
              child: IndexedStack(index: page, children: const [HomeTab(), FilesTab(), LinksTab(), PasswordsTab(), PrivateTab(), TasksTab(), CategoriesTab()]),
            ),
            const SyncBar(),
          ],
        ),
        bottomNavigationBar: const BottomTabs(),
      ),
    ),
  );
}

/// Says so when offline, uploading, or something needs the user.
class SyncBar extends StatelessWidget {
  const SyncBar({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([App.instance.sync, App.instance.store]),
    builder: (context, _) {
      final app = App.instance;
      final colors = Theme.of(context).colorScheme;
      final waiting = app.store.waiting;
      final attention = app.store.needAttention.length + app.store.uploads.where((u) => u.error != null).length;
      final progress = app.sync.uploadProgress;
      final (icon, text, onTap) = switch (app.sync.state) {
        SyncState.signedOut => (LucideIcons.logIn, 'Please sign in again to keep syncing', () => open<void>(context, const AuthScreen())),
        _ when attention > 0 => (
          LucideIcons.circleAlert,
          attention == 1 ? '1 item needs your decision' : '$attention items need your decision',
          () => open<void>(context, const SyncScreen()),
        ),
        SyncState.syncing when progress != null => (LucideIcons.cloudUpload, 'Uploading ${(progress * 100).round()}%', null),
        SyncState.offline => (
          LucideIcons.cloudOff,
          waiting == 0 ? 'Offline' : 'Offline. $waiting ${waiting == 1 ? 'change' : 'changes'} will sync later',
          () => open<void>(context, const SyncScreen()),
        ),
        SyncState.failed => (LucideIcons.triangleAlert, app.sync.problem ?? 'Sync failed', () => open<void>(context, const SyncScreen())),
        _ => (LucideIcons.check, '', null),
      };
      if (text.isEmpty) return const SizedBox.shrink();
      return Material(
        color: colors.surfaceContainerLow,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (progress != null) LinearProgressIndicator(value: progress, minHeight: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: colors.onSurfaceVariant),
                    const SizedBox(width: 10),
                    Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
