import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../app.dart';
import '../data/store.dart';
import '../widgets/common.dart';
import 'files.dart' show askText;
import 'links.dart' show GroupMenu, changesOnly, groupsFor;

const repeats = {'none': 'Never', 'daily': 'Every day', 'weekdays': 'Weekdays', 'weekly': 'Every week', 'monthly': 'Every month', 'yearly': 'Every year'};

const _indigo = Color(0xFF6366F1);

class TasksTab extends StatefulWidget {
  const TasksTab({super.key});
  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  static final _views = <(IconData, Color, String, bool Function(Item))>[
    (LucideIcons.sun, const Color(0xFFF59E0B), 'My Day', isForToday),
    (LucideIcons.star, const Color(0xFFEAB308), 'Important', (t) => t.starred),
    (LucideIcons.calendarClock, _indigo, 'Planned', (t) => t.text('due_date').isNotEmpty),
    (LucideIcons.layers, const Color(0xFF06B6D4), 'All Tasks', (t) => true),
  ];

  int _view = 3;
  String? _list;
  int _status = 0; // active, completed, all
  final _quick = TextEditingController();

  @override
  void dispose() {
    _quick.dispose();
    super.dispose();
  }

  Future<void> _addQuick() async {
    final title = _quick.text.trim();
    if (title.isEmpty) return;
    _quick.clear();
    await App.instance.store.create('tasks', {
      'title': title,
      'is_completed': false,
      'repeat_interval': 'none',
      'collection': _list,
      'is_starred': _list == null && _view == 1,
      'is_hidden': false,
    });
  }

  Future<void> _addList() async {
    final name = await askText(context, 'New collection', '');
    if (name != null) await App.instance.store.create('collections', {'name': name, 'color': '#6366f1', 'icon': 'list-todo', 'is_hidden': false});
  }

  Widget _choice(Widget mark, String label, int count, bool selected, VoidCallback onTap, {Widget? menu}) {
    final ff = Ff.of(context);
    return Material(
      color: selected ? _indigo.withValues(alpha: 0.12) : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          height: 42,
          child: Row(
            children: [
              SizedBox(width: 40, child: Center(child: mark)),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: selected ? accent : ff.text2),
                ),
              ),
              ?menu,
              Container(
                height: 22,
                constraints: const BoxConstraints(minWidth: 22),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                margin: const EdgeInsets.only(right: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: selected ? accent : ff.input, borderRadius: BorderRadius.circular(11)),
                child: Text(
                  '$count',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: selected ? Colors.white : ff.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: App.instance.store,
    builder: (context, _) {
      final ff = Ff.of(context);
      final store = App.instance.store;
      final tasks = store.list('tasks');
      final active = tasks.where((t) => !t.flag('is_completed')).toList();
      final list = store.find('collections', _list);
      final inView = list == null ? _views[_view].$4 : (Item t) => t.data['collection'] == list.uuid;
      final shown = (switch (_status) {
        0 => active,
        1 => tasks.where((t) => t.flag('is_completed')),
        _ => tasks,
      }).where(inView).toList();
      if (_status != 1) shown.sort(_byDue);
      final pending = active.where(inView).length;
      return RefreshIndicator(
        onRefresh: App.instance.sync.run,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [_indigo, Color(0xFF8B5CF6)]),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(LucideIcons.squareCheck, size: 17, color: Colors.white),
                        ),
                        const SizedBox(width: 9),
                        Text('Tasks & Todos', style: heading(16)),
                      ],
                    ),
                    const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
                    for (final (i, (icon, color, label, test)) in _views.indexed)
                      _choice(
                        Icon(icon, size: 17, color: color),
                        label,
                        active.where(test).length,
                        list == null && _view == i,
                        () => setState(() {
                          _view = i;
                          _list = null;
                        }),
                      ),
                    Row(
                      children: [
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'COLLECTIONS',
                            style: TextStyle(fontSize: 11.5, letterSpacing: 0.5, fontWeight: FontWeight.w600, color: ff.textSoft),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _addList,
                          icon: const Icon(LucideIcons.plus, size: 14, color: accent),
                          label: const Text('New'),
                        ),
                      ],
                    ),
                    for (final g in groupsFor('collections'))
                      _choice(
                        Icon(Icons.circle, size: 10, color: listColor(g)),
                        g.title,
                        active.where((t) => t.data['collection'] == g.uuid).length,
                        list?.uuid == g.uuid,
                        () => setState(() => _list = g.uuid),
                        menu: Row(
                          children: [
                            ItemMark(g),
                            GroupMenu(g, keeps: 'Its tasks are kept.'),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 22, 16, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(list?.title ?? _views[_view].$3, style: heading(23)),
                        const SizedBox(height: 6),
                        Text('${_today()} · $pending pending ${pending == 1 ? 'task' : 'tasks'}', style: TextStyle(fontSize: 13, color: ff.textSoft)),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (final (i, label) in const ['Active', 'Completed', 'All'].indexed)
                              Semantics(
                                button: true,
                                selected: _status == i,
                                child: GestureDetector(
                                  onTap: () => setState(() => _status = i),
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 8),
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                    decoration: BoxDecoration(color: _status == i ? _indigo.withValues(alpha: 0.12) : null, borderRadius: BorderRadius.circular(6)),
                                    child: Text(
                                      label,
                                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _status == i ? _indigo : ff.text),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Container(
                    color: ff.soft,
                    padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
                    child: Row(
                      children: [
                        Icon(LucideIcons.circlePlus, size: 20, color: ff.textSoft),
                        Expanded(
                          child: TextField(
                            controller: _quick,
                            maxLength: 255,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _addQuick(),
                            decoration: const InputDecoration(
                              hintText: 'Add a task to this list',
                              counterText: '',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                        GradientButton('Add', small: true, onTap: _addQuick),
                      ],
                    ),
                  ),
                  for (final task in shown) ...[const Divider(), TaskRow(task)],
                  if (shown.isEmpty) ...[const Divider(), const EmptyState(LucideIcons.squareCheck, 'Nothing here', 'Add a task above.')],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  String _today() {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
  }

  static int _byDue(Item a, Item b) {
    String key(Item t) => t.text('due_date').isEmpty ? '9999' : t.text('due_date');
    return key(a).compareTo(key(b));
  }
}

/// Due today or made today, which is how the website fills My Day.
bool isForToday(Item task) {
  final today = DateTime.now().toString().substring(0, 10);
  return task.text('due_date').startsWith(today) || task.text('created_at').startsWith(today);
}

Color listColor(Item list) {
  final value = int.tryParse(list.text('color').replaceFirst('#', ''), radix: 16);
  return value == null || list.text('color').length != 7 ? _indigo : Color(0xFF000000 | value);
}

bool isOverdue(Item task) {
  final due = DateTime.tryParse(task.text('due_date'));
  if (due == null || task.flag('is_completed')) return false;
  final allDay = due.hour == 0 && due.minute == 0;
  return DateTime.now().isAfter(allDay ? DateTime(due.year, due.month, due.day + 1) : due);
}

class TaskRow extends StatelessWidget {
  const TaskRow(this.task, {super.key});
  final Item task;
  @override
  Widget build(BuildContext context) {
    final ff = Ff.of(context);
    final store = App.instance.store;
    final done = task.flag('is_completed');
    final steps = (task.data['steps'] as List? ?? []).cast<Map<String, dynamic>>();
    final list = store.find('collections', task.data['collection'] as String?);
    final badges = [
      if (list != null) TagBadge(list.title, color: listColor(list)),
      if (task.text('due_date').isNotEmpty) TagBadge(formatDate(task.text('due_date')), icon: LucideIcons.calendar, color: isOverdue(task) ? ff.danger : _indigo),
      if (steps.isNotEmpty) TagBadge('${steps.where((s) => s['is_completed'] == true).length}/${steps.length}', icon: LucideIcons.listTodo, color: ff.textSoft),
    ];
    return InkWell(
      onTap: () => open(context, TaskForm(task: task)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        child: Row(
          children: [
            IconButton(
              tooltip: done ? 'Mark as not done' : 'Mark as done',
              onPressed: () => store.edit(task, {'is_completed': !done}),
              icon: Icon(done ? LucideIcons.circleCheck : LucideIcons.circle, size: 23, color: done ? const Color(0xFF10B981) : ff.textSoft.withValues(alpha: 0.6)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: done ? ff.textSoft : ff.text, decoration: done ? TextDecoration.lineThrough : null),
                  ),
                  if (badges.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(spacing: 6, runSpacing: 6, children: badges),
                    ),
                ],
              ),
            ),
            ItemMark(task, star: false),
            IconButton(
              tooltip: task.starred ? 'Remove star' : 'Star',
              onPressed: () => store.edit(task, {'is_starred': !task.starred}),
              icon: Icon(LucideIcons.star, size: 17, color: task.starred ? const Color(0xFFF59E0B) : ff.textSoft.withValues(alpha: 0.5)),
            ),
          ],
        ),
      ),
    );
  }
}

class TaskForm extends StatefulWidget {
  const TaskForm({super.key, this.task, this.hidden = false, this.list});
  final Item? task;
  final bool hidden;
  final String? list;
  @override
  State<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<TaskForm> {
  late final _task = widget.task;
  late final _title = TextEditingController(text: _task?.title), _notes = TextEditingController(text: _task?.text('notes'));
  late String? _due = _task?.data['due_date'] as String?, _remind = _task?.data['remind_at'] as String?;
  late String _repeat = _task?.text('repeat_interval') ?? 'none';
  late String? _list = App.instance.store.find('collections', (_task?.data['collection'] ?? widget.list) as String?)?.uuid;
  late bool _starred = _task?.starred ?? false, _hidden = _task?.hidden ?? widget.hidden;
  late final List<(Json, TextEditingController)> _steps = [
    for (final s in (_task?.data['steps'] as List? ?? []).cast<Json>()) ({...s}, TextEditingController(text: '${s['title']}')),
  ];
  late final Json _before = _values();

  @override
  void initState() {
    super.initState();
    _before; // read it before anything is typed
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    for (final (_, controller) in _steps) {
      controller.dispose();
    }
    super.dispose();
  }

  Json _values() => {
    'title': _title.text.trim(),
    'notes': _notes.text.trim(),
    'due_date': _due,
    'remind_at': _remind,
    'repeat_interval': _repeat,
    'collection': _list,
    'is_starred': _starred,
    'is_hidden': _hidden,
    'steps': [
      for (final (step, controller) in _steps)
        if (controller.text.trim().isNotEmpty) {...step, 'title': controller.text.trim()},
    ],
  };

  Future<void> _pick(String? current, void Function(String?) set, {required bool needTime}) async {
    final start = DateTime.tryParse(current ?? '') ?? DateTime.now();
    final day = await showDatePicker(context: context, initialDate: start, firstDate: DateTime(2000), lastDate: DateTime(2100));
    if (day == null || !mounted) return;
    final hasTime = current != null && !current.endsWith('00:00');
    final time = await showTimePicker(
      context: context,
      initialTime: hasTime ? TimeOfDay.fromDateTime(start) : const TimeOfDay(hour: 9, minute: 0),
      cancelText: needTime ? null : 'No time',
    );
    if (!mounted || (time == null && needTime)) return;
    setState(() => set(DateTime(day.year, day.month, day.day, time?.hour ?? 0, time?.minute ?? 0).toString().substring(0, 16)));
  }

  Widget _dateRow(String label, IconData icon, String empty, String? value, void Function(String?) set, {bool needTime = false}) {
    final ff = Ff.of(context);
    return Labeled(
      label,
      Material(
        color: ff.input,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: ff.border),
        ),
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.only(left: 14, right: 4),
          leading: Icon(icon, size: 18),
          title: Text(
            value == null ? empty : formatDate(value),
            style: value == null ? TextStyle(fontWeight: FontWeight.w400, color: ff.textSoft) : null,
          ),
          trailing: value == null ? null : IconButton(tooltip: 'Clear', icon: const Icon(LucideIcons.x, size: 17), onPressed: () => setState(() => set(null))),
          onTap: () => _pick(value, set, needTime: needTime),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lists = groupsFor('collections');
    final current = App.instance.store.find('collections', _list);
    final page = FormScreen(
      parent: 'Tasks',
      title: _task == null ? 'New Task' : 'Edit Task',
      subtitle: 'What to do, and when.',
      saveLabel: 'Save Task',
      changed: () => !sameValue(_values(), _before),
      onSave: () async {
        final store = App.instance.store;
        _task == null ? await store.create('tasks', {..._values(), 'is_completed': false}) : await store.edit(_task, changesOnly(_before, _values()));
      },
      actions: [
        if (_task != null)
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(LucideIcons.trash2),
            onPressed: () async {
              if (!await confirm(context, 'Delete this task?', 'It is also deleted on the website.', 'Delete')) return;
              await App.instance.store.delete(_task);
              if (context.mounted) Navigator.pop(context);
            },
          ),
      ],
      sections: [
        FormSection(LucideIcons.squareCheck, 'The Task', 'What needs to be done', [
          Labeled(
            'Title',
            TextFormField(
              controller: _title,
              maxLength: 255,
              decoration: const InputDecoration(hintText: 'e.g. Pay the electricity bill', counterText: ''),
              validator: notEmpty,
            ),
          ),
          Labeled(
            'Notes',
            TextFormField(
              controller: _notes,
              minLines: 3,
              maxLines: 8,
              maxLength: 5000,
              decoration: const InputDecoration(hintText: 'Any details', counterText: ''),
            ),
          ),
          Labeled(
            'Steps',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, (step, controller)) in _steps.indexed)
                  Padding(
                    key: ObjectKey(controller),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Checkbox(value: step['is_completed'] == true, onChanged: (v) => setState(() => step['is_completed'] = v)),
                        Expanded(
                          child: TextField(
                            controller: controller,
                            maxLength: 255,
                            decoration: const InputDecoration(hintText: 'Step', counterText: ''),
                          ),
                        ),
                        IconButton(tooltip: 'Remove step', icon: const Icon(LucideIcons.x, size: 17), onPressed: () => setState(() => _steps.removeAt(i))),
                      ],
                    ),
                  ),
                SoftButton(
                  'Add a step',
                  icon: LucideIcons.plus,
                  small: true,
                  onTap: () => setState(() => _steps.add(({'uuid': const Uuid().v4(), 'title': '', 'is_completed': false}, TextEditingController()))),
                ),
              ],
            ),
          ),
        ]),
        FormSection(LucideIcons.calendar, 'When', 'Due date, reminder and repeat', [
          _dateRow('Due date', LucideIcons.calendar, 'No due date', _due, (v) => _due = v),
          _dateRow('Remind me', LucideIcons.bell, 'No reminder', _remind, (v) => _remind = v, needTime: true),
          Labeled(
            'Repeat',
            DropdownButtonFormField<String>(
              initialValue: _repeat,
              items: [
                for (final e in {...repeats, if (!repeats.containsKey(_repeat)) _repeat: 'Custom'}.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _repeat = v!),
            ),
          ),
        ]),
        FormSection(LucideIcons.tag, 'Organisation', 'Where to find it later', [
          Labeled(
            'Collection',
            DropdownButtonFormField<String?>(
              initialValue: _list,
              isExpanded: true,
              items: [
                const DropdownMenuItem(child: Text('None')),
                for (final g in [...lists, if (current != null && !lists.contains(current)) current])
                  DropdownMenuItem(
                    value: g.uuid,
                    child: Text(g.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _list = v),
            ),
          ),
          switchRow('Star', LucideIcons.star, _starred, (v) => setState(() => _starred = v)),
          switchRow('Hidden', LucideIcons.eyeOff, _hidden, (v) => setState(() => _hidden = v)),
        ]),
      ],
    );
    return _task?.hidden == true ? SecureScreen(child: page) : page;
  }
}
