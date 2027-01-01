import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:photo_view/photo_view.dart';
import 'package:share_plus/share_plus.dart';

import '../app.dart';
import '../data/phone.dart';
import '../data/store.dart';
import '../widgets/common.dart';

/// What kind of file it is, for the filters, the icon and the badge.
String fileKind(Item file) {
  final type = file.text('type'), ext = p.extension(file.title).toLowerCase();
  if (type.startsWith('image/')) return 'Image';
  if (type.startsWith('video/')) return 'Video';
  if (type.startsWith('audio/')) return 'Audio';
  if (const ['.zip', '.rar', '.7z', '.tar', '.gz'].contains(ext)) return 'Archive';
  if (type.startsWith('text/') || const ['.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.csv', '.txt', '.md', '.odt'].contains(ext)) return 'Document';
  return 'File';
}

IconData fileIcon(Item file) => switch (fileKind(file)) {
  'Image' => LucideIcons.image,
  'Video' => LucideIcons.film,
  'Audio' => LucideIcons.music,
  'Archive' => LucideIcons.fileArchive,
  'Document' => LucideIcons.fileText,
  _ => LucideIcons.file,
};

/// Queues shared files for upload, given as (path, name). They go when there is internet.
Future<void> addFiles(BuildContext context, List<(String, String)> files) => attempt(context, () async {
  for (final (path, name) in files) {
    await App.instance.files.queueUpload(File(path).openRead(), name);
    await File(path).delete();
  }
  if (context.mounted) toast(context, files.length == 1 ? 'Added 1 file to upload' : 'Added ${files.length} files to upload');
});

Future<void> takePhoto(BuildContext context, {bool hidden = false}) async {
  final photo = await attempt(context, () => ImagePicker().pickImage(source: ImageSource.camera));
  if (photo == null || !context.mounted) return;
  final now = DateTime.now().toString().substring(0, 19).replaceAll(':', '-');
  await attempt(context, () => App.instance.files.queueUpload(photo.openRead(), 'Photo $now.jpg', hidden: hidden));
  if (context.mounted) toast(context, 'Photo added to upload');
}

Future<void> pickFiles(BuildContext context, {bool hidden = false}) => attempt(context, () async {
  final picked = await FilePicker.pickFiles();
  for (final file in picked) {
    await App.instance.files.queueUpload(file.readAsByteStream(), file.name, hidden: hidden);
  }
  if (picked.isNotEmpty && context.mounted) toast(context, picked.length == 1 ? 'Added 1 file to upload' : 'Added ${picked.length} files to upload');
});

/// Choose files, or take a photo.
void showUploadMenu(BuildContext context, {bool hidden = false}) => sheet(context, [
  ListTile(
    leading: const Icon(LucideIcons.upload),
    title: Text(hidden ? 'Upload hidden files' : 'Upload files'),
    onTap: () {
      Navigator.pop(context);
      pickFiles(context, hidden: hidden);
    },
  ),
  ListTile(
    leading: const Icon(LucideIcons.camera),
    title: const Text('Take a photo'),
    onTap: () {
      Navigator.pop(context);
      takePhoto(context, hidden: hidden);
    },
  ),
]);

class FilesTab extends StatefulWidget {
  const FilesTab({super.key});
  @override
  State<FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends State<FilesTab> {
  static const _kinds = {'All': '', 'Documents': 'Document', 'Images': 'Image', 'Videos': 'Video', 'Audio': 'Audio', 'Archives': 'Archive'};
  String _kind = '';

  @override
  Widget build(BuildContext context) => ListTab(
    page: Pages.files,
    title: 'Files',
    subtitle: 'Manage and organize your files',
    noun: 'Files',
    hint: 'Search files...',
    viewSetting: 'view_files',
    buttons: (hidden) => [
      GradientButton(
        'Upload File',
        icon: LucideIcons.upload,
        onTap: () => showUploadMenu(context, hidden: hidden),
      ),
    ],
    filters: SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final e in _kinds.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: PillChip(e.key, selected: _kind == e.value, onTap: () => setState(() => _kind = e.value)),
            ),
        ],
      ),
    ),
    rows: (context, search, hidden, grid) {
      final store = App.instance.store;
      final files = [
        for (final f in store.list('files', hidden: hidden, search: search))
          if (f.hidden == hidden && (_kind.isEmpty || fileKind(f) == _kind)) f,
      ];
      final uploads = [
        for (final u in store.uploads)
          if (u.hidden == hidden && search.isEmpty) u,
      ];
      return [
        for (final upload in uploads) Padding(padding: const EdgeInsets.only(bottom: 12), child: UploadRow(upload)),
        if (files.isEmpty && uploads.isEmpty)
          search.isEmpty && _kind.isEmpty
              ? EmptyState(LucideIcons.folder, hidden ? 'No hidden files' : 'No files yet', 'Uploading works offline too. The file waits for internet.')
              : const EmptyState(LucideIcons.searchX, 'Nothing found', 'Try another word or filter.'),
        if (grid)
          for (final file in files) Padding(padding: const EdgeInsets.only(bottom: 18), child: FileCard(file))
        else
          ...joinedRows(context, [for (final file in files) FileRow(file)]),
      ];
    },
  );
}

class UploadRow extends StatelessWidget {
  const UploadRow(this.upload, {super.key});
  final Upload upload;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      leading: IconTile(upload.error == null ? LucideIcons.cloudUpload : LucideIcons.circleAlert),
      title: Text(upload.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        upload.error ?? (upload.sentBytes == 0 ? '${formatSize(upload.size)}, waiting to upload' : '${formatSize(upload.sentBytes)} of ${formatSize(upload.size)} uploaded'),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (upload.error != null)
            IconButton(tooltip: 'Try again', icon: const Icon(LucideIcons.refreshCw, size: 18), onPressed: () => App.instance.store.retryUpload(upload.uuid)),
          IconButton(
            tooltip: 'Cancel upload',
            icon: const Icon(LucideIcons.x, size: 18),
            onPressed: () async {
              if (await confirm(context, 'Cancel this upload?', upload.name, 'Cancel upload')) await App.instance.files.cancelUpload(upload);
            },
          ),
        ],
      ),
    ),
  );
}

/// Shows that there is a copy on this phone.
class _LocalMark extends StatelessWidget {
  const _LocalMark(this.file);
  final Item file;
  @override
  Widget build(BuildContext context) => App.instance.store.localFiles.containsKey(file.uuid)
      ? const Padding(
          padding: EdgeInsets.only(right: 5),
          child: Icon(LucideIcons.hardDriveDownload, size: 13, color: Color(0xFF10B981), semanticLabel: 'On this phone'),
        )
      : const SizedBox.shrink();
}

/// A file as a card, like the website's default view.
class FileCard extends StatelessWidget {
  const FileCard(this.file, {super.key});
  final Item file;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: () => openFile(context, file),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTile(fileIcon(file), size: 42),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.only(right: 24),
                  child: Text(
                    file.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    _LocalMark(file),
                    Text('${formatSize(file.data['size'] as num? ?? 0)} • ${formatDay(file.text('created_at'))}', style: TextStyle(fontSize: 12.5, color: Ff.of(context).textSoft)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(children: [TagBadge(fileKind(file)), ItemMark(file)]),
              ],
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: ActionBar([
              (LucideIcons.eye, 'Open', () => openFile(context, file), null),
              (LucideIcons.download, 'Save to Downloads', () => saveFile(context, file), null),
              (LucideIcons.share2, 'Create share link', () => shareLink(context, file), null),
              (LucideIcons.trash2, 'Move to trash', () => trashFile(context, file), const Color(0xFFFCA5A5)),
            ]),
          ),
          Positioned(
            top: 54,
            right: 8,
            child: IconButton(tooltip: 'More', icon: const Icon(LucideIcons.ellipsisVertical, size: 18), onPressed: () => showFileMenu(context, file)),
          ),
        ],
      ),
    ),
  );
}

class FileRow extends StatelessWidget {
  const FileRow(this.file, {super.key, this.dense = false});
  final Item file;

  /// Without the menu, as on the dashboard.
  final bool dense;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: dense ? const EdgeInsets.symmetric(horizontal: 6) : const EdgeInsets.only(left: 18, right: 4),
    leading: IconTile(fileIcon(file)),
    title: Text(file.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Row(
      children: [
        _LocalMark(file),
        Flexible(child: Text('${formatSize(file.data['size'] as num? ?? 0)} · ${formatAgo(file.text('created_at'))}', maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ItemMark(file),
        if (!dense) IconButton(tooltip: 'More', icon: const Icon(LucideIcons.ellipsisVertical, size: 18), onPressed: () => showFileMenu(context, file)),
      ],
    ),
    onTap: () => openFile(context, file),
  );
}

Future<void> saveFile(BuildContext context, Item file) async {
  final path = await fetchFile(context, file);
  if (path == null || !context.mounted) return;
  final saved = await attempt(context, () => FileBox.saveToDownloads(path, file.title, file.data['type'] as String?));
  if (!context.mounted || saved == null) return;
  saved ? toast(context, 'Saved to Downloads') : await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
}

Future<void> shareLink(BuildContext context, Item file) => showDialog<void>(context: context, builder: (_) => ShareLinkDialog(file));

Future<void> trashFile(BuildContext context, Item file) async {
  if (await confirm(context, 'Move to trash?', 'You can restore it on the website.', 'Move to trash')) await App.instance.store.delete(file);
}

/// Gets the file, showing progress while it downloads.
Future<String?> fetchFile(BuildContext context, Item file, {bool pin = false}) async {
  final progress = ValueNotifier<double?>(null);
  final navigator = Navigator.of(context, rootNavigator: true);
  final have = App.instance.store.localFiles.containsKey(file.uuid);
  if (!have) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Downloading'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(file.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 16),
              ValueListenableBuilder(
                valueListenable: progress,
                builder: (_, value, _) => LinearProgressIndicator(value: value),
              ),
            ],
          ),
        ),
      ),
    );
  }
  final path = await attempt(context, () => App.instance.files.open(file, App.instance.api, pin: pin, onProgress: (v) => progress.value = v));
  if (!have) navigator.pop();
  return path;
}

Future<void> openFile(BuildContext context, Item file) async {
  final path = await fetchFile(context, file);
  if (path == null || !context.mounted) return;
  final type = file.text('type');
  if (type.startsWith('image/') && !type.contains('svg')) {
    await open(context, ImageScreen(file, path));
    return;
  }
  final result = await OpenFilex.open(path);
  if (result.type != ResultType.done && context.mounted) toast(context, 'No app on this phone can open this file');
}

void showFileMenu(BuildContext context, Item file) {
  final app = App.instance;
  final pinned = app.store.localFiles[file.uuid]?.pinned ?? false;
  Widget row(IconData icon, String label, Future<void> Function() action) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    onTap: () {
      Navigator.pop(context);
      action();
    },
  );
  sheet(context, [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Text(
        file.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    row(pinned ? LucideIcons.hardDriveDownload : LucideIcons.hardDriveDownload, pinned ? 'Remove from this phone' : 'Keep offline', () async {
      if (pinned) return app.files.remove(file.uuid);
      if (await fetchFile(context, file, pin: true) != null && context.mounted) toast(context, 'Kept on this phone');
    }),
    row(LucideIcons.download, 'Save to Downloads', () => saveFile(context, file)),
    row(LucideIcons.send, 'Send to another app', () async {
      final path = await fetchFile(context, file);
      if (path != null) await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
    }),
    row(LucideIcons.share2, 'Create share link', () => shareLink(context, file)),
    row(LucideIcons.pencil, 'Rename', () async {
      final name = await askText(context, 'Rename file', file.title);
      if (name != null) await app.store.edit(file, {'name': name});
    }),
    row(file.starred ? LucideIcons.star : LucideIcons.star, file.starred ? 'Remove star' : 'Star', () => app.store.edit(file, {'is_starred': !file.starred})),
    row(file.hidden ? LucideIcons.eye : LucideIcons.eyeOff, file.hidden ? 'Stop hiding' : 'Hide', () => app.store.edit(file, {'is_hidden': !file.hidden})),
    row(LucideIcons.trash2, 'Move to trash', () => trashFile(context, file)),
  ]);
}

Future<String?> askText(BuildContext context, String title, String value, {String label = 'Name'}) {
  final controller = TextEditingController(text: value);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 255,
        decoration: InputDecoration(labelText: label, counterText: ''),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: () => controller.text.trim().isEmpty ? null : Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
      ],
    ),
  );
}

class ImageScreen extends StatelessWidget {
  const ImageScreen(this.file, this.path, {super.key});
  final Item file;
  final String path;
  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(file.title, style: const TextStyle(fontSize: 16, color: Colors.white)),
        actions: [
          IconButton(
            tooltip: 'Send to another app',
            icon: const Icon(LucideIcons.send),
            onPressed: () => SharePlus.instance.share(ShareParams(files: [XFile(path)])),
          ),
        ],
      ),
      body: PhotoView(
        imageProvider: FileImage(File(path)),
        errorBuilder: (_, _, _) => Center(
          child: TextButton(onPressed: () => OpenFilex.open(path), child: const Text('This picture cannot be shown here. Open in another app')),
        ),
      ),
    );
    return file.hidden ? SecureScreen(child: page) : page;
  }
}

/// Makes a public link. This one needs internet.
class ShareLinkDialog extends StatefulWidget {
  const ShareLinkDialog(this.file, {super.key});
  final Item file;
  @override
  State<ShareLinkDialog> createState() => _ShareLinkDialogState();
}

class _ShareLinkDialogState extends State<ShareLinkDialog> {
  final _password = TextEditingController();
  int _minutes = 7 * 24 * 60;
  bool _once = false, _busy = false;

  Future<void> _create() async {
    setState(() => _busy = true);
    final url = await attempt(context, () async {
      final reply = await App.instance.api!.post('/files/${widget.file.uuid}/share', {
        if (_minutes > 0) 'expires_in_minutes': _minutes,
        if (_once) 'max_downloads': 1,
        if (_password.text.isNotEmpty) 'password': _password.text,
      });
      return (reply['share'] as Json)['public_url'] as String;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (url == null) return;
    Navigator.pop(context);
    await SharePlus.instance.share(ShareParams(uri: Uri.parse(url)));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Create share link'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _minutes,
            decoration: const InputDecoration(labelText: 'Works for'),
            items: const [
              DropdownMenuItem(value: 60, child: Text('1 hour')),
              DropdownMenuItem(value: 1440, child: Text('1 day')),
              DropdownMenuItem(value: 10080, child: Text('7 days')),
              DropdownMenuItem(value: 43200, child: Text('30 days')),
              DropdownMenuItem(value: 0, child: Text('Until I remove it')),
            ],
            onChanged: (v) => setState(() => _minutes = v!),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            decoration: const InputDecoration(labelText: 'Password (optional)', helperText: 'At least 4 characters'),
          ),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('One download only'), value: _once, onChanged: (v) => setState(() => _once = v)),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: _busy ? null : _create, child: const Text('Create')),
    ],
  );
}
