import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app.dart';
import '../data/store.dart';
import '../widgets/common.dart';

/// Kept on the phone by each sync, so the page also opens offline. Newest first.
List<Json> savedNotifications() => (jsonDecode(App.instance.store.settings['notifications'] ?? '[]') as List).cast<Json>();

List<Json> _newOnes() {
  final read = App.instance.store.readNotifications.toSet();
  return savedNotifications().where((n) => n['read'] != true && !read.contains(n['id'])).toList();
}

int newNotifications() => _newOnes().length;

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _store = App.instance.store;

  @override
  void initState() {
    super.initState();
    App.instance.sync.run();
  }

  /// Also works offline: the website is told with the next sync.
  Future<void> _markRead(List<Json> items) async {
    await _store.setReadNotifications({..._store.readNotifications, for (final n in items) n['id'] as int});
    App.instance.sync.soon();
  }

  static (IconData, Color) _look(String type) => switch (type) {
    'share_opened' => (LucideIcons.eye, const Color(0xFF10B981)),
    'storage' => (LucideIcons.hardDrive, const Color(0xFFF59E0B)),
    'message' => (LucideIcons.megaphone, const Color(0xFF6366F1)),
    _ when type.startsWith('todo') => (LucideIcons.squareCheck, const Color(0xFF3B82F6)),
    _ => (LucideIcons.shieldCheck, const Color(0xFFE0392E)), // sign-ins and vault unlocks
  };

  Widget _row(Json item, bool isNew) {
    final ff = Ff.of(context);
    final (icon, color) = _look(item['type'] as String);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item['title'] as String, style: TextStyle(fontWeight: isNew ? FontWeight.w700 : FontWeight.w500)),
                    const SizedBox(height: 4),
                    Text(item['body'] as String, style: TextStyle(fontSize: 13.5, height: 1.45, color: ff.text2)),
                    const SizedBox(height: 6),
                    Text(formatAgo(item['created_at'] as String), style: TextStyle(fontSize: 12, color: ff.textSoft)),
                    if (isNew)
                      TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                        onPressed: () => _markRead([item]),
                        child: const Text('Mark as read'),
                      ),
                  ],
                ),
              ),
              if (isNew)
                Semantics(
                  label: 'New',
                  child: Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(left: 8, top: 5),
                    decoration: const BoxDecoration(color: accent, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final items = savedNotifications();
        final fresh = _newOnes();
        final freshIds = {for (final n in fresh) n['id']};
        return RefreshIndicator(
          onRefresh: App.instance.sync.run,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            children: [
              const PageHeader('Notifications', 'Sign-ins, vault unlocks, opened shares, storage and messages.'),
              if (fresh.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SoftButton('Mark all as read', icon: LucideIcons.checkCheck, wide: true, onTap: () => _markRead(fresh)),
                ),
              if (items.isEmpty) const EmptyState(LucideIcons.bell, 'No notifications yet', 'They appear here when something happens in your account.'),
              for (final item in items) _row(item, freshIds.contains(item['id'])),
            ],
          ),
        );
      },
    ),
  );
}
