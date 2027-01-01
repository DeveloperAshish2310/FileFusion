import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app.dart';
import '../screens/files.dart' show showUploadMenu;
import '../screens/home.dart' show SearchScreen, SettingsScreen;
import '../screens/links.dart' show CategoriesTab, LinkForm, openLink;
import '../screens/notifications.dart';
import '../screens/passwords.dart' show PasswordForm;
import '../screens/tasks.dart' show TaskForm;
import '../screens/tools.dart' show appTools;
import 'common.dart';

/// The square logo from the website's menu and sign-in page.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 34, this.letter = false});
  final double size;
  final bool letter;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: accentGradient,
      borderRadius: BorderRadius.circular(size * 0.28),
      boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.3), blurRadius: size * 0.4, offset: const Offset(0, 4))],
    ),
    child: letter
        ? Text(
            'F',
            style: TextStyle(fontFamily: headingFont, fontSize: size * 0.48, fontWeight: FontWeight.w800, color: Colors.white),
          )
        : Icon(Icons.star_rounded, size: size * 0.5, color: Colors.white),
  );
}

class TopBar extends StatelessWidget implements PreferredSizeWidget {
  const TopBar({super.key});
  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: App.instance.store, builder: (context, _) => _bar(context));

  Widget _bar(BuildContext context) {
    final ff = Ff.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final unread = newNotifications();
    final words = (App.instance.store.settings['user_name'] ?? '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    Widget square(IconData icon, String label, VoidCallback onTap) => Tooltip(
      message: label,
      child: Material(
        color: ff.input,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: ff.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 17, color: ff.text)),
        ),
      ),
    );
    return AppBar(
      toolbarHeight: 64,
      leadingWidth: 64,
      leading: IconButton(tooltip: 'Menu', icon: const Icon(LucideIcons.menu, size: 23), color: ff.text, onPressed: Scaffold.of(context).openDrawer),
      actions: [
        square(dark ? LucideIcons.sun : LucideIcons.moon, dark ? 'Light mode' : 'Dark mode', () => App.instance.store.setSetting('theme', dark ? 'light' : 'dark')),
        const SizedBox(width: 10),
        Badge(
          isLabelVisible: unread > 0,
          label: Text('$unread'),
          backgroundColor: const Color(0xFFE0392E),
          child: square(LucideIcons.bell, 'Notifications', () => open(context, const NotificationsScreen())),
        ),
        Container(width: 1, height: 22, margin: const EdgeInsets.symmetric(horizontal: 10), color: ff.border),
        Semantics(
          button: true,
          label: 'Settings',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => open(context, const SettingsScreen()),
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: const BoxDecoration(gradient: accentGradient, shape: BoxShape.circle),
              child: Text(
                words.take(2).map((w) => w.characters.first.toUpperCase()).join(),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ),
        ),
        const SizedBox(width: 20),
      ],
    );
  }
}

class BottomTabs extends StatelessWidget {
  const BottomTabs({super.key});
  static const _tabs = [
    (LucideIcons.layoutGrid, 'Home'),
    (LucideIcons.folder, 'Files'),
    (LucideIcons.bookmark, 'Links'),
    (LucideIcons.keyRound, 'Vault'),
    (LucideIcons.shieldCheck, 'Private'),
  ];

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(valueListenable: currentPage, builder: (context, page, _) => _bar(context, page));

  Widget _bar(BuildContext context, int page) {
    final ff = Ff.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ff.card,
        border: Border(top: BorderSide(color: ff.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (final (i, (icon, label)) in _tabs.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: page == i,
                    child: InkResponse(
                      onTap: () => currentPage.value = i,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 21, color: page == i ? accent : ff.text2),
                          const SizedBox(height: 3),
                          Text(
                            label,
                            style: TextStyle(fontSize: 10.5, fontWeight: page == i ? FontWeight.w700 : FontWeight.w500, color: page == i ? accent : ff.text2),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            width: 16,
                            height: 3,
                            decoration: BoxDecoration(color: page == i ? accent : Colors.transparent, borderRadius: BorderRadius.circular(2)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The website's dark side menu. Pages the app does not have open in the browser.
class SideMenu extends StatelessWidget {
  const SideMenu({super.key});

  @override
  Widget build(BuildContext context) {
    void leave() => Navigator.pop(context);
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, letterSpacing: 0.9, fontWeight: FontWeight.w600, color: Color(0xFF8C8580)),
      ),
    );
    Widget item(IconData icon, String label, VoidCallback onTap, {bool active = false, bool web = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(gradient: active ? accentGradient : null, borderRadius: BorderRadius.circular(9)),
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () {
              leave();
              onTap();
            },
            child: SizedBox(
              height: 42,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Icon(icon, size: 17, color: active ? Colors.white : const Color(0xFFD6D1CC)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, color: active ? Colors.white : const Color(0xFFD6D1CC)),
                    ),
                  ),
                  if (web)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Icon(LucideIcons.externalLink, size: 13, color: Color(0xFF8C8580), semanticLabel: 'Opens the website'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Widget page(IconData icon, String label, int number) => item(icon, label, () => currentPage.value = number, active: currentPage.value == number);
    // The menu is gone by the time these run, so they use the panel's own context
    final panel = Scaffold.of(context).context;
    Widget screen(IconData icon, String label, Widget Function() build) => item(icon, label, () => open(panel, build()));
    Widget site(IconData icon, String label, String path) => item(icon, label, () => openLink(panel, '${App.instance.session.server}/panel/$path'), web: true);

    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Drawer(
        width: 270,
        backgroundColor: Ff.sidebar,
        shape: const RoundedRectangleBorder(),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
                child: Row(
                  children: [
                    const BrandMark(letter: true),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'FileFusion',
                        style: TextStyle(fontFamily: headingFont, fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: leave,
                      icon: const Icon(LucideIcons.x, color: Color(0xFFD6D1CC)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    title('MENU'),
                    page(LucideIcons.house, 'Dashboard', Pages.home),
                    screen(LucideIcons.bell, 'Notifications', () => const NotificationsScreen()),
                    page(LucideIcons.tag, 'List Categories', Pages.categories),
                    item(LucideIcons.listPlus, 'Add Categories', () => CategoriesTab.add(panel)),
                    title('APP TOOLS'),
                    for (final tool in appTools) item(tool.icon, tool.label, () => tool.open(panel)),
                    title('TASKS & TODOS'),
                    page(LucideIcons.squareCheck, 'Workspace', Pages.tasks),
                    screen(LucideIcons.plus, 'Add Task', () => const TaskForm()),
                    site(LucideIcons.calendar, 'Calendar', 'todos/calendar'),
                    title('FILES'),
                    page(LucideIcons.list, 'List', Pages.files),
                    item(LucideIcons.upload, 'Upload File', () => showUploadMenu(panel)),
                    site(LucideIcons.users, 'Shared with Me', 'shared-with-me'),
                    site(LucideIcons.trash2, 'Trash Can', 'trash/files'),
                    title('LINKS'),
                    page(LucideIcons.link, 'List', Pages.links),
                    screen(LucideIcons.link2, 'Add Link', () => const LinkForm()),
                    site(LucideIcons.trash2, 'Trash Can', 'trash/links'),
                    title('PASSWORDS'),
                    page(LucideIcons.lock, 'List', Pages.vault),
                    screen(LucideIcons.lockKeyhole, 'Add Password', () => const PasswordForm()),
                    site(LucideIcons.trash2, 'Trash Can', 'trash/passwords'),
                    title('WORKSPACE'),
                    page(LucideIcons.eyeOff, 'Private Vault', Pages.private),
                    screen(LucideIcons.search, 'Global Search', () => const SearchScreen()),
                  ],
                ),
              ),
              const Divider(color: Color(0xFF2E2723)),
              Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 8), child: screen(LucideIcons.settings, 'Settings', () => const SettingsScreen())),
            ],
          ),
        ),
      ),
    );
  }
}
