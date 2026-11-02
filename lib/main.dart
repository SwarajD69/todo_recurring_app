import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';

void main() => runApp(const TodoApp());

String fmtDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Recurring Todo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const HomePage(),
      );
}

// ---------------- Model ----------------
class Todo {
  final int? id;
  final String title;
  final String? description;
  final String date;        // start yyyy-MM-dd
  final String? endDate;    // optional stop
  final String recurrence;  // 'once' | 'daily' | 'weekly'
  final List<int> weekdays; // 1..7 (Mon..Sun)

  Todo({
    this.id,
    required this.title,
    this.description,
    required this.date,
    this.endDate,
    required this.recurrence,
    this.weekdays = const [],
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'description': description,
        'date': date,
        'end_date': endDate,
        'recurrence': recurrence,
        'weekdays': weekdays.isEmpty ? null : weekdays.join(','),
      };

  factory Todo.fromMap(Map<String, dynamic> m) {
    final wdStr = m['weekdays'] as String?;
    return Todo(
      id: m['id'] as int?,
      title: m['title'] as String,
      description: m['description'] as String?,
      date: m['date'] as String,
      endDate: m['end_date'] as String?,
      recurrence: m['recurrence'] as String,
      weekdays: (wdStr == null || wdStr.isEmpty)
          ? const []
          : wdStr.split(',').map(int.parse).toList(),
    );
  }
}

class DayTask {
  final Todo todo;
  final bool done;
  final bool skipped;
  DayTask(this.todo, {this.done = false, this.skipped = false});
}

// ---------------- DB ----------------
class DB {
  static Database? _db;

  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'todo.db');
    _db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, v) async => _createAll(db),
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          await db.execute('ALTER TABLE todos ADD COLUMN end_date TEXT');
          await db.execute('ALTER TABLE todos ADD COLUMN weekdays TEXT');
          try {
            await db.execute(
                "UPDATE todos SET weekdays = CAST(weekday AS TEXT) WHERE recurrence = 'weekly' AND weekday IS NOT NULL");
          } catch (_) {}
          await db.execute('''
            CREATE TABLE IF NOT EXISTS skips(
              todo_id INTEGER NOT NULL,
              date TEXT NOT NULL,
              PRIMARY KEY (todo_id, date)
            )
          ''');
        }
      },
    );
    return _db!;
  }

  static Future<void> _createAll(Database db) async {
    await db.execute('''
      CREATE TABLE todos(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        date TEXT NOT NULL,
        end_date TEXT,
        recurrence TEXT NOT NULL,
        weekdays TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE completions(
        todo_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        PRIMARY KEY (todo_id, date)
      )
    ''');
    await db.execute('''
      CREATE TABLE skips(
        todo_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        PRIMARY KEY (todo_id, date)
      )
    ''');
  }

  static Future<int> insert(Todo t) async =>
      (await db).insert('todos', t.toMap());

  static Future<void> update(Todo t) async =>
      (await db).update('todos', t.toMap(), where: 'id = ?', whereArgs: [t.id]);

  static Future<void> delete(int id) async {
    final d = await db;
    await d.delete('todos', where: 'id = ?', whereArgs: [id]);
    await d.delete('completions', where: 'todo_id = ?', whereArgs: [id]);
    await d.delete('skips', where: 'todo_id = ?', whereArgs: [id]);
  }

  static Future<List<DayTask>> forDate(DateTime day) async {
    final d = await db;
    final ds = fmtDate(day);
    final wd = day.weekday;
    final rows = await d.rawQuery('''
      SELECT t.* FROM todos t
      WHERE (t.end_date IS NULL OR ? <= t.end_date)
        AND (
          (t.recurrence = 'once'   AND t.date = ?)
          OR (t.recurrence = 'daily'  AND t.date <= ?)
          OR (t.recurrence = 'weekly' AND t.date <= ?
              AND instr(',' || COALESCE(t.weekdays,'') || ',', ',' || ? || ',') > 0)
        )
      UNION
      SELECT t.* FROM todos t
      JOIN completions c ON c.todo_id = t.id AND c.date = ?
      UNION
      SELECT t.* FROM todos t
      JOIN skips s ON s.todo_id = t.id AND s.date = ?
      ORDER BY id DESC
    ''', [ds, ds, ds, ds, '$wd', ds, ds]);

    final done = (await d.query('completions',
            columns: ['todo_id'], where: 'date = ?', whereArgs: [ds]))
        .map((r) => r['todo_id'] as int)
        .toSet();
    final skip = (await d.query('skips',
            columns: ['todo_id'], where: 'date = ?', whereArgs: [ds]))
        .map((r) => r['todo_id'] as int)
        .toSet();

    return rows
        .map((r) => Todo.fromMap(r))
        .map((t) => DayTask(t, done: done.contains(t.id), skipped: skip.contains(t.id)))
        .toList();
  }

  static Future<void> toggleDone(int id, DateTime day, bool done) async {
    final d = await db;
    final ds = fmtDate(day);
    if (done) {
      await d.insert('completions', {'todo_id': id, 'date': ds},
          conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await d.delete('completions',
          where: 'todo_id = ? AND date = ?', whereArgs: [id, ds]);
    }
  }

  static Future<void> toggleSkip(int id, DateTime day, bool skip) async {
    final d = await db;
    final ds = fmtDate(day);
    if (skip) {
      await d.insert('skips', {'todo_id': id, 'date': ds},
          conflictAlgorithm: ConflictAlgorithm.replace);
      await d.delete('completions',
          where: 'todo_id = ? AND date = ?', whereArgs: [id, ds]);
    } else {
      await d.delete('skips',
          where: 'todo_id = ? AND date = ?', whereArgs: [id, ds]);
    }
  }
}

// ---------------- Home ----------------
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime _sel = DateTime.now();
  List<DayTask> _tasks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await DB.forDate(_sel);
    setState(() {
      _tasks = list;
      _loading = false;
    });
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
        lastDate: DateTime(2100));
    if (p != null) {
      setState(() => _sel = p);
      _load();
    }
  }

  Future<void> _openSheet({Todo? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddTodoSheet(initialDate: _sel, existing: existing),
    );
    if (saved == true) _load();
  }

  Future<void> _confirmDelete(Todo t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this task?'),
        content: Text(
            'This will remove "${t.title}" and all its history permanently.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await DB.delete(t.id!);
      _load();
    }
  }

  Future<void> _openMenu(DayTask dt) async {
    final action = await showModalBottomSheet<String>(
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
            ListTile(
              leading: Icon(dt.skipped
                  ? Icons.undo
                  : Icons.event_busy_outlined),
              title: Text(dt.skipped ? 'Unskip this day' : 'Skip this day'),
              onTap: () => Navigator.pop(context, 'skip'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Delete series',
                  style: TextStyle(color: Colors.red)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'edit') await _openSheet(existing: dt.todo);
    if (action == 'skip') {
      await DB.toggleSkip(dt.todo.id!, _sel, !dt.skipped);
      _load();
    }
    if (action == 'delete') await _confirmDelete(dt.todo);
  }

  String _subtitle(Todo t) {
    const names = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final end = t.endDate != null ? ' · until ${t.endDate}' : '';
    switch (t.recurrence) {
      case 'daily':
        return 'Every day · from ${t.date}$end';
      case 'weekly':
        final days = t.weekdays.map((d) => names[d]).join(', ');
        return 'Weekly: $days · from ${t.date}$end';
      default:
        return 'One-time · ${t.date}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = DateFormat('EEEE, d MMM yyyy').format(_sel);
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tasks'),
        actions: [
          IconButton(
              icon: const Icon(Icons.calendar_month), onPressed: _pickDate)
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _shift(-1)),
                Expanded(
                    child: Center(
                        child: Text(label,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)))),
                IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _shift(1)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _tasks.isEmpty
                    ? const Center(
                        child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                                'No tasks for this day.\nTap + to add one.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey))))
                    : ListView.separated(
                        itemCount: _tasks.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final dt = _tasks[i];
                          final t = dt.todo;
                          final strike = dt.done || dt.skipped;
                          return ListTile(
                            leading: Checkbox(
                              value: dt.done,
                              onChanged: dt.skipped
                                  ? null
                                  : (v) async {
                                      await DB.toggleDone(t.id!, _sel, v!);
                                      _load();
                                    },
                            ),
                            title: Text(
                              t.title,
                              style: TextStyle(
                                decoration: strike
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: dt.skipped
                                    ? Colors.orange
                                    : (dt.done ? Colors.grey : null),
                              ),
                            ),
                            subtitle: Text(
                              dt.skipped
                                  ? 'Skipped this day · ' + _subtitle(t)
                                  : _subtitle(t),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: dt.skipped ? Colors.orange : null),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.more_vert),
                              onPressed: () => _openMenu(dt),
                            ),
                            onLongPress: () => _openMenu(dt),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton:
          FloatingActionButton(onPressed: () => _openSheet(), child: const Icon(Icons.add)),
    );
  }
}

// ---------------- Add / Edit sheet ----------------
class AddTodoSheet extends StatefulWidget {
  final DateTime initialDate;
  final Todo? existing;
  const AddTodoSheet({super.key, required this.initialDate, this.existing});
  @override
  State<AddTodoSheet> createState() => _AddTodoSheetState();
}

class _AddTodoSheetState extends State<AddTodoSheet> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  late DateTime _start;
  DateTime? _end;
  String _recurrence = 'once';
  Set<int> _weekdays = {DateTime.now().weekday};
  bool _saving = false;

  static const _dayLabels = ['', 'M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _title.text = e.title;
      _desc.text = e.description ?? '';
      _start = DateTime.parse(e.date);
      _end = e.endDate != null ? DateTime.parse(e.endDate!) : null;
      _recurrence = e.recurrence;
      _weekdays = e.weekdays.toSet();
      if (_weekdays.isEmpty && e.recurrence == 'weekly') {
        _weekdays = {DateTime.now().weekday};
      }
    } else {
      _start = widget.initialDate;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final p = await showDatePicker(
        context: context,
        initialDate: _start,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100));
    if (p != null) setState(() => _start = p);
  }

  Future<void> _pickEnd() async {
    final p = await showDatePicker(
        context: context,
        initialDate: _end ?? _start.add(const Duration(days: 90)),
        firstDate: _start,
        lastDate: DateTime(2100));
    if (p != null) setState(() => _end = p);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    if (_recurrence == 'weekly' && _weekdays.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pick at least one weekday')));
      return;
    }
    setState(() => _saving = true);
    final todo = Todo(
      id: widget.existing?.id,
      title: title,
      description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      date: fmtDate(_start),
      endDate: _end != null ? fmtDate(_end!) : null,
      recurrence: _recurrence,
      weekdays: _recurrence == 'weekly'
          ? (_weekdays.toList()..sort())
          : const [],
    );
    if (widget.existing == null) {
      await DB.insert(todo);
    } else {
      await DB.update(todo);
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  void _presetWeekdays(Set<int> days) =>
      setState(() => _weekdays = {...days});

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.existing == null ? 'New Task' : 'Edit Task',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              autofocus: widget.existing == null,
              decoration: const InputDecoration(
                  labelText: 'Title', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            _dateRow('Start date', _start, _pickStart),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                    child: Text(_end == null
                        ? 'End date: never'
                        : 'End date: ${fmtDate(_end!)}')),
                TextButton(onPressed: _pickEnd, child: const Text('Pick')),
                if (_end != null)
                  IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _end = null)),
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
                  selected: _recurrence == 'once',
                  onSelected: (_) => setState(() => _recurrence = 'once'),
                ),
                ChoiceChip(
                  label: const Text('Every day'),
                  selected: _recurrence == 'daily',
                  onSelected: (_) => setState(() => _recurrence = 'daily'),
                ),
                ChoiceChip(
                  label: const Text('Weekly'),
                  selected: _recurrence == 'weekly',
                  onSelected: (_) => setState(() => _recurrence = 'weekly'),
                ),
              ],
            ),
            if (_recurrence == 'weekly') ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (var d = 1; d <= 7; d++)
                    FilterChip(
                      label: Text(_dayLabels[d]),
                      selected: _weekdays.contains(d),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _weekdays.add(d);
                        } else {
                          _weekdays.remove(d);
                        }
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
                      onPressed: () => _presetWeekdays({1, 2, 3, 4, 5})),
                  ActionChip(
                      label: const Text('Mon–Sat'),
                      onPressed: () => _presetWeekdays({1, 2, 3, 4, 5, 6})),
                  ActionChip(
                      label: const Text('Every day'),
                      onPressed: () => _presetWeekdays({1, 2, 3, 4, 5, 6, 7})),
                  ActionChip(
                      label: const Text('Weekend'),
                      onPressed: () => _presetWeekdays({6, 7})),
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
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(widget.existing == null ? 'Save task' : 'Update task'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _dateRow(String label, DateTime value, VoidCallback onPick) => Row(
        children: [
          Expanded(child: Text('$label: ${fmtDate(value)}')),
          TextButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.event),
              label: const Text('Pick')),
        ],
      );
}
