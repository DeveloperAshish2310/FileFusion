import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app.dart';
import '../data/phone.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'links.dart' show changesOnly, openLink;
import 'tools.dart' show PasswordGenerator;

class PasswordsTab extends StatelessWidget {
  const PasswordsTab({super.key});

  @override
  Widget build(BuildContext context) => ListTab(
    page: Pages.vault,
    secure: true,
    title: 'Passwords',
    subtitle: 'Store login credentials and API keys securely',
    noun: 'Passwords',
    hint: 'Search passwords...',
    buttons: (hidden) => [
      GradientButton(
        'Add Password',
        icon: LucideIcons.plus,
        onTap: () => open(context, PasswordForm(hidden: hidden)),
      ),
    ],
    rows: (context, search, hidden, _) {
      final items = [
        for (final i in App.instance.store.list('passwords', hidden: hidden, search: search))
          if (i.hidden == hidden) i,
      ];
      if (items.isEmpty) {
        return [
          search.isEmpty
              ? EmptyState(LucideIcons.lock, hidden ? 'No hidden passwords' : 'No passwords yet', 'They are encrypted on this phone.')
              : const EmptyState(LucideIcons.searchX, 'Nothing found', 'Try another word.'),
        ];
      }
      return joinedRows(context, [for (final i in items) PasswordRow(i)]);
    },
  );
}

Future<void> showPassword(BuildContext context, Item item) async {
  if (await attempt(context, () => App.instance.lock.prove('Show this password')) == true && context.mounted) await open(context, PasswordScreen(item.uuid));
}

class PasswordRow extends StatelessWidget {
  const PasswordRow(this.item, {super.key, this.color = accent, this.dense = false});
  final Item item;
  final Color color;

  /// Without buttons, as on the dashboard.
  final bool dense;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: dense ? const EdgeInsets.symmetric(horizontal: 6) : const EdgeInsets.only(left: 18, right: 4, top: 3, bottom: 3),
    leading: IconTile(LucideIcons.lock, color: color),
    title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: item.text('username').isEmpty ? null : Text(item.text('username'), maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ItemMark(item),
        if (!dense) ...[
          IconButton(tooltip: 'Copy password', icon: const Icon(LucideIcons.copy, size: 17), onPressed: () => copyPassword(context, item)),
          IconButton(tooltip: 'Show', icon: const Icon(LucideIcons.eye, size: 17), onPressed: () => showPassword(context, item)),
        ],
      ],
    ),
    onTap: () => showPassword(context, item),
  );
}

Future<void> copyPassword(BuildContext context, Item item) async {
  if (await attempt(context, () => App.instance.lock.prove('Copy this password')) != true || !context.mounted) return;
  await ClipboardGuard.copy(item.text('password'));
  if (context.mounted) toast(context, 'Password copied. It is cleared in 45 seconds');
}

/// Shows one password. Opened only after the fingerprint check.
class PasswordScreen extends StatelessWidget {
  const PasswordScreen(this.uuid, {super.key});
  final String uuid;

  @override
  Widget build(BuildContext context) => SecureScreen(
    child: ListenableBuilder(
      listenable: App.instance.store,
      builder: (context, _) {
        final item = App.instance.store.find('passwords', uuid);
        if (item == null) return Scaffold(appBar: AppBar(), body: const EmptyState(LucideIcons.lock, 'Deleted', 'This password was deleted.'));
        final custom = item.data['custom_fields'];
        return Scaffold(
          appBar: AppBar(
            title: Text(item.title),
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(LucideIcons.pencil),
                onPressed: () => open(context, PasswordForm(item: item)),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(LucideIcons.trash2),
                onPressed: () async {
                  if (!await confirm(context, 'Delete this password?', 'It is also deleted on the website.', 'Delete')) return;
                  if (context.mounted) Navigator.pop(context);
                  await App.instance.store.delete(item);
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (item.text('username').isNotEmpty) _Field('Username', item.text('username')),
              _Field('Password', item.text('password'), secret: true),
              if (item.text('url').isNotEmpty) _Field('Website', item.text('url'), onOpen: () => openLink(context, item.text('url'))),
              if (item.text('notes').isNotEmpty) _Field('Notes', item.text('notes')),
              for (final (label, value) in customFields(custom)) _Field(label, value, secret: true),
            ],
          ),
        );
      },
    ),
  );
}

/// Extra fields made on the website, which may be a list of label and value, or a plain map.
List<(String, String)> customFields(Object? raw) {
  if (raw is Map) {
    return [
      for (final e in raw.entries)
        if (e.value is! Map && e.value is! List && '${e.value ?? ''}'.isNotEmpty) ('${e.key}', '${e.value}'),
    ];
  }
  if (raw is! List) return const [];
  return [
    for (final f in raw)
      if (f is Map && '${f['value'] ?? ''}'.isNotEmpty) ('${f['label'] ?? f['name'] ?? f['key'] ?? 'Field'}', '${f['value']}'),
  ];
}

class _Field extends StatefulWidget {
  const _Field(this.label, this.value, {this.secret = false, this.onOpen});
  final String label, value;
  final bool secret;
  final VoidCallback? onOpen;
  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late bool _hidden = widget.secret;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 16, right: 4),
        title: Text(widget.label, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Text(
            _hidden ? '••••••••••' : widget.value,
            style: TextStyle(fontSize: 16, fontFamily: widget.secret ? 'monospace' : null, color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.secret)
              IconButton(tooltip: _hidden ? 'Show' : 'Hide', icon: Icon(_hidden ? LucideIcons.eye : LucideIcons.eyeOff), onPressed: () => setState(() => _hidden = !_hidden)),
            if (widget.onOpen != null) IconButton(tooltip: 'Open', icon: const Icon(LucideIcons.externalLink), onPressed: widget.onOpen),
            IconButton(
              tooltip: 'Copy',
              icon: const Icon(LucideIcons.copy),
              onPressed: () async {
                widget.secret ? await ClipboardGuard.copy(widget.value) : await copy(context, widget.value, widget.label);
                if (widget.secret && context.mounted) toast(context, 'Copied. It is cleared in 45 seconds');
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class PasswordForm extends StatefulWidget {
  const PasswordForm({super.key, this.item, this.hidden = false});
  final Item? item;
  final bool hidden;
  @override
  State<PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<PasswordForm> {
  late final _fields = {
    for (final f in ['title', 'username', 'password', 'url', 'notes']) f: TextEditingController(text: widget.item?.text(f)),
  };
  late bool _hidden = widget.item?.hidden ?? widget.hidden;
  bool _show = false;
  late final Json _before = _values();

  @override
  void initState() {
    super.initState();
    _before; // read it before anything is typed
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  // The password is kept exactly as typed, spaces included
  Json _values() => {for (final f in _fields.entries) f.key: f.key == 'password' ? f.value.text : f.value.text.trim(), 'is_hidden': _hidden};

  Widget _text(String field, String label, String hint, {int lines = 1, int max = 255, String? Function(String?)? check}) => Labeled(
    label,
    TextFormField(
      controller: _fields[field],
      minLines: lines > 1 ? 3 : 1,
      maxLines: lines,
      maxLength: max,
      autocorrect: field == 'notes',
      validator: check,
      decoration: InputDecoration(hintText: hint, counterText: ''),
    ),
  );

  @override
  Widget build(BuildContext context) => SecureScreen(
    child: FormScreen(
      parent: 'Passwords',
      title: widget.item == null ? 'Add Password / API Key' : 'Edit Password',
      subtitle: 'Store a credential securely in your vault.',
      saveLabel: 'Save Password',
      changed: () => !sameValue(_values(), _before),
      onSave: () async {
        final store = App.instance.store;
        widget.item == null ? await store.create('passwords', _values()) : await store.edit(widget.item!, changesOnly(_before, _values()));
      },
      sections: [
        FormSection(LucideIcons.lock, 'Credential Details', 'Name it so you can find it later', [
          _text('title', 'Title / Name', 'e.g. GitHub Account', check: notEmpty),
          _text('username', 'Username / Email', 'username'),
          _text('url', 'Website URL', 'https://example.com', max: 1000),
        ]),
        FormSection(LucideIcons.settings, 'Secrets', 'Masked by default, stored encrypted', [
          Labeled(
            'Password',
            TextFormField(
              controller: _fields['password'],
              obscureText: !_show,
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 1000,
              validator: (v) => (v ?? '').isEmpty ? 'Please fill this in' : null,
              decoration: InputDecoration(
                hintText: 'Enter password',
                counterText: '',
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: _show ? 'Hide password' : 'Show password',
                      icon: Icon(_show ? LucideIcons.eyeOff : LucideIcons.eye, size: 17),
                      onPressed: () => setState(() => _show = !_show),
                    ),
                    IconButton(
                      tooltip: 'Make a strong password',
                      icon: const Icon(LucideIcons.wandSparkles, size: 17),
                      onPressed: () async {
                        final made = await open<String>(context, const PasswordGenerator(pick: true));
                        if (made != null) setState(() => _fields['password']!.text = made);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          _text('notes', 'Notes', 'Anything else to remember', lines: 6, max: 5000),
          switchRow('Hidden', LucideIcons.eyeOff, _hidden, (v) => setState(() => _hidden = v)),
        ]),
      ],
    ),
  );
}
