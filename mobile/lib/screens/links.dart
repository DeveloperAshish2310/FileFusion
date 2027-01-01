import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'files.dart' show askText;

class LinksTab extends StatefulWidget {
  const LinksTab({super.key});
  @override
  State<LinksTab> createState() => _LinksTabState();
}

class _LinksTabState extends State<LinksTab> {
  String? _category, _tag;

  @override
  Widget build(BuildContext context) => ListTab(
    page: Pages.links,
    title: 'Links',
    subtitle: 'Your complete collection of saved links',
    noun: 'Links',
    hint: 'Search by title or URL...',
    viewSetting: 'view_links',
    buttons: (hidden) => [
      GradientButton(
        'New Link',
        icon: LucideIcons.plus,
        onTap: () => open(context, LinkForm(hidden: hidden, category: _category)),
      ),
      SoftButton('Categories', icon: LucideIcons.tag, onTap: () => currentPage.value = Pages.categories),
    ],
    filters: _filters(),
    rows: (context, search, hidden, grid) {
      // A category that was deleted elsewhere must not leave the list filtered
      final category = App.instance.store.find('categories', _category)?.uuid;
      final tag = _tags().contains(_tag) ? _tag : null;
      final links = [
        for (final l in App.instance.store.list('links', hidden: hidden, search: search))
          if (l.hidden == hidden && (category == null || l.data['category'] == category) && (tag == null || tagsOf(l).contains(tag))) l,
      ];
      if (links.isEmpty) {
        return [
          search.isEmpty && category == null && tag == null
              ? EmptyState(LucideIcons.link, hidden ? 'No hidden links' : 'No links yet', 'Add one here, or share a page from your browser.')
              : const EmptyState(LucideIcons.searchX, 'Nothing found', 'Try another word or category.'),
        ];
      }
      return grid ? [for (final l in links) Padding(padding: const EdgeInsets.only(bottom: 18), child: LinkCard(l))] : joinedRows(context, [for (final l in links) LinkRow(l)]);
    },
  );

  /// Tags of links on show. Hidden links keep theirs private.
  List<String> _tags() => {for (final l in App.instance.store.list('links')) ...tagsOf(l)}.toList()..sort();

  Widget _filters() => ListenableBuilder(
    listenable: App.instance.store,
    builder: (context, _) {
      final groups = groupsFor('categories'), tags = _tags();
      Widget strip(double height, List<Widget> chips) => SizedBox(
        height: height,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [for (final c in chips) Padding(padding: const EdgeInsets.only(right: 8), child: c)],
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (groups.isNotEmpty)
            strip(36, [
              PillChip('All', selected: _category == null, onTap: () => setState(() => _category = null)),
              for (final g in groups) PillChip(g.title, selected: _category == g.uuid, onTap: () => setState(() => _category = _category == g.uuid ? null : g.uuid)),
            ]),
          if (tags.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 8),
              child: Text('TAGS:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 0.4)),
            ),
            strip(28, [
              PillChip('All Tags', selected: _tag == null, onTap: () => setState(() => _tag = null)),
              for (final t in tags) PillChip('#$t', selected: _tag == t, onTap: () => setState(() => _tag = _tag == t ? null : t)),
            ]),
          ],
        ],
      );
    },
  );
}

List<String> tagsOf(Item link) => [
  for (final t in link.text('tags').split(','))
    if (t.trim().isNotEmpty) t.trim(),
];

/// Link categories or task lists. Hidden ones stay out of view.
List<Item> groupsFor(String entity) => [
  for (final g in App.instance.store.list(entity))
    if (!const ['files', 'tasks', 'todos'].contains(g.data['type'])) g,
]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

String hostOf(Item link) => Uri.tryParse(link.text('url'))?.host.replaceFirst('www.', '') ?? '';

/// A link as a card with its picture, like the website's default view.
class LinkCard extends StatelessWidget {
  const LinkCard(this.link, {super.key});
  final Item link;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    final category = App.instance.store.find('categories', link.data['category'] as String?);
    final thumbnail = link.text('thumbnail');
    return Card(
      child: InkWell(
        onTap: () => openLink(context, link.text('url')),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 190,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  thumbnail.isEmpty
                      ? const _NoPicture()
                      : CachedNetworkImage(
                          imageUrl: thumbnail,
                          memCacheWidth: 900,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const _NoPicture(),
                          placeholder: (_, _) => const _NoPicture(),
                        ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: ActionBar([
                      (LucideIcons.copy, 'Copy link', () => copy(context, link.text('url'), 'Link'), null),
                      (LucideIcons.share2, 'Share', () => SharePlus.instance.share(ShareParams(text: link.text('url'))), null),
                      (LucideIcons.pencil, 'Edit', () => open(context, LinkForm(link: link)), null),
                      (
                        LucideIcons.star,
                        link.starred ? 'Remove star' : 'Star',
                        () => App.instance.store.edit(link, {'is_starred': !link.starred}),
                        link.starred ? const Color(0xFFFBBF24) : null,
                      ),
                      (LucideIcons.trash2, 'Move to trash', () => trashLink(context, link), const Color(0xFFFCA5A5)),
                    ]),
                  ),
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          link.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                      ItemMark(link, star: false),
                      IconButton(tooltip: 'More', icon: const Icon(LucideIcons.ellipsisVertical, size: 18), onPressed: () => showLinkMenu(context, link)),
                    ],
                  ),
                  Text(
                    hostOf(link),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: accent),
                  ),
                  if (link.text('description').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, right: 12),
                      child: Text(
                        link.text('description'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, height: 1.45, color: ff.textSoft),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(alignment: Alignment.centerLeft, child: category == null ? null : TagBadge(category.title)),
                        ),
                        Text(formatDay(link.text('created_at')), style: TextStyle(fontSize: 12.5, color: ff.textSoft)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The website's striped background for links without a picture.
class _NoPicture extends StatelessWidget {
  const _NoPicture();
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    return CustomPaint(
      painter: _Stripes(ff.soft, ff.border),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: ff.card,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: ff.border),
          ),
          child: Text(
            'thumbnail',
            style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: ff.textSoft),
          ),
        ),
      ),
    );
  }
}

class _Stripes extends CustomPainter {
  const _Stripes(this.background, this.line);
  final Color background, line;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(background, BlendMode.src);
    final paint = Paint()..color = line;
    for (var x = -size.height; x < size.width; x += 15) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.background != background || old.line != line;
}

class LinkRow extends StatelessWidget {
  const LinkRow(this.link, {super.key});
  final Item link;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.only(left: 18, right: 4),
    leading: const IconTile(LucideIcons.globe),
    title: Text(link.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(hostOf(link), maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ItemMark(link),
        IconButton(tooltip: 'More', icon: const Icon(LucideIcons.ellipsisVertical, size: 18), onPressed: () => showLinkMenu(context, link)),
      ],
    ),
    onTap: () => openLink(context, link.text('url')),
  );
}

Future<void> trashLink(BuildContext context, Item link) async {
  if (await confirm(context, 'Move to trash?', 'You can restore it on the website.', 'Move to trash')) await App.instance.store.delete(link);
}

void showLinkMenu(BuildContext context, Item link) {
  final store = App.instance.store;
  Widget row(IconData icon, String label, void Function() action) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    onTap: () {
      Navigator.pop(context);
      action();
    },
  );
  sheet(context, [
    row(LucideIcons.pencil, 'Edit', () => open(context, LinkForm(link: link))),
    row(LucideIcons.copy, 'Copy link', () => copy(context, link.text('url'), 'Link')),
    row(LucideIcons.send, 'Share', () => SharePlus.instance.share(ShareParams(text: link.text('url')))),
    row(link.starred ? LucideIcons.star : LucideIcons.star, link.starred ? 'Remove star' : 'Star', () => store.edit(link, {'is_starred': !link.starred})),
    row(LucideIcons.trash2, 'Move to trash', () => trashLink(context, link)),
  ]);
}

Future<void> openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.contains('://') ? url : 'https://$url');
  final safe = uri != null && (uri.isScheme('http') || uri.isScheme('https'));
  final opened = safe && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened && context.mounted) toast(context, 'This link cannot be opened');
}

class LinkForm extends StatefulWidget {
  const LinkForm({super.key, this.link, this.url = '', this.title = '', this.hidden = false, this.category});
  final Item? link;
  final String url, title;
  final bool hidden;
  final String? category;
  @override
  State<LinkForm> createState() => _LinkFormState();
}

class _LinkFormState extends State<LinkForm> {
  late final _link = widget.link;
  late final _url = TextEditingController(text: _link?.text('url') ?? widget.url);
  late final _title = TextEditingController(text: _link?.title ?? widget.title);
  late final _description = TextEditingController(text: _link?.text('description'));
  late final _tags = TextEditingController(text: _link?.text('tags'));
  late String? _category = App.instance.store.find('categories', (_link?.data['category'] ?? widget.category) as String?)?.uuid;
  late bool _starred = _link?.starred ?? false;
  late bool _hidden = _link?.hidden ?? widget.hidden;
  late final Json _before = _values();

  @override
  void initState() {
    super.initState();
    _before; // read it before anything is typed
  }

  @override
  void dispose() {
    for (final c in [_url, _title, _description, _tags]) {
      c.dispose();
    }
    super.dispose();
  }

  Json _values() {
    var url = _url.text.trim();
    if (url.isNotEmpty && !url.contains('://')) url = 'https://$url';
    final title = _title.text.trim();
    return {
      'url': url,
      'title': title.isEmpty ? Uri.tryParse(url)?.host ?? url : title,
      'description': _description.text.trim(),
      'tags': _tags.text.trim(),
      'category': _category,
      'is_starred': _starred,
      'is_hidden': _hidden,
    };
  }

  @override
  Widget build(BuildContext context) {
    final groups = groupsFor('categories');
    final current = App.instance.store.find('categories', _category);
    return FormScreen(
      parent: 'Links',
      title: _link == null ? 'Add New Link' : 'Edit Link',
      subtitle: _link == null ? 'Save a bookmark to your collection.' : 'Change this bookmark.',
      saveLabel: 'Save Link',
      changed: () => !sameValue(_values(), _before),
      onSave: () async {
        final store = App.instance.store;
        _link == null ? await store.create('links', _values()) : await store.edit(_link, changesOnly(_before, _values()));
      },
      sections: [
        FormSection(LucideIcons.link, 'The Link', 'Where it points and what to call it', [
          Labeled(
            'URL',
            TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(hintText: 'https://example.com'),
              validator: (_) {
                final uri = Uri.tryParse(_values()['url'] as String);
                return uri != null && uri.host.contains('.') && (uri.isScheme('http') || uri.isScheme('https')) ? null : 'Please enter a web address';
              },
            ),
          ),
          Labeled(
            'Title',
            TextFormField(
              controller: _title,
              maxLength: 255,
              decoration: const InputDecoration(hintText: 'e.g. React documentation', counterText: ''),
            ),
          ),
          Labeled(
            'Description',
            TextFormField(
              controller: _description,
              minLines: 3,
              maxLines: 6,
              maxLength: 5000,
              decoration: const InputDecoration(hintText: 'What is this link about?', counterText: ''),
            ),
          ),
        ]),
        FormSection(LucideIcons.tag, 'Organisation', 'Category and tags to find it later', [
          Labeled(
            'Category',
            DropdownButtonFormField<String?>(
              initialValue: _category,
              isExpanded: true,
              items: [
                const DropdownMenuItem(child: Text('Select a category')),
                for (final g in [...groups, if (current != null && !groups.contains(current)) current])
                  DropdownMenuItem(
                    value: g.uuid,
                    child: Text(g.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _category = v),
            ),
          ),
          Labeled(
            'Tags',
            TextFormField(
              controller: _tags,
              maxLength: 1000,
              decoration: const InputDecoration(hintText: 'React, JavaScript, Frontend', counterText: ''),
            ),
          ),
          switchRow('Star', LucideIcons.star, _starred, (v) => setState(() => _starred = v)),
          switchRow('Hidden', LucideIcons.eyeOff, _hidden, (v) => setState(() => _hidden = v)),
        ]),
      ],
    );
  }
}

/// Only what the user changed in a form, so a sync that ran meanwhile is not undone.
Json changesOnly(Json before, Json after) => {
  for (final e in after.entries)
    if (!sameValue(before[e.key], e.value)) e.key: e.value,
};

/// Add, rename and delete link categories.
class CategoriesTab extends StatelessWidget {
  const CategoriesTab({super.key});

  static Future<void> add(BuildContext context) async {
    final name = await askText(context, 'Add category', '');
    if (name != null) await App.instance.store.create('categories', {'title': name, 'type': 'links', 'is_hidden': false});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: App.instance.store,
    builder: (context, _) {
      final store = App.instance.store;
      final groups = groupsFor('categories'), links = store.list('links');
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          const PageHeader('Categories', 'Collections that organize your links'),
          Align(
            alignment: Alignment.centerLeft,
            child: GradientButton('Add Category', icon: LucideIcons.plus, onTap: () => add(context)),
          ),
          const SizedBox(height: 16),
          if (groups.isEmpty) const EmptyState(LucideIcons.tag, 'None yet', 'Add one to group your links.'),
          ...joinedRows(context, [
            for (final g in groups)
              ListTile(
                contentPadding: const EdgeInsets.only(left: 18, right: 4),
                leading: const IconTile(LucideIcons.tag),
                title: Text(g.title),
                subtitle: Text(switch (links.where((l) => l.data['category'] == g.uuid).length) {
                  1 => '1 link',
                  final n => '$n links',
                }),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ItemMark(g),
                    GroupMenu(g, keeps: 'Its links are kept.'),
                  ],
                ),
              ),
          ]),
        ],
      );
    },
  );
}

/// Rename or delete a category or task list.
class GroupMenu extends StatelessWidget {
  const GroupMenu(this.group, {super.key, required this.keeps});
  final Item group;
  final String keeps;
  @override
  Widget build(BuildContext context) => PopupMenuButton<void>(
    tooltip: 'More',
    icon: const Icon(LucideIcons.ellipsisVertical, size: 18),
    itemBuilder: (_) => [
      PopupMenuItem(
        child: const Text('Rename'),
        onTap: () async {
          final name = await askText(context, 'Rename', group.title);
          if (name != null) await App.instance.store.edit(group, {group.entity == 'collections' ? 'name' : 'title': name});
        },
      ),
      PopupMenuItem(
        child: const Text('Delete'),
        onTap: () async {
          if (await confirm(context, 'Delete "${group.title}"?', keeps, 'Delete')) await App.instance.store.delete(group);
        },
      ),
    ],
  );
}
