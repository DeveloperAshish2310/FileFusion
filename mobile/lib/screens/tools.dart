import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app.dart';
import '../data/phone.dart';
import '../widgets/common.dart';
import 'files.dart';
import 'home.dart' show SyncScreen;

/// A feature that only the app has.
class AppTool {
  const AppTool(this.icon, this.label, this.open);
  final IconData icon;
  final String label;
  final void Function(BuildContext context) open;
}

/// The App Tools on Home. To add your own, write its screen and add a line here.
final appTools = [
  AppTool(LucideIcons.camera, 'Snap & upload', (c) => takePhoto(c)),
  AppTool(LucideIcons.wandSparkles, 'Password maker', (c) => open<void>(c, const PasswordGenerator())),
  AppTool(LucideIcons.hardDriveDownload, 'Offline files', (c) => open<void>(c, const OfflineFilesScreen())),
  AppTool(LucideIcons.refreshCw, 'Sync status', (c) => open<void>(c, const SyncScreen())),
];

/// At least one character of every chosen kind, in random order.
String makePassword(int length, {bool upper = true, bool digits = true, bool symbols = true}) {
  final random = Random.secure();
  // Without characters that look alike, such as l, 1, O and 0
  final kinds = ['abcdefghijkmnpqrstuvwxyz', if (upper) 'ABCDEFGHJKLMNPQRSTUVWXYZ', if (digits) '23456789', if (symbols) r'!@#$%&*-_=+?'];
  String pick(String from) => from[random.nextInt(from.length)];
  final all = kinds.join();
  return ([for (final k in kinds) pick(k), for (var i = kinds.length; i < length; i++) pick(all)]..shuffle(random)).join();
}

class PasswordGenerator extends StatefulWidget {
  const PasswordGenerator({super.key, this.pick = false});

  /// Gives the password back to the form that asked for it.
  final bool pick;
  @override
  State<PasswordGenerator> createState() => _PasswordGeneratorState();
}

class _PasswordGeneratorState extends State<PasswordGenerator> {
  double _length = 20;
  bool _upper = true, _digits = true, _symbols = true;
  late String _password = _make();

  String _make() => makePassword(_length.round(), upper: _upper, digits: _digits, symbols: _symbols);
  void _update(VoidCallback change) => setState(() {
    change();
    _password = _make();
  });

  @override
  Widget build(BuildContext context) => SecureScreen(
    child: Scaffold(
      appBar: AppBar(title: const Text('Password maker')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 6, 18),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(_password, style: const TextStyle(fontSize: 20, fontFamily: 'monospace')),
                  ),
                  IconButton(tooltip: 'Make another', icon: const Icon(LucideIcons.refreshCw), onPressed: () => _update(() {})),
                ],
              ),
            ),
          ),
          SectionTitle('Length: ${_length.round()}'),
          Slider(value: _length, min: 8, max: 64, divisions: 56, label: '${_length.round()}', onChanged: (v) => _update(() => _length = v)),
          switchRow('Capital letters', LucideIcons.type, _upper, (v) => _update(() => _upper = v)),
          const SizedBox(height: 8),
          switchRow('Numbers', LucideIcons.hash, _digits, (v) => _update(() => _digits = v)),
          const SizedBox(height: 8),
          switchRow('Symbols', LucideIcons.asterisk, _symbols, (v) => _update(() => _symbols = v)),
          const SizedBox(height: 20),
          GradientButton(
            widget.pick ? 'Use this password' : 'Copy',
            wide: true,
            onTap: () async {
              if (widget.pick) return Navigator.pop(context, _password);
              await ClipboardGuard.copy(_password);
              if (context.mounted) toast(context, 'Copied. It is cleared in 45 seconds');
            },
          ),
        ],
      ),
    ),
  );
}

class OfflineFilesScreen extends StatelessWidget {
  const OfflineFilesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Offline files')),
    body: ListenableBuilder(
      listenable: App.instance.store,
      builder: (context, _) {
        final store = App.instance.store;
        final files = [
          for (final f in store.list('files'))
            if (store.localFiles.containsKey(f.uuid)) f,
        ];
        final total = store.localFiles.values.fold(0, (sum, f) => sum + f.size);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (files.isEmpty)
              const EmptyState(LucideIcons.hardDriveDownload, 'Nothing kept yet', 'In Files, open the menu of a file and tap Keep offline.')
            else
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('${formatSize(total)} used on this phone')),
            ...joinedRows(context, [for (final f in files) FileRow(f)]),
          ],
        );
      },
    ),
  );
}
