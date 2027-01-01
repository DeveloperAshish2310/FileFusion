import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app.dart';
import '../data/api.dart';
import '../data/phone.dart';
import '../data/store.dart';

const accent = Color(0xFFD97757);
const accentDark = Color(0xFFB8542E);
const accentGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [accent, accentDark]);

/// The website's colours, from resources/css/filefusion.css.
class Ff {
  const Ff._(
    this.bg,
    this.soft,
    this.card,
    this.input,
    this.border,
    this.text,
    this.text2,
    this.textSoft,
    this.iconBg,
    this.track,
    this.danger,
    this.dangerBorder,
    this.dangerSoft,
  );

  static const light = Ff._(
    Color(0xFFF6F6F9),
    Color(0xFFF9FAFD),
    Colors.white,
    Color(0xFFF4F5F8),
    Color(0xFFDDDEE2),
    Color(0xFF1E1F26),
    Color(0xFF565761),
    Color(0xFF6C6D75),
    Color(0xFFFBE9E4),
    Color(0xFFE3E4E9),
    Color(0xFFC92F33),
    Color(0xFFF8A49D),
    Color(0xFFFFD9D4),
  );
  static const dark = Ff._(
    Color(0xFF0E0F16),
    Color(0xFF15151C),
    Color(0xFF17181F),
    Color(0xFF1E1F26),
    Color(0xFF2C2D35),
    Color(0xFFF1F1F6),
    Color(0xFFB6B7BE),
    Color(0xFF8E9097),
    Color(0xFF3B2A28),
    Color(0xFF2C2D35),
    Color(0xFFF05653),
    Color(0xFF742E2B),
    Color(0xFF521615),
  );
  static const sidebar = Color(0xFF150E0A);

  static Ff of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color bg, soft, card, input, border, text, text2, textSoft, iconBg, track, danger, dangerBorder, dangerSoft;
}

const headingFont = 'Outfit';
TextStyle heading(double size, {FontWeight weight = FontWeight.w700}) => TextStyle(fontFamily: headingFont, fontSize: size, fontWeight: weight, letterSpacing: -0.4, height: 1.25);

/// Made once. A new theme on every store change would rebuild and animate the whole app.
final _themes = {for (final b in Brightness.values) b: _makeTheme(b)};
ThemeData appTheme(Brightness brightness) => _themes[brightness]!;

ThemeData _makeTheme(Brightness brightness) {
  final ff = brightness == Brightness.dark ? Ff.dark : Ff.light;
  final colors = ColorScheme.fromSeed(seedColor: accent, brightness: brightness).copyWith(
    primary: accent,
    onPrimary: Colors.white,
    surface: ff.bg,
    onSurface: ff.text,
    onSurfaceVariant: ff.textSoft,
    surfaceContainerLow: ff.card,
    surfaceContainer: ff.card,
    surfaceContainerHigh: ff.card,
    surfaceContainerHighest: ff.track,
    outlineVariant: ff.border,
    error: ff.danger,
  );
  OutlineInputBorder line(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: width),
  );
  final base = ThemeData(brightness: brightness, fontFamily: 'Inter');
  return ThemeData(
    colorScheme: colors,
    fontFamily: 'Inter',
    textTheme: base.textTheme
        .apply(bodyColor: ff.text, displayColor: ff.text)
        .copyWith(
          bodyLarge: TextStyle(fontSize: 15, letterSpacing: 0, color: ff.text),
          titleMedium: TextStyle(fontSize: 15, letterSpacing: 0, fontWeight: FontWeight.w400, color: ff.text),
          bodyMedium: TextStyle(fontSize: 14, letterSpacing: 0, color: ff.text),
        ),
    scaffoldBackgroundColor: ff.bg,
    dividerTheme: DividerThemeData(color: ff.border, space: 1, thickness: 1),
    iconTheme: IconThemeData(color: ff.text2, size: 20),
    appBarTheme: AppBarTheme(
      backgroundColor: ff.card,
      foregroundColor: ff.text,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: ff.border)),
      titleTextStyle: heading(18).copyWith(color: ff.text),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: ff.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: ff.border),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: ff.text2,
      titleTextStyle: TextStyle(fontFamily: 'Inter', letterSpacing: 0, fontSize: 14, fontWeight: FontWeight.w600, color: ff.text),
      subtitleTextStyle: TextStyle(fontFamily: 'Inter', letterSpacing: 0, fontSize: 13, color: ff.textSoft),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ff.input,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: TextStyle(fontSize: 14, color: ff.textSoft),
      border: line(ff.border),
      enabledBorder: line(ff.border),
      focusedBorder: line(accent, 1.5),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ff.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: heading(18).copyWith(color: ff.text),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: ff.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,
        textStyle: const TextStyle(fontFamily: 'Inter', letterSpacing: 0, fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? Colors.white : ff.textSoft),
      trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? accent : ff.track),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent, linearTrackColor: ff.track),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF202124),
      contentTextStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

/// Which page of the panel is open. See [Pages].
final currentPage = ValueNotifier(Pages.home);

/// The first five are the tabs at the bottom. The rest open from the side menu.
abstract final class Pages {
  static const home = 0, files = 1, links = 2, vault = 3, private = 4, tasks = 5, categories = 6;
}

void toast(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs something that can fail, and shows why if it does.
Future<T?> attempt<T>(BuildContext context, Future<T> Function() action) async {
  try {
    return await action();
  } on ApiException catch (e) {
    if (context.mounted) toast(context, e.message);
  } catch (e, stack) {
    debugPrint('$e\n$stack');
    if (context.mounted) toast(context, 'Something went wrong. Please try again.');
  }
  return null;
}

Future<bool> confirm(BuildContext context, String title, String text, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
    ) ??
    false;

Future<void> copy(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) toast(context, '$what copied');
}

Future<T?> open<T>(BuildContext context, Widget screen) => Navigator.push<T>(context, MaterialPageRoute(builder: (_) => screen));

Future<T?> sheet<T>(BuildContext context, List<Widget> children) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  ),
);

String formatSize(num bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble(), unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 || value >= 100 ? 0 : 1)} ${units[unit]}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Today", "Tomorrow, 9:30 AM" or "3 Feb 2027".
String formatDate(String stored, {bool time = true}) {
  final date = DateTime.tryParse(stored);
  if (date == null) return '';
  final now = DateTime.now();
  final days = DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final day = switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => '${date.day} ${_months[date.month - 1]}${date.year == now.year ? '' : ' ${date.year}'}',
  };
  if (!time || (date.hour == 0 && date.minute == 0)) return day;
  return '$day, ${date.hour % 12 == 0 ? 12 : date.hour % 12}:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
}

/// "Jan 01, 2027", as the website writes it.
String formatDay(String stored) {
  final date = DateTime.tryParse(stored);
  return date == null ? '' : '${_months[date.month - 1]} ${date.day.toString().padLeft(2, '0')}, ${date.year}';
}

String formatAgo(String stored) {
  final date = DateTime.tryParse(stored);
  if (date == null) return '';
  final minutes = DateTime.now().difference(date).inMinutes;
  String many(int n, String unit) => '$n $unit${n == 1 ? '' : 's'} ago';
  if (minutes < 1) return 'just now';
  if (minutes < 60) return many(minutes, 'minute');
  if (minutes < 1440) return many(minutes ~/ 60, 'hour');
  return minutes < 43200 ? many(minutes ~/ 1440, 'day') : formatDay(stored);
}

/// The website's main button.
class GradientButton extends StatelessWidget {
  const GradientButton(this.label, {super.key, this.icon, required this.onTap, this.wide = false, this.small = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool wide, small;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? 0.6 : 1,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: accentGradient,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.28), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: _ButtonBody(label, icon: icon, onTap: onTap, color: Colors.white, wide: wide, small: small),
    ),
  );
}

/// The website's second button.
class SoftButton extends StatelessWidget {
  const SoftButton(this.label, {super.key, this.icon, required this.onTap, this.wide = false, this.small = false, this.danger = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool wide, small, danger;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ff.input,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: danger ? ff.dangerBorder : ff.border),
      ),
      child: _ButtonBody(label, icon: icon, onTap: onTap, color: danger ? ff.danger : ff.text, wide: wide, small: small),
    );
  }
}

class _ButtonBody extends StatelessWidget {
  const _ButtonBody(this.label, {this.icon, this.onTap, required this.color, required this.wide, required this.small});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final bool wide, small;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: small ? 36 : 44),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
            child: Row(
              mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontSize: small ? 13 : 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// "Visible Files | Hidden Vault", and other pairs.
class SegmentToggle extends StatelessWidget {
  const SegmentToggle({super.key, required this.items, required this.selected, required this.onSelected});
  final List<(IconData, String)> items;
  final int selected;
  final void Function(int) onSelected;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ff.input,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ff.border),
      ),
      child: Row(
        children: [
          for (final (i, (icon, label)) in items.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 38,
                    decoration: BoxDecoration(
                      color: i == selected ? ff.card : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: i == selected ? [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 4, offset: const Offset(0, 1))] : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 15, color: i == selected ? ff.text : ff.textSoft),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: i == selected ? ff.text : ff.textSoft),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A rounded filter, filled when it is on.
class PillChip extends StatelessWidget {
  const PillChip(this.label, {super.key, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            gradient: selected ? accentGradient : null,
            color: selected ? null : ff.input,
            borderRadius: BorderRadius.circular(20),
            border: selected ? null : Border.all(color: ff.border),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? Colors.white : ff.text2),
          ),
        ),
      ),
    );
  }
}

class TagBadge extends StatelessWidget {
  const TagBadge(this.label, {super.key, this.color = accent, this.icon});
  final String label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: color == accent ? Ff.of(context).iconBg : color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(7)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 5)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ),
      ],
    ),
  );
}

/// The dark row of actions in the corner of a card.
class ActionBar extends StatelessWidget {
  const ActionBar(this.actions, {super.key});
  final List<(IconData, String, VoidCallback, Color?)> actions;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: const Color(0xFF4B5563), borderRadius: BorderRadius.circular(10)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (icon, label, onTap, color) in actions)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Tooltip(
              message: label,
              child: Material(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(7),
                child: InkWell(
                  borderRadius: BorderRadius.circular(7),
                  onTap: onTap,
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Icon(icon, size: 16, color: color ?? Colors.white, semanticLabel: label),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class PageHeader extends StatelessWidget {
  const PageHeader(this.title, this.subtitle, {super.key});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: heading(24)),
        const SizedBox(height: 5),
        Text(subtitle, style: TextStyle(fontSize: 15, height: 1.5, color: Ff.of(context).text2)),
      ],
    ),
  );
}

/// A card with an icon, a title and a link, as on the dashboard.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.icon, required this.title, this.color = accent, this.link, this.onLink, required this.children});
  final IconData icon;
  final String title;
  final Color color;
  final String? link;
  final VoidCallback? onLink;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(title, overflow: TextOverflow.ellipsis, style: heading(16)),
                  ),
                  if (link != null)
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: onLink,
                      child: Row(
                        children: [
                          Text(link!),
                          const SizedBox(width: 4),
                          const Icon(LucideIcons.chevronRight, size: 15, color: accent),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
    child: Text(text, style: heading(16)),
  );
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color = accent, this.size = 36});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color == accent ? Ff.of(context).iconBg : color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(10)),
    child: Icon(icon, color: color, size: size * 0.46),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.title, this.text, {super.key});
  final IconData icon;
  final String title, text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
    child: Column(
      children: [
        IconTile(icon, size: 56),
        const SizedBox(height: 14),
        Text(title, style: heading(17)),
        const SizedBox(height: 6),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(height: 1.5, color: Ff.of(context).textSoft),
        ),
      ],
    ),
  );
}

/// A small mark on items that are not on the website yet, or need a decision.
class ItemMark extends StatelessWidget {
  const ItemMark(this.item, {super.key, this.star = true});
  final Item item;
  final bool star;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    Widget mark(IconData icon, Color color, String label) => Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Icon(icon, size: 16, color: color, semanticLabel: label),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (star && item.starred) mark(LucideIcons.star, const Color(0xFFF59E0B), 'Starred'),
        if (item.needsAttention) mark(LucideIcons.circleAlert, ff.danger, 'Needs attention') else if (item.pending) mark(LucideIcons.cloudUpload, ff.textSoft, 'Waiting to sync'),
      ],
    );
  }
}

/// A page of the panel: title, visible or hidden switch, buttons, search, filters and the items.
class ListTab extends StatefulWidget {
  const ListTab({
    super.key,
    required this.title,
    required this.subtitle,
    required this.noun,
    required this.hint,
    required this.rows,
    required this.buttons,
    this.filters,
    this.viewSetting,
    this.secure = false,
    required this.page,
  });

  final String title, subtitle, noun, hint;
  final List<Widget> Function(BuildContext context, String search, bool hidden, bool grid) rows;
  final List<Widget> Function(bool hidden) buttons;
  final Widget? filters;

  /// Where the choice between cards and a list is kept. Null if there is only one view.
  final String? viewSetting;
  final bool secure;

  /// Its number in [Pages].
  final int page;

  @override
  State<ListTab> createState() => _ListTabState();
}

class _ListTabState extends State<ListTab> {
  final _search = TextEditingController();
  bool _hidden = false;
  bool _guarded = false;

  bool get _active => currentPage.value == widget.page;

  @override
  void initState() {
    super.initState();
    App.instance.lock.addListener(_hide);
    currentPage.addListener(_hide);
    _guard();
  }

  /// Hidden items are put away when the page or the app is left.
  void _hide() {
    if (_hidden && mounted && (App.instance.lock.locked || !_active)) setState(() => _hidden = false);
    _guard();
  }

  void _guard() {
    final want = _active && (widget.secure || _hidden);
    if (want == _guarded) return;
    _guarded = want;
    want ? ScreenGuard.on() : ScreenGuard.off();
  }

  @override
  void dispose() {
    App.instance.lock.removeListener(_hide);
    currentPage.removeListener(_hide);
    if (_guarded) ScreenGuard.off();
    _search.dispose();
    super.dispose();
  }

  Future<void> _show(bool hidden) async {
    if (hidden && !_hidden && await attempt(context, () => App.instance.lock.prove('Show hidden items')) != true) return;
    if (!mounted) return;
    setState(() => _hidden = hidden);
    _guard();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: App.instance.sync.run,
    child: ListenableBuilder(
      listenable: App.instance.store,
      builder: (context, _) {
        final store = App.instance.store;
        final setting = widget.viewSetting;
        final grid = setting != null && store.settings[setting] != 'list';
        final rows = widget.rows(context, _search.text, _hidden, grid);
        final top = [
          PageHeader(widget.title, widget.subtitle),
          SegmentToggle(items: [(LucideIcons.eye, 'Visible ${widget.noun}'), (LucideIcons.lock, 'Hidden Vault')], selected: _hidden ? 1 : 0, onSelected: (i) => _show(i == 1)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: widget.buttons(_hidden)),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    prefixIcon: const Icon(LucideIcons.search, size: 17),
                    suffixIcon: _search.text.isEmpty ? null : IconButton(tooltip: 'Clear', icon: const Icon(LucideIcons.x, size: 17), onPressed: () => setState(_search.clear)),
                  ),
                ),
              ),
              if (setting != null) ...[const SizedBox(width: 10), _ViewToggle(grid: grid, onChanged: (g) => store.setSetting(setting, g ? 'grid' : 'list'))],
            ],
          ),
          if (widget.filters != null) Padding(padding: const EdgeInsets.only(top: 14), child: widget.filters),
          const SizedBox(height: 16),
        ];
        return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          itemCount: top.length + rows.length,
          itemBuilder: (_, i) => i < top.length ? top[i] : rows[i - top.length],
        );
      },
    ),
  );
}

class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.grid, required this.onChanged});
  final bool grid;
  final void Function(bool) onChanged;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    Widget side(IconData icon, String label, bool value) => Semantics(
      button: true,
      selected: grid == value,
      label: label,
      child: GestureDetector(
        onTap: () => onChanged(value),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: grid == value ? ff.card : Colors.transparent, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: grid == value ? accent : ff.textSoft),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ff.input,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ff.border),
      ),
      child: Row(children: [side(LucideIcons.layoutGrid, 'Show as cards', true), side(LucideIcons.menu, 'Show as a list', false)]),
    );
  }
}

/// Puts rows in one card with lines between them, as the website's lists do.
List<Widget> joinedRows(BuildContext context, List<Widget> rows) {
  final ff = Ff.of(context);
  final side = BorderSide(color: ff.border);
  return [
    for (final (i, row) in rows.indexed)
      Material(
        color: ff.card,
        clipBehavior: Clip.antiAlias,
        shape: _RowShape(first: i == 0, last: i == rows.length - 1, side: side),
        child: row,
      ),
  ];
}

class _RowShape extends ShapeBorder {
  const _RowShape({required this.first, required this.last, required this.side});
  final bool first, last;
  final BorderSide side;

  BorderRadius get _radius => BorderRadius.vertical(top: Radius.circular(first ? 16 : 0), bottom: Radius.circular(last ? 16 : 0));
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.fromLTRB(1, first ? 1 : 0, 1, 1);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(_radius.toRRect(rect));
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    // The top line of a row is the bottom line of the one above it
    final line = first ? rect.deflate(0.5) : Rect.fromLTRB(rect.left + 0.5, rect.top - 0.5, rect.right - 0.5, rect.bottom - 0.5);
    canvas.drawRRect(_radius.toRRect(line), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => this;
}

/// Blocks screenshots while it is on screen.
class SecureScreen extends StatefulWidget {
  const SecureScreen({super.key, required this.child});
  final Widget child;
  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  @override
  void initState() {
    super.initState();
    ScreenGuard.on();
  }

  @override
  void dispose() {
    ScreenGuard.off();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A label above its field.
class Labeled extends StatelessWidget {
  const Labeled(this.label, this.child, {super.key});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          label,
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Ff.of(context).text2),
        ),
      ),
      MergeSemantics(
        child: Semantics(label: label, child: child),
      ),
    ],
  );
}

/// One part of a form, with the website's icon heading.
class FormSection extends StatelessWidget {
  const FormSection(this.icon, this.title, this.subtitle, this.children, {super.key});
  final IconData icon;
  final String title, subtitle;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          IconTile(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: heading(15.5, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 12.5, color: Ff.of(context).textSoft)),
              ],
            ),
          ),
        ],
      ),
      for (final child in children) Padding(padding: const EdgeInsets.only(top: 18), child: child),
    ],
  );
}

/// A form page. Going back with changes asks first.
class FormScreen extends StatefulWidget {
  const FormScreen({
    super.key,
    required this.parent,
    required this.title,
    required this.subtitle,
    required this.onSave,
    required this.sections,
    this.changed,
    this.actions = const [],
    this.saveLabel = 'Save',
  });
  final String parent, title, subtitle, saveLabel;
  final Future<void> Function() onSave;
  final List<Widget> sections;
  final bool Function()? changed;
  final List<Widget> actions;
  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  final _form = GlobalKey<FormState>();
  bool _saving = false;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final done = await attempt(context, () async {
      await widget.onSave();
      return true;
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (done == true) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) async {
      if (popped) return;
      final leave = widget.changed?.call() != true || await confirm(context, 'Discard changes?', 'What you typed has not been saved.', 'Discard');
      if (leave && context.mounted) Navigator.pop(context);
    },
    child: Scaffold(
      appBar: AppBar(title: Text(widget.parent), actions: widget.actions),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(widget.title, widget.subtitle),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, section) in widget.sections.indexed) ...[if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider()), section],
                      const SizedBox(height: 24),
                      GradientButton(widget.saveLabel, icon: LucideIcons.check, wide: true, onTap: _saving ? null : _save),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String? notEmpty(String? value) => value == null || value.trim().isEmpty ? 'Please fill this in' : null;

Widget switchRow(String label, IconData icon, bool value, void Function(bool) onChanged) => Builder(
  builder: (context) => Material(
    color: Ff.of(context).input,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: Ff.of(context).border),
    ),
    child: SwitchListTile(dense: true, title: Text(label), secondary: Icon(icon, size: 18), value: value, onChanged: onChanged),
  ),
);
