import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app.dart';
import '../data/store.dart';
import '../data/sync.dart';
import '../widgets/common.dart';
import 'files.dart';
import 'links.dart';
import 'passwords.dart' show PasswordForm, PasswordRow;
import 'tasks.dart';
import 'tools.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  static const _blue = Color(0xFF3B82F6), _green = Color(0xFF10B981), _amber = Color(0xFFF59E0B), _violet = Color(0xFF8B5CF6), _indigo = Color(0xFF6366F1);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: App.instance.store,
    builder: (context, _) {
      final ff = Ff.of(context);
      final store = App.instance.store;
      final files = store.list('files'), links = store.list('links'), passwords = store.list('passwords');
      final tomorrow = DateTime.now().add(const Duration(days: 1)).toString().substring(0, 10);
      final today = [
        for (final t in store.list('tasks'))
          if (!t.flag('is_completed') && t.text('due_date').isNotEmpty && t.text('due_date').compareTo(tomorrow) < 0) t,
      ]..sort((a, b) => a.text('due_date').compareTo(b.text('due_date')));
      final locked = App.instance.lock.enabled;
      final used = int.tryParse(store.settings['user_storage_used'] ?? '') ?? 0, quota = int.tryParse(store.settings['user_storage_quota'] ?? '') ?? 0;
      final intro = TextStyle(fontSize: 15, height: 1.5, color: ff.text2);
      void go(int page) => currentPage.value = page;
      return RefreshIndicator(
        onRefresh: App.instance.sync.run,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            Text('My Dashboard', style: heading(24)),
            const SizedBox(height: 5),
            Text.rich(
              TextSpan(
                style: intro,
                children: [
                  const TextSpan(text: 'Welcome back, '),
                  TextSpan(
                    text: store.settings['user_name'] ?? '',
                    style: TextStyle(fontWeight: FontWeight.w700, color: ff.text),
                  ),
                  const TextSpan(text: '! Here is an overview of your files, bookmarks, and credentials.'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                GradientButton('Upload File', icon: LucideIcons.upload, onTap: () => showUploadMenu(context)),
                SoftButton('Add Link', icon: LucideIcons.link, onTap: () => open(context, const LinkForm())),
              ],
            ),
            const SizedBox(height: 22),
            _Stat(
              LucideIcons.folder,
              _blue,
              'FILES',
              '${files.length}',
              '${formatSize(used)} of ${formatSize(quota)} in use',
              () => go(Pages.files),
              progress: quota == 0 ? null : used / quota,
            ),
            _Stat(LucideIcons.link, _green, 'BOOKMARKS', '${links.length}', '${links.where((l) => l.starred).length} starred', () => go(Pages.links)),
            _Stat(LucideIcons.lock, _amber, 'CREDENTIALS', '${passwords.length}', 'Encrypted on this phone', () => go(Pages.vault)),
            _Stat(
              LucideIcons.shield,
              _violet,
              'SECURITY STATUS',
              locked ? 'App Lock On' : 'App Lock Off',
              'Vault Ready',
              () => open(context, const SettingsScreen()),
              dot: locked ? _green : _amber,
            ),
            const SizedBox(height: 4),
            SectionCard(
              icon: LucideIcons.squareCheck,
              title: "Today's Tasks",
              color: _indigo,
              link: 'All Tasks',
              onLink: () => go(Pages.tasks),
              children: [if (today.isEmpty) const _Nothing('Nothing due today.'), for (final task in today.take(6)) TaskRow(task)],
            ),
            SectionCard(icon: LucideIcons.smartphone, title: 'App Tools', children: [for (final tool in appTools) _QuickAction(tool.icon, tool.label, () => tool.open(context))]),
            SectionCard(
              icon: LucideIcons.folder,
              title: 'Recent Files',
              link: 'View All Files',
              onLink: () => go(Pages.files),
              children: [if (files.isEmpty) const _Nothing('No files yet.'), for (final file in files.take(5)) FileRow(file, dense: true)],
            ),
            SectionCard(
              icon: LucideIcons.lock,
              title: 'Saved Credentials',
              color: _amber,
              link: 'View All Passwords',
              onLink: () => go(Pages.vault),
              children: [
                if (passwords.isEmpty) const _Nothing('No passwords yet.'),
                for (final item in passwords.take(4)) PasswordRow(item, color: _amber, dense: true),
              ],
            ),
            SectionCard(
              icon: LucideIcons.link,
              title: 'Latest Bookmarks',
              color: _green,
              link: 'View All Links',
              onLink: () => go(Pages.links),
              children: [if (links.isEmpty) const _Nothing('No links yet.'), for (final link in links.take(4)) _Bookmark(link)],
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        IconTile(LucideIcons.lock, color: _indigo, size: 28),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text('PRIVATE VAULT', style: TextStyle(fontSize: 13, letterSpacing: 0.3, fontWeight: FontWeight.w700)),
                        ),
                        TagBadge('Locked', color: Color(0xFFDC2626)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Hidden files, links, passwords and tasks. They open with your fingerprint or screen lock.',
                      style: TextStyle(fontSize: 13, height: 1.5, color: ff.textSoft),
                    ),
                    const SizedBox(height: 14),
                    GradientButton('Unlock Vault', icon: LucideIcons.lock, wide: true, small: true, onTap: () => go(Pages.private)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SectionCard(
              icon: LucideIcons.zap,
              title: 'Quick Actions',
              children: [
                _QuickAction(LucideIcons.upload, 'Upload New File', () => showUploadMenu(context)),
                _QuickAction(LucideIcons.link, 'Add Bookmark', () => open(context, const LinkForm())),
                _QuickAction(LucideIcons.lock, 'Add Password', () => open(context, const PasswordForm())),
                _QuickAction(LucideIcons.menu, 'Manage Categories', () => go(Pages.categories)),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _Nothing extends StatelessWidget {
  const _Nothing(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text, style: TextStyle(color: Ff.of(context).textSoft)),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.color, this.label, this.value, this.detail, this.onTap, {this.dot, this.progress});
  final IconData icon;
  final Color color;
  final String label, value, detail;
  final VoidCallback onTap;

  /// A status instead of a number.
  final Color? dot;
  final double? progress;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              IconTile(icon, color: color, size: 46),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontSize: 12, letterSpacing: 0.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 5),
                    dot == null
                        ? Text(value, style: const TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w700))
                        : Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                value,
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: dot),
                              ),
                            ],
                          ),
                    const SizedBox(height: 5),
                    Text(detail, style: TextStyle(fontSize: 12.5, color: Ff.of(context).textSoft)),
                    if (progress != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(value: progress!.clamp(0, 1).toDouble(), minHeight: 5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: IconTile(icon),
    title: Text(label),
    trailing: Icon(LucideIcons.chevronRight, size: 16, color: Ff.of(context).textSoft),
    onTap: onTap,
  );
}

class _Bookmark extends StatelessWidget {
  const _Bookmark(this.link);
  final Item link;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: ff.soft,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: ff.border),
        ),
        child: InkWell(
          onTap: () => openLink(context, link.text('url')),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const IconTile(LucideIcons.globe, size: 30),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hostOf(link),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: accent),
                      ),
                    ),
                    ItemMark(link),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  link.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: Text(formatDay(link.text('created_at')), style: const TextStyle(fontSize: 12))),
                    const Text(
                      'Open',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: accent),
                    ),
                    const SizedBox(width: 4),
                    const Icon(LucideIcons.externalLink, size: 12, color: accent),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Everything hidden, in one place. Locked again when it is left.
class PrivateTab extends StatefulWidget {
  const PrivateTab({super.key});
  @override
  State<PrivateTab> createState() => _PrivateTabState();
}

class _PrivateTabState extends State<PrivateTab> {
  bool _open = false;
  int _kind = 0;

  @override
  void initState() {
    super.initState();
    App.instance.lock.addListener(_close);
    currentPage.addListener(_close);
  }

  @override
  void dispose() {
    App.instance.lock.removeListener(_close);
    currentPage.removeListener(_close);
    super.dispose();
  }

  void _close() {
    if (_open && (App.instance.lock.locked || currentPage.value != Pages.private)) setState(() => _open = false);
  }

  Future<void> _unlock() async {
    if (await attempt(context, () => App.instance.lock.prove('Open the private vault')) == true && mounted) setState(() => _open = true);
  }

  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    if (!_open) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 36, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: IconTile(LucideIcons.lock, size: 48)),
                  const SizedBox(height: 18),
                  Text('Private Vault', textAlign: TextAlign.center, style: heading(20)),
                  const SizedBox(height: 8),
                  Text(
                    'Hidden items are protected. Use your fingerprint or screen lock to view them.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, height: 1.5, color: ff.textSoft),
                  ),
                  const SizedBox(height: 22),
                  GradientButton('Unlock Vault', icon: LucideIcons.fingerprint, wide: true, onTap: _unlock),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return SecureScreen(
      child: ListenableBuilder(
        listenable: App.instance.store,
        builder: (context, _) {
          const kinds = [('files', 'Files'), ('links', 'Links'), ('passwords', 'Passwords'), ('tasks', 'Tasks')];
          List<Item> hidden(String entity) => App.instance.store.list(entity, hidden: true).where((i) => i.hidden).toList();
          final items = hidden(kinds[_kind].$1);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            children: [
              const PageHeader('Private Vault', 'Your hidden files, links, passwords and tasks'),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final (i, (entity, label)) in kinds.indexed)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: PillChip('$label (${hidden(entity).length})', selected: _kind == i, onTap: () => setState(() => _kind = i)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (items.isEmpty) const EmptyState(LucideIcons.eyeOff, 'Nothing hidden here', 'Turn on Hidden when you add or edit an item.'),
              ...joinedRows(context, [
                for (final item in items)
                  switch (item.entity) {
                    'files' => FileRow(item),
                    'links' => LinkRow(item),
                    'tasks' => TaskRow(item),
                    _ => PasswordRow(item),
                  },
              ]),
            ],
          );
        },
      ),
    );
  }
}

/// Searches every kind of item at once.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _text = '';
  @override
  Widget build(BuildContext context) => SecureScreen(
    child: Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          onChanged: (v) => setState(() => _text = v.trim()),
          decoration: const InputDecoration(hintText: 'Search everything', filled: false, border: InputBorder.none, enabledBorder: InputBorder.none),
        ),
      ),
      body: ListenableBuilder(
        listenable: App.instance.store,
        builder: (context, _) {
          List<Item> find(String entity) => _text.isEmpty ? [] : App.instance.store.list(entity, search: _text);
          final sections = {'Files': find('files'), 'Links': find('links'), 'Passwords': find('passwords'), 'Tasks': find('tasks')};
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              if (_text.isNotEmpty && sections.values.every((s) => s.isEmpty)) const EmptyState(LucideIcons.searchX, 'Nothing found', 'Hidden items are not searched here.'),
              for (final e in sections.entries)
                if (e.value.isNotEmpty) ...[
                  SectionTitle(e.key),
                  ...joinedRows(context, [
                    for (final item in e.value.take(30))
                      switch (item.entity) {
                        'files' => FileRow(item),
                        'links' => LinkRow(item),
                        'tasks' => TaskRow(item),
                        _ => PasswordRow(item),
                      },
                  ]),
                ],
            ],
          );
        },
      ),
    ),
  );
}

const _fieldNames = {
  'title': 'Name', 'name': 'Name', 'url': 'Web address', 'description': 'Description', 'tags': 'Tags', 'category': 'Category', 'username': 'Username', //
  'password': 'Password', 'notes': 'Notes', 'is_hidden': 'Hidden', 'is_starred': 'Star', 'is_completed': 'Done', 'due_date': 'Due', 'remind_at': 'Reminder',
  'repeat_interval': 'Repeat', 'collection': 'List', 'steps': 'Steps', 'color': 'Colour', 'icon': 'Icon', 'type': 'Type',
};

/// What is waiting, and the things only the user can decide.
class SyncScreen extends StatelessWidget {
  const SyncScreen({super.key});

  String _value(String field, Object? value) => switch (value) {
    _ when field == 'password' => '(not shown)',
    true => 'Yes',
    false => 'No',
    final List<dynamic> steps => steps.map((s) => (s as Map)['title']).join(', '),
    null || '' => 'Empty',
    _ when field == 'category' || field == 'collection' => App.instance.store.find(field == 'category' ? 'categories' : 'collections', '$value')?.title ?? 'Another one',
    _ when field == 'due_date' || field == 'remind_at' => formatDate('$value'),
    _ => '$value',
  };

  @override
  Widget build(BuildContext context) => SecureScreen(
    child: Scaffold(
      appBar: AppBar(title: const Text('Sync status')),
      body: ListenableBuilder(
        listenable: Listenable.merge([App.instance.sync, App.instance.store]),
        builder: (context, _) {
          final app = App.instance;
          final colors = Theme.of(context).colorScheme;
          final last = app.store.settings['last_sync'];
          final items = app.store.needAttention;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: Icon(switch (app.sync.state) {
                    SyncState.syncing => LucideIcons.refreshCw,
                    SyncState.idle => LucideIcons.cloudCheck,
                    SyncState.offline => LucideIcons.cloudOff,
                    _ => LucideIcons.triangleAlert,
                  }),
                  title: Text(switch (app.sync.state) {
                    SyncState.syncing => 'Syncing...',
                    SyncState.idle => app.store.waiting == 0 ? 'Everything is synced' : '${app.store.waiting} waiting',
                    SyncState.offline => app.store.waiting == 0 ? 'Offline' : 'Offline, ${app.store.waiting} waiting',
                    _ => app.sync.problem ?? 'Sync failed',
                  }),
                  subtitle: Text(last == null ? 'Not synced yet' : 'Last synced: ${formatDate(last)}'),
                ),
              ),
              const SizedBox(height: 12),
              GradientButton('Sync now', icon: LucideIcons.refreshCw, wide: true, onTap: app.sync.state == SyncState.syncing ? null : app.sync.run),
              if (items.isNotEmpty) const SectionTitle('Needs your decision'),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.hidden ? 'Hidden item' : item.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                            item.error != null
                                ? 'The server did not accept this: ${item.error}'
                                : item.server == null
                                ? 'It was deleted on the website after you changed it here.'
                                : item.deleted
                                ? 'You deleted it here, but it was changed on the website.'
                                : 'It was changed both here and on the website.',
                            style: TextStyle(color: colors.onSurfaceVariant),
                          ),
                          if (item.conflict && item.server != null && !item.deleted && !item.hidden)
                            for (final field in item.changedFields)
                              if (!sameValue(item.data[field], item.server![field]))
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text('${_fieldNames[field] ?? field}\n  Here: ${_value(field, item.data[field])}\n  Website: ${_value(field, item.server![field])}'),
                                ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              if (item.conflict && !(item.server == null && (item.entity == 'files' || item.deleted)))
                                GradientButton(
                                  item.deleted ? 'Delete it' : (item.server == null ? 'Add it back' : 'Keep mine'),
                                  small: true,
                                  onTap: () => app.store.resolve(item, keepMine: true),
                                ),
                              SoftButton(
                                item.conflict ? (item.server == null ? 'Let it go' : 'Use the website\'s') : 'Undo my change',
                                small: true,
                                onTap: () async {
                                  final loses = item.conflict ? item.server == null : item.base == null;
                                  if (!loses || await confirm(context, 'Remove it from this phone?', 'There is no copy on the website.', 'Remove')) {
                                    await app.store.resolve(item, keepMine: false);
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (app.store.uploads.isNotEmpty) const SectionTitle('Uploads'),
              for (final upload in app.store.uploads)
                if (!upload.hidden) Padding(padding: const EdgeInsets.only(bottom: 8), child: UploadRow(upload)),
            ],
          );
        },
      ),
    ),
  );
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    final waiting = App.instance.store.waiting;
    final text = waiting == 0
        ? 'Everything is removed from this phone. It stays on the website.'
        : '$waiting ${waiting == 1 ? 'change has' : 'changes have'} not been synced and will be lost. Sync first to keep them.';
    if (!await confirm(context, 'Sign out?', text, waiting == 0 ? 'Sign out' : 'Sign out and lose them') || !context.mounted) return;
    final navigator = Navigator.of(context);
    await attempt(context, App.instance.signOut);
    navigator.popUntil((route) => route.isFirst);
  }

  Widget _card(Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Card(
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  );

  Widget _detail(BuildContext context, String label, String value) => Labeled(
    label,
    Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Ff.of(context).input,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Ff.of(context).border),
      ),
      child: Text(value, style: TextStyle(color: Ff.of(context).text2)),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: ListenableBuilder(
      listenable: App.instance.store,
      builder: (context, _) {
        final app = App.instance;
        final settings = app.store.settings;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          children: [
            const PageHeader('Settings', 'Manage your account settings and preferences.'),
            _card(
              FormSection(LucideIcons.user, 'Account Info', 'The account on this phone', [
                _detail(context, 'Name', settings['user_name'] ?? ''),
                _detail(context, 'Email', settings['user_email'] ?? ''),
                _detail(context, 'Server', Uri.parse(app.session.server).host),
              ]),
            ),
            _card(
              FormSection(LucideIcons.palette, 'Appearance', 'Light, dark, or the same as your phone', [
                SegmentToggle(
                  items: const [(LucideIcons.smartphone, 'Phone'), (LucideIcons.sun, 'Light'), (LucideIcons.moon, 'Dark')],
                  selected: switch (settings['theme']) {
                    'light' => 1,
                    'dark' => 2,
                    _ => 0,
                  },
                  onSelected: (i) => app.store.setSetting('theme', const ['system', 'light', 'dark'][i]),
                ),
              ]),
            ),
            _card(
              FormSection(LucideIcons.shieldCheck, 'App Security', 'Fingerprint, face or screen lock', [
                switchRow('Lock the app', LucideIcons.fingerprint, app.lock.enabled, (on) async {
                  // Turning it off needs the fingerprint too
                  if (on || await attempt(context, () => app.lock.prove('Turn off the app lock')) == true) await app.store.setSetting('app_lock', on ? 'on' : 'off');
                }),
                Text('Passwords and hidden items always ask for it, even when this is off.', style: TextStyle(fontSize: 13, height: 1.5, color: Ff.of(context).textSoft)),
              ]),
            ),
            SoftButton('Sign out', icon: LucideIcons.logOut, danger: true, wide: true, onTap: () => _signOut(context)),
            const SizedBox(height: 20),
            FutureBuilder(
              future: PackageInfo.fromPlatform(),
              builder: (_, info) => Text(info.hasData ? 'FileFusion ${info.data!.version}' : '', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
            ),
          ],
        );
      },
    ),
  );
}
