import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../db.dart';
import '../notification_helper.dart';
import '../settings_page.dart';
import '../stats_page.dart';
import 'quotes_page.dart';
import 'search_page.dart';

class TasksPage extends StatefulWidget {
  final ThemeMode mode;
  final VoidCallback onToggleMode;
  final VoidCallback? onRefreshAll;
  final VoidCallback? onNavigateToMath;
  const TasksPage({
    super.key,
    required this.mode,
    required this.onToggleMode,
    this.onRefreshAll,
    this.onNavigateToMath,
  });
  @override
  State<TasksPage> createState() => TasksPageState();
}

class TasksPageState extends State<TasksPage> {
  DateTime _sel = DateTime.now();
  List<DayTask> _tasks = [];
  Map<int, int> _streaks = {};
  Quote? _quote;
  int _todayMathDone = 0;
  bool _loading = true;
  bool _showSkipped = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> refresh() => _load();

  Future<void> _load() async {
    setState(() => _loading = true);
    final l = await DB.forDate(_sel);
    final s = await DB.streaks(DateTime.now());
    final q = await DB.todayQuote();
    final mathDone = (await DB.todayCompletedTopics()).length;
    await DB.logDaily(_sel, l.length, l.where((t) => t.done).length);
    setState(() {
      _tasks = l;
      _streaks = s;
      _quote = q;
      _todayMathDone = mathDone;
      _loading = false;
    });
    NotificationHelper.syncAll();
  }

  void _shift(int d) {
    setState(() => _sel = _sel.add(Duration(days: d)));
    _load();
  }

  Future<void> _pickDate() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _sel,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (p != null) {
      setState(() => _sel = p);
      _load();
    }
  }

  Future<void> _onReorder(int oldI, int newI) async {
    if (newI > oldI) newI--;
    final moved = _tasks.removeAt(oldI);
    _tasks.insert(newI, moved);
    setState(() {});
    final prev = newI > 0 ? _tasks[newI - 1].todo.sortOrder : null;
    final next = newI < _tasks.length - 1
        ? _tasks[newI + 1].todo.sortOrder
        : null;
    int ord;
    if (prev == null && next == null)
      ord = 1000;
    else if (prev == null)
      ord = next! - 1000;
    else if (next == null)
      ord = prev + 1000;
    else
      ord = (prev + next) ~/ 2;
    await DB.updateSortOrder(moved.todo.id!, ord);
  }

  Future<void> openAddSheet({Todo? existing}) => _openSheet(existing: existing);

  Future<void> _openSheet({Todo? existing}) async {
    final s = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddTodoSheet(initialDate: _sel, existing: existing),
    );
    if (s == true) _load();
  }

  Future<void> _openOverride(DayTask dt) async {
    final r = await showModalBottomSheet<Map<String, dynamic>?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => OverrideSheet(dt: dt),
    );
    if (r == null) return;
    if (r['reset'] == true)
      await DB.removeOverride(dt.todo.id!, _sel);
    else
      await DB.setOverride(
        dt.todo.id!,
        _sel,
        r['title'] as String,
        r['description'] as String?,
        r['dueTime'] as String?,
      );
    _load();
  }

  Future<void> _confirmDelete(Todo t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this task?'),
        content: Text('This will remove "${t.title}" and all its history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await DB.delete(t.id!);
      _load();
    }
  }

  Future<void> _openMenu(DayTask dt) async {
    final a = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Edit series'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            if (!dt.carriedOver)
              ListTile(
                leading: Icon(dt.overridden ? Icons.restart_alt : Icons.tune),
                title: Text(
                  dt.overridden
                      ? 'Reset to series default'
                      : 'Override this day',
                ),
                onTap: () => Navigator.pop(context, 'override'),
              ),
            ListTile(
              leading: Icon(
                dt.skipped ? Icons.undo : Icons.event_busy_outlined,
              ),
              title: Text(dt.skipped ? 'Unskip this day' : 'Skip this day'),
              onTap: () => Navigator.pop(context, 'skip'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text(
                'Delete series',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (a == 'edit') await _openSheet(existing: dt.todo);
    if (a == 'override') await _openOverride(dt);
    if (a == 'skip') {
      final target = dt.carriedOverFrom ?? _sel;
      await DB.toggleSkip(dt.todo.id!, target, !dt.skipped);
      _load();
    }
    if (a == 'delete') await _confirmDelete(dt.todo);
  }

  Future<void> _openQuotes() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const QuotesScreen()));
    _load();
  }

  Color _pc(int p) => p == 1
      ? Colors.red
      : p == 2
      ? Colors.orange
      : Colors.blue;
  String _t12(String hhmm) {
    final h = int.parse(hhmm.split(':')[0]);
    final m = int.parse(hhmm.split(':')[1]);
    return '${h % 12 == 0 ? 12 : h % 12}:${m.toString().padLeft(2, '0')} ${h >= 12 ? "PM" : "AM"}';
  }

  String _sub(DayTask dt) {
    const n = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final t = dt.todo;
    final e = t.endDate != null ? ' · until ${t.endDate}' : '';
    String s;
    switch (t.recurrence) {
      case 'daily':
        s = 'Every day · from ${t.date}$e';
        break;
      case 'weekly':
        s = 'Weekly: ${t.weekdays.map((d) => n[d]).join(', ')} · from ${t.date}$e';
        break;
      default:
        s = 'One-time · ${t.date}';
    }
    if (dt.displayTime != null) s = '${_t12(dt.displayTime!)} · $s';
    if (dt.overridden) s = '✏️ Override · $s';
    if (dt.carriedOver)
      s = '⚠️ Overdue from ${DateFormat('d MMM').format(dt.carriedOverFrom!)} · $s';
    return s;
  }

  @override
  Widget build(BuildContext ctx) {
    final label = DateFormat('EEEE, d MMM yyyy').format(_sel);
    final vis = _showSkipped
        ? _tasks
        : _tasks.where((t) => !t.skipped).toList();
    final skipped = _tasks.where((t) => t.skipped).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tasks'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Search',
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SearchPage())),
          ),
          if (skipped > 0)
            IconButton(
              icon: Icon(
                _showSkipped ? Icons.visibility : Icons.visibility_off,
              ),
              onPressed: () => setState(() => _showSkipped = !_showSkipped),
            ),
          IconButton(
            icon: const Icon(Icons.insights),
            tooltip: 'My Progress',
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const StatsPage())),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SettingsPage(onRefreshAll: widget.onRefreshAll),
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              widget.mode == ThemeMode.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: widget.onToggleMode,
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: _pickDate,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _openQuotes,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Theme.of(ctx).colorScheme.primary.withOpacity(0.12),
                      Theme.of(ctx).colorScheme.secondary.withOpacity(0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(ctx).colorScheme.primary.withOpacity(0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.format_quote,
                      color: Theme.of(ctx).colorScheme.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _quote == null
                          ? Text(
                              'Add your first quote →',
                              style: TextStyle(
                                color: Theme.of(ctx).colorScheme.primary,
                                fontStyle: FontStyle.italic,
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _quote!.text,
                                  style: const TextStyle(
                                    fontStyle: FontStyle.italic,
                                    fontSize: 13,
                                    height: 1.35,
                                  ),
                                ),
                                if (_quote!.author != null &&
                                    _quote!.author!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    '— ${_quote!.author}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(ctx).colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: Theme.of(ctx).colorScheme.primary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: widget.onNavigateToMath,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.green.withOpacity(0.12),
                      Colors.teal.withOpacity(0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.calculate,
                          color: Colors.green,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          "Today's Math Goal",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '$_todayMathDone / 15',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _todayMathDone >= 15
                                ? Colors.green
                                : Colors.orange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (_todayMathDone / 15).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: Colors.green.withOpacity(0.15),
                        valueColor: AlwaysStoppedAnimation(
                          _todayMathDone >= 15 ? Colors.green : Colors.orange,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _todayMathDone >= 15
                          ? '✅ All topics done!'
                          : '${15 - _todayMathDone} topics to go',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _shift(-1),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _shift(1),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : vis.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _tasks.isEmpty
                            ? 'No tasks for this day.\nTap + to add one.'
                            : 'All tasks hidden or skipped.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    itemCount: vis.length,
                    onReorder: _onReorder,
                    itemBuilder: (_, i) {
                      final dt = vis[i];
                      final t = dt.todo;
                      final strike = dt.done || dt.skipped;
                      final streak = t.recurrence == 'daily'
                          ? (_streaks[t.id] ?? 0)
                          : 0;
                      return Card(
                        key: ValueKey(
                          '${t.id}_${dt.carriedOverFrom?.toIso8601String() ?? 'n'}',
                        ),
                        margin: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        color: dt.carriedOver
                            ? Colors.orange.withOpacity(0.1)
                            : null,
                        child: ListTile(
                          leading: Checkbox(
                            value: dt.done,
                            onChanged: dt.skipped
                                ? null
                                : (v) async {
                                    final target = dt.carriedOverFrom ?? _sel;
                                    await DB.toggleDone(t.id!, target, v!);
                                    _load();
                                  },
                          ),
                          title: Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: _pc(t.priority),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${t.priority}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  dt.displayTitle,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    decoration: strike
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: dt.skipped
                                        ? Colors.orange
                                        : (dt.done ? Colors.grey : null),
                                  ),
                                ),
                              ),
                              if (streak > 0) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.local_fire_department,
                                  color: Colors.orange,
                                  size: 16,
                                ),
                                Text(
                                  '$streak',
                                  style: const TextStyle(
                                    color: Colors.orange,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            _sub(dt),
                            style: TextStyle(
                              fontSize: 12,
                              color: dt.skipped ? Colors.orange : null,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ReorderableDragStartListener(
                                index: i,
                                child: const Icon(Icons.drag_handle),
                              ),
                              IconButton(
                                icon: const Icon(Icons.more_vert),
                                onPressed: () => _openMenu(dt),
                              ),
                            ],
                          ),
                          onLongPress: () => _openMenu(dt),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openSheet(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class AddTodoSheet extends StatefulWidget {
  final DateTime initialDate;
  final Todo? existing;
  const AddTodoSheet({super.key, required this.initialDate, this.existing});
  @override
  State<AddTodoSheet> createState() => _AddTodoSheetState();
}

class _AddTodoSheetState extends State<AddTodoSheet> {
  final _ti = TextEditingController();
  final _de = TextEditingController();
  late DateTime _start;
  DateTime? _end;
  String _rec = 'once';
  Set<int> _wd = {DateTime.now().weekday};
  int _pri = 2;
  String? _time;
  bool _saving = false;
  static const _dl = ['', 'M', 'T', 'W', 'T', 'F', 'S', 'S'];
  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _ti.text = e.title;
      _de.text = e.description ?? '';
      _start = DateTime.parse(e.date);
      _end = e.endDate != null ? DateTime.parse(e.endDate!) : null;
      _rec = e.recurrence;
      _wd = e.weekdays.toSet();
      if (_wd.isEmpty && e.recurrence == 'weekly')
        _wd = {DateTime.now().weekday};
      _pri = e.priority;
      _time = e.dueTime;
    } else {
      _start = widget.initialDate;
    }
  }

  @override
  void dispose() {
    _ti.dispose();
    _de.dispose();
    super.dispose();
  }

  Future<void> _pickS() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (p != null) setState(() => _start = p);
  }

  Future<void> _pickE() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _end ?? _start.add(const Duration(days: 90)),
      firstDate: _start,
      lastDate: DateTime(2100),
    );
    if (p != null) setState(() => _end = p);
  }

  Future<void> _pickT() async {
    final init = _time != null
        ? TimeOfDay(
            hour: int.parse(_time!.split(':')[0]),
            minute: int.parse(_time!.split(':')[1]),
          )
        : TimeOfDay.now();
    final p = await showTimePicker(context: context, initialTime: init);
    if (p != null)
      setState(
        () => _time =
            '${p.hour.toString().padLeft(2, '0')}:${p.minute.toString().padLeft(2, '0')}',
      );
  }

  Future<void> _save() async {
    final t = _ti.text.trim();
    if (t.isEmpty) return;
    if (_rec == 'weekly' && _wd.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick at least one weekday')),
      );
      return;
    }
    setState(() => _saving = true);
    final todo = Todo(
      id: widget.existing?.id,
      title: t,
      description: _de.text.trim().isEmpty ? null : _de.text.trim(),
      date: fmtDate(_start),
      endDate: _end != null ? fmtDate(_end!) : null,
      recurrence: _rec,
      weekdays: _rec == 'weekly' ? (_wd.toList()..sort()) : const [],
      priority: _pri,
      sortOrder: widget.existing?.sortOrder ?? 0,
      dueTime: _time,
    );
    if (widget.existing == null)
      await DB.insert(todo);
    else
      await DB.update(todo);
    if (mounted) Navigator.of(context).pop(true);
  }

  Color _pc(int p) => p == 1
      ? Colors.red
      : p == 2
      ? Colors.orange
      : Colors.blue;
  @override
  Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'New Task' : 'Edit Task',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ti,
              autofocus: widget.existing == null,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _de,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text('Start: ${fmtDate(_start)}')),
                TextButton.icon(
                  onPressed: _pickS,
                  icon: const Icon(Icons.event),
                  label: const Text('Pick'),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _end == null ? 'End: never' : 'End: ${fmtDate(_end!)}',
                  ),
                ),
                TextButton(onPressed: _pickE, child: const Text('Pick')),
                if (_end != null)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() => _end = null),
                  ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(_time == null ? 'Time: not set' : 'Time: $_time'),
                ),
                TextButton.icon(
                  onPressed: _pickT,
                  icon: const Icon(Icons.access_time),
                  label: const Text('Set'),
                ),
                if (_time != null)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() => _time = null),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Priority',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final p in [1, 2, 3])
                  ChoiceChip(
                    label: Text(
                      '$p ${p == 1
                          ? "High"
                          : p == 2
                          ? "Med"
                          : "Low"}',
                    ),
                    selected: _pri == p,
                    selectedColor: _pc(p).withOpacity(0.3),
                    onSelected: (_) => setState(() => _pri = p),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Repeat', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('One-time'),
                  selected: _rec == 'once',
                  onSelected: (_) => setState(() => _rec = 'once'),
                ),
                ChoiceChip(
                  label: const Text('Every day'),
                  selected: _rec == 'daily',
                  onSelected: (_) => setState(() => _rec = 'daily'),
                ),
                ChoiceChip(
                  label: const Text('Weekly'),
                  selected: _rec == 'weekly',
                  onSelected: (_) => setState(() => _rec = 'weekly'),
                ),
              ],
            ),
            if (_rec == 'weekly') ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (var d = 1; d <= 7; d++)
                    FilterChip(
                      label: Text(_dl[d]),
                      selected: _wd.contains(d),
                      onSelected: (s) => setState(() {
                        if (s)
                          _wd.add(d);
                        else
                          _wd.remove(d);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  ActionChip(
                    label: const Text('Mon–Fri'),
                    onPressed: () => setState(() => _wd = {1, 2, 3, 4, 5}),
                  ),
                  ActionChip(
                    label: const Text('Mon–Sat'),
                    onPressed: () => setState(() => _wd = {1, 2, 3, 4, 5, 6}),
                  ),
                  ActionChip(
                    label: const Text('Every day'),
                    onPressed: () =>
                        setState(() => _wd = {1, 2, 3, 4, 5, 6, 7}),
                  ),
                  ActionChip(
                    label: const Text('Weekend'),
                    onPressed: () => setState(() => _wd = {6, 7}),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.existing == null ? 'Save task' : 'Update task'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class OverrideSheet extends StatefulWidget {
  final DayTask dt;
  const OverrideSheet({super.key, required this.dt});
  @override
  State<OverrideSheet> createState() => _OverrideSheetState();
}

class _OverrideSheetState extends State<OverrideSheet> {
  final _ti = TextEditingController();
  final _de = TextEditingController();
  String? _time;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _ti.text = widget.dt.displayTitle;
    _de.text = widget.dt.displayDesc ?? '';
    _time = widget.dt.displayTime;
  }

  @override
  void dispose() {
    _ti.dispose();
    _de.dispose();
    super.dispose();
  }

  Future<void> _pickT() async {
    final init = _time != null
        ? TimeOfDay(
            hour: int.parse(_time!.split(':')[0]),
            minute: int.parse(_time!.split(':')[1]),
          )
        : TimeOfDay.now();
    final p = await showTimePicker(context: context, initialTime: init);
    if (p != null)
      setState(
        () => _time =
            '${p.hour.toString().padLeft(2, '0')}:${p.minute.toString().padLeft(2, '0')}',
      );
  }

  @override
  Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Override this day only',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Affects this date only — the rest of the series stays unchanged.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ti,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Title for this day',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _de,
              decoration: const InputDecoration(
                labelText: 'Description for this day',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(_time == null ? 'Time: not set' : 'Time: $_time'),
                ),
                TextButton.icon(
                  onPressed: _pickT,
                  icon: const Icon(Icons.access_time),
                  label: const Text('Set'),
                ),
                if (_time != null)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() => _time = null),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () {
                      if (_ti.text.trim().isEmpty) return;
                      setState(() => _saving = true);
                      Navigator.of(c).pop({
                        'title': _ti.text.trim(),
                        'description': _de.text.trim().isEmpty
                            ? null
                            : _de.text.trim(),
                        'dueTime': _time,
                      });
                    },
              child: const Text('Save override'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(c).pop({'reset': true}),
              child: const Text('Reset to series default'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
