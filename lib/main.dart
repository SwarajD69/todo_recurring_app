import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';

void main() => runApp(const TodoApp());

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recurring Todo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

// ---------------- Model ----------------
class Todo {
  final int? id;
  final String title;
  final String? description;
  final String date;         // yyyy-MM-dd (start date)
  final String recurrence;   // 'once' | 'daily' | 'weekly'
  final int? weekday;        // 1..7 for weekly

  Todo({
    this.id,
    required this.title,
    this.description,
    required this.date,
    required this.recurrence,
    this.weekday,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'title': title,
        'description': description,
        'date': date,
        'recurrence': recurrence,
        'weekday': weekday,
      };

  factory Todo.fromMap(Map<String, dynamic> m) => Todo(
        id: m['id'] as int?,
        title: m['title'] as String,
        description: m['description'] as String?,
        date: m['date'] as String,
        recurrence: m['recurrence'] as String,
        weekday: m['weekday'] as int?,
      );
}

// ---------------- Database ----------------
class DB {
  static Database? _db;
  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'todo.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE todos(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            description TEXT,
            date TEXT NOT NULL,
            recurrence TEXT NOT NULL,
            weekday INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE completions(
            todo_id INTEGER NOT NULL,
            date TEXT NOT NULL,
            PRIMARY KEY (todo_id, date)
          )
        ''');
      },
    );
    return _db!;
  }

  static Future<int> insert(Todo t) async {
    final d = await DB.db;
    return d.insert('todos', t.toMap());
  }

  static Future<void> delete(int id) async {
    final d = await DB.db;
    await d.delete('todos', where: 'id = ?', whereArgs: [id]);
    await d.delete('completions', where: 'todo_id = ?', whereArgs: [id]);
  }

  static Future<List<Todo>> forDate(DateTime day) async {
    final d = await DB.db;
    final dateStr = DateFormat('yyyy-MM-dd').format(day);
    final wd = day.weekday;
    final rows = await d.rawQuery('''
      SELECT * FROM todos
      WHERE (recurrence = 'once'  AND date = ?)
         OR (recurrence = 'daily' AND date <= ?)
         OR (recurrence = 'weekly' AND weekday = ? AND date <= ?)
      ORDER BY id DESC
    ''', [dateStr, dateStr, wd, dateStr]);
    return rows.map(Todo.fromMap).toList();
  }

  static Future<Set<int>> completedIds(DateTime day) async {
    final d = await DB.db;
    final dateStr = DateFormat('yyyy-MM-dd').format(day);
    final rows = await d.query('completions',
        columns: ['todo_id'], where: 'date = ?', whereArgs: [dateStr]);
    return rows.map((r) => r['todo_id'] as int).toSet();
  }

  static Future<void> toggleComplete(int todoId, DateTime day, bool done) async {
    final d = await DB.db;
    final dateStr = DateFormat('yyyy-MM-dd').format(day);
    if (done) {
      await d.insert('completions', {'todo_id': todoId, 'date': dateStr},
          conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await d.delete('completions',
          where: 'todo_id = ? AND date = ?', whereArgs: [todoId, dateStr]);
    }
  }
}

// ---------------- Home Page ----------------
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime _selected = DateTime.now();
  List<Todo> _todos = [];
  Set<int> _completed = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final todos = await DB.forDate(_selected);
    final done = await DB.completedIds(_selected);
    setState(() {
      _todos = todos;
      _completed = done;
      _loading = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selected = picked);
      _load();
    }
  }

  void _shiftDay(int delta) {
    setState(() => _selected = _selected.add(Duration(days: delta)));
    _load();
  }

  Future<void> _toggle(Todo t) async {
    final wasDone = _completed.contains(t.id);
    await DB.toggleComplete(t.id!, _selected, !wasDone);
    await _load();
  }

  Future<void> _delete(Todo t) async {
    await DB.delete(t.id!);
    await _load();
  }

  Future<void> _openAddSheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddTodoSheet(initialDate: _selected),
    );
    if (created == true) _load();
  }

  String _subtitle(Todo t) {
    switch (t.recurrence) {
      case 'daily':
        return 'Daily · from ${t.date}';
      case 'weekly':
        const names = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        return 'Weekly · every ${names[t.weekday ?? 0]}';
      default:
        return 'One-time · ${t.date}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('EEEE, d MMM yyyy').format(_selected);
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tasks'),
        actions: [
          IconButton(icon: const Icon(Icons.calendar_month), onPressed: _pickDate),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _shiftDay(-1)),
                Expanded(
                  child: Center(
                    child: Text(dateLabel,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _shiftDay(1)),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _todos.isEmpty
                    ? const Center(
                        child: Text('No tasks for this day.\nTap + to add one.',
                            textAlign: TextAlign.center))
                    : ListView.separated(
                        itemCount: _todos.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final t = _todos[i];
                          final done = _completed.contains(t.id);
                          return ListTile(
                            leading: Checkbox(
                              value: done,
                              onChanged: (_) => _toggle(t),
                            ),
                            title: Text(
                              t.title,
                              style: TextStyle(
                                  decoration:
                                      done ? TextDecoration.lineThrough : null),
                            ),
                            subtitle: Text(_subtitle(t)),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(t),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddSheet,
        child: const Icon(Icons.add),
      ),
    );
  }
}

// ---------------- Add Task Bottom Sheet ----------------
class AddTodoSheet extends StatefulWidget {
  final DateTime initialDate;
  const AddTodoSheet({super.key, required this.initialDate});
  @override
  State<AddTodoSheet> createState() => _AddTodoSheetState();
}

class _AddTodoSheetState extends State<AddTodoSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  late DateTime _startDate = widget.initialDate;
  String _recurrence = 'once';
  int _weekday = DateTime.now().weekday;
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    setState(() => _saving = true);
    await DB.insert(Todo(
      title: title,
      description:
          _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      date: DateFormat('yyyy-MM-dd').format(_startDate),
      recurrence: _recurrence,
      weekday: _recurrence == 'weekly' ? _weekday : null,
    ));
    if (mounted) Navigator.of(context).pop(true);
  }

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
            const Text('New Task',
                style:
                    TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                  labelText: 'Title (e.g. Math exam)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                    child: Text(
                        'Start date: ${DateFormat('yyyy-MM-dd').format(_startDate)}')),
                TextButton.icon(
                  onPressed: _pickStart,
                  icon: const Icon(Icons.event),
                  label: const Text('Pick'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Repeat'),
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
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _weekday,
                decoration: const InputDecoration(
                    labelText: 'Day of week',
                    border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Monday')),
                  DropdownMenuItem(value: 2, child: Text('Tuesday')),
                  DropdownMenuItem(value: 3, child: Text('Wednesday')),
                  DropdownMenuItem(value: 4, child: Text('Thursday')),
                  DropdownMenuItem(value: 5, child: Text('Friday')),
                  DropdownMenuItem(value: 6, child: Text('Saturday')),
                  DropdownMenuItem(value: 7, child: Text('Sunday')),
                ],
                onChanged: (v) => setState(() => _weekday = v ?? 1),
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
                  : const Text('Save task'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
