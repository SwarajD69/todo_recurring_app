import 'dart:math';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const TodoApp());
String fmtDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

// ---------- APP ----------
class TodoApp extends StatefulWidget {
  const TodoApp({super.key});
  @override State<TodoApp> createState() => _TodoAppState();
}
class _TodoAppState extends State<TodoApp> {
  ThemeMode _mode = ThemeMode.system;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final s = sp.getString('theme') ?? 'system';
    setState(() => _mode = s == 'dark' ? ThemeMode.dark : s == 'light' ? ThemeMode.light : ThemeMode.system);
  }
  Future<void> _toggle() async {
    final next = _mode == ThemeMode.dark ? ThemeMode.light : _mode == ThemeMode.light ? ThemeMode.system : ThemeMode.dark;
    setState(() => _mode = next);
    final sp = await SharedPreferences.getInstance();
    await sp.setString('theme', next == ThemeMode.dark ? 'dark' : next == ThemeMode.light ? 'light' : 'system');
  }
  @override Widget build(BuildContext c) => MaterialApp(
    title: 'Recurring Todo', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
    darkTheme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true, brightness: Brightness.dark),
    themeMode: _mode,
    home: HomePage(mode: _mode, onToggleMode: _toggle),
  );
}

// ---------- MODELS ----------
class Todo {
  final int? id; final String title; final String? description;
  final String date; final String? endDate; final String recurrence;
  final List<int> weekdays; final int priority; final int sortOrder; final String? dueTime;
  Todo({this.id, required this.title, this.description, required this.date,
    this.endDate, required this.recurrence, this.weekdays = const [],
    this.priority = 2, this.sortOrder = 0, this.dueTime});
  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id, 'title': title, 'description': description,
    'date': date, 'end_date': endDate, 'recurrence': recurrence,
    'weekdays': weekdays.isEmpty ? null : weekdays.join(','),
    'priority': priority, 'sort_order': sortOrder, 'due_time': dueTime};
  factory Todo.fromMap(Map<String, dynamic> m) {
    final wd = m['weekdays'] as String?;
    return Todo(id: m['id'] as int?, title: m['title'] as String,
      description: m['description'] as String?, date: m['date'] as String,
      endDate: m['end_date'] as String?, recurrence: m['recurrence'] as String,
      weekdays: (wd == null || wd.isEmpty) ? const [] : wd.split(',').map(int.parse).toList(),
      priority: (m['priority'] as int?) ?? 2, sortOrder: (m['sort_order'] as int?) ?? 0,
      dueTime: m['due_time'] as String?);
  }
}

class Quote {
  final int? id; final String text; final String? author;
  Quote({this.id, required this.text, this.author});
  Map<String, dynamic> toMap() => {if (id != null) 'id': id, 'text': text, 'author': author};
  factory Quote.fromMap(Map<String, dynamic> m) => Quote(id: m['id'] as int?, text: m['text'] as String, author: m['author'] as String?);
}

class DayTask {
  final Todo todo; final bool done; final bool skipped;
  final String? ovTitle; final String? ovDesc; final String? ovTime;
  DayTask(this.todo, {this.done = false, this.skipped = false, this.ovTitle, this.ovDesc, this.ovTime});
  String get displayTitle => ovTitle ?? todo.title;
  String? get displayDesc => ovDesc ?? todo.description;
  String? get displayTime => ovTime ?? todo.dueTime;
  bool get overridden => ovTitle != null || ovDesc != null || ovTime != null;
}

// ---------- DB ----------
class DB {
  static Database? _db;
  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'todo.db');
    _db = await openDatabase(path, version: 4,
      onCreate: (d, v) => _create(d),
      onUpgrade: (d, oldV, newV) async {
        if (oldV < 2) {
          await d.execute('ALTER TABLE todos ADD COLUMN end_date TEXT');
          await d.execute('ALTER TABLE todos ADD COLUMN weekdays TEXT');
          try { await d.execute("UPDATE todos SET weekdays = CAST(weekday AS TEXT) WHERE recurrence = 'weekly' AND weekday IS NOT NULL"); } catch (_) {}
          await d.execute('CREATE TABLE IF NOT EXISTS skips(todo_id INTEGER NOT NULL, date TEXT NOT NULL, PRIMARY KEY(todo_id, date))');
        }
        if (oldV < 3) {
          await d.execute('ALTER TABLE todos ADD COLUMN priority INTEGER DEFAULT 2');
          await d.execute('ALTER TABLE todos ADD COLUMN sort_order INTEGER DEFAULT 0');
          await d.execute('ALTER TABLE todos ADD COLUMN due_time TEXT');
          await d.execute('CREATE TABLE IF NOT EXISTS overrides(todo_id INTEGER NOT NULL, date TEXT NOT NULL, title TEXT NOT NULL, description TEXT, due_time TEXT, PRIMARY KEY(todo_id, date))');
        }
        if (oldV < 4) {
          await d.execute('CREATE TABLE IF NOT EXISTS quotes(id INTEGER PRIMARY KEY AUTOINCREMENT, text TEXT NOT NULL, author TEXT)');
          await d.execute('CREATE TABLE IF NOT EXISTS quote_history(quote_id INTEGER NOT NULL, shown_date TEXT NOT NULL, PRIMARY KEY(quote_id, shown_date))');
        }
      });
    return _db!;
  }
  static Future<void> _create(Database d) async {
    await d.execute('''CREATE TABLE todos(id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL, description TEXT, date TEXT NOT NULL, end_date TEXT,
      recurrence TEXT NOT NULL, weekdays TEXT, priority INTEGER DEFAULT 2,
      sort_order INTEGER DEFAULT 0, due_time TEXT)''');
    await d.execute('CREATE TABLE completions(todo_id INTEGER NOT NULL, date TEXT NOT NULL, PRIMARY KEY(todo_id, date))');
    await d.execute('CREATE TABLE skips(todo_id INTEGER NOT NULL, date TEXT NOT NULL, PRIMARY KEY(todo_id, date))');
    await d.execute('CREATE TABLE overrides(todo_id INTEGER NOT NULL, date TEXT NOT NULL, title TEXT NOT NULL, description TEXT, due_time TEXT, PRIMARY KEY(todo_id, date))');
    await d.execute('CREATE TABLE quotes(id INTEGER PRIMARY KEY AUTOINCREMENT, text TEXT NOT NULL, author TEXT)');
    await d.execute('CREATE TABLE quote_history(quote_id INTEGER NOT NULL, shown_date TEXT NOT NULL, PRIMARY KEY(quote_id, shown_date))');
  }

  // ---- Todo ops (same as v3) ----
  static Future<int> insert(Todo t) async {
    final d = await db;
    final r = await d.rawQuery('SELECT COALESCE(MAX(sort_order), 0) + 1000 AS nxt FROM todos');
    final map = t.toMap(); map['sort_order'] = r.first['nxt'];
    return d.insert('todos', map);
  }
  static Future<void> update(Todo t) async {
    final d = await db; final map = t.toMap();
    if (t.sortOrder == 0) {
      final e = await d.query('todos', columns: ['sort_order'], where: 'id = ?', whereArgs: [t.id]);
      if (e.isNotEmpty) map['sort_order'] = e.first['sort_order'];
    }
    await d.update('todos', map, where: 'id = ?', whereArgs: [t.id]);
  }
  static Future<void> updateSortOrder(int id, int o) async => (await db).update('todos', {'sort_order': o}, where: 'id = ?', whereArgs: [id]);
  static Future<void> delete(int id) async {
    final d = await db;
    for (final t in ['todos', 'completions', 'skips', 'overrides']) {
      final col = t == 'todos' ? 'id' : 'todo_id';
      await d.delete(t, where: '$col = ?', whereArgs: [id]);
    }
  }
  static Future<List<DayTask>> forDate(DateTime day) async {
    final d = await db; final ds = fmtDate(day); final wd = day.weekday;
    final rows = await d.rawQuery('''
      SELECT DISTINCT t.* FROM todos t
      WHERE (t.end_date IS NULL OR ? <= t.end_date)
        AND ((t.recurrence='once'   AND t.date = ?)
          OR (t.recurrence='daily'  AND t.date <= ?)
          OR (t.recurrence='weekly' AND t.date <= ?
              AND instr(','||COALESCE(t.weekdays,'')||',', ','||?||',') > 0))
      UNION
      SELECT t.* FROM todos t JOIN overrides o ON o.todo_id = t.id AND o.date = ?
      ORDER BY sort_order ASC, id ASC
    ''', [ds, ds, ds, ds, '$wd', ds]);
    final done = (await d.query('completions', columns: ['todo_id'], where: 'date = ?', whereArgs: [ds])).map((r) => r['todo_id'] as int).toSet();
    final skip = (await d.query('skips', columns: ['todo_id'], where: 'date = ?', whereArgs: [ds])).map((r) => r['todo_id'] as int).toSet();
    final ov = {for (var r in await d.query('overrides', where: 'date = ?', whereArgs: [ds])) r['todo_id'] as int: r};
    return rows.map((r) {
      final t = Todo.fromMap(r); final o = ov[t.id];
      return DayTask(t, done: done.contains(t.id), skipped: skip.contains(t.id),
        ovTitle: o?['title'] as String?, ovDesc: o?['description'] as String?, ovTime: o?['due_time'] as String?);
    }).toList();
  }
  static Future<void> toggleDone(int id, DateTime day, bool done) async {
    final d = await db; final ds = fmtDate(day);
    if (done) await d.insert('completions', {'todo_id': id, 'date': ds}, conflictAlgorithm: ConflictAlgorithm.replace);
    else await d.delete('completions', where: 'todo_id = ? AND date = ?', whereArgs: [id, ds]);
  }
  static Future<void> toggleSkip(int id, DateTime day, bool skip) async {
    final d = await db; final ds = fmtDate(day);
    if (skip) {
      await d.insert('skips', {'todo_id': id, 'date': ds}, conflictAlgorithm: ConflictAlgorithm.replace);
      await d.delete('completions', where: 'todo_id = ? AND date = ?', whereArgs: [id, ds]);
    } else await d.delete('skips', where: 'todo_id = ? AND date = ?', whereArgs: [id, ds]);
  }
  static Future<void> setOverride(int id, DateTime day, String t, String? desc, String? time) async =>
    (await db).insert('overrides', {'todo_id': id, 'date': fmtDate(day), 'title': t, 'description': desc, 'due_time': time}, conflictAlgorithm: ConflictAlgorithm.replace);
  static Future<void> removeOverride(int id, DateTime day) async =>
    (await db).delete('overrides', where: 'todo_id = ? AND date = ?', whereArgs: [id, fmtDate(day)]);
  static Future<Map<int, int>> streaks(DateTime today) async {
    final d = await db;
    final since = fmtDate(today.subtract(const Duration(days: 365)));
    final rows = await d.query('completions', columns: ['todo_id', 'date'], where: 'date >= ?', whereArgs: [since]);
    final byTodo = <int, Set<String>>{};
    for (var r in rows) byTodo.putIfAbsent(r['todo_id'] as int, () => {}).add(r['date'] as String);
    final out = <int, int>{};
    for (var e in byTodo.entries) {
      var c = DateTime(today.year, today.month, today.day);
      if (!e.value.contains(fmtDate(c))) c = c.subtract(const Duration(days: 1));
      int n = 0;
      while (e.value.contains(fmtDate(c))) { n++; c = c.subtract(const Duration(days: 1)); }
      if (n > 0) out[e.key] = n;
    }
    return out;
  }

  // ---- Quote ops ----
  static Future<List<Quote>> allQuotes() async =>
    (await db).query('quotes', orderBy: 'id DESC').then((r) => r.map(Quote.fromMap).toList());

  static Future<int> addQuote(Quote q) async => (await db).insert('quotes', q.toMap());

  static Future<void> deleteQuote(int id) async {
    final d = await db;
    await d.delete('quotes', where: 'id = ?', whereArgs: [id]);
    await d.delete('quote_history', where: 'quote_id = ?', whereArgs: [id]);
  }

  static Future<Quote?> todayQuote() async {
    final d = await db;
    final today = fmtDate(DateTime.now());
    // 1) Already picked for today?
    final existing = await d.rawQuery('''
      SELECT q.* FROM quotes q JOIN quote_history h ON h.quote_id = q.id
      WHERE h.shown_date = ? LIMIT 1
    ''', [today]);
    if (existing.isNotEmpty) return Quote.fromMap(existing.first);

    // 2) No quotes yet?
    final all = await d.query('quotes');
    if (all.isEmpty) return null;

    // 3) Pick one not yet shown in this cycle
    final shownRows = await d.query('quote_history', columns: ['quote_id']);
    final shownIds = shownRows.map((r) => r['quote_id'] as int).toSet();
    var pool = all.where((q) => !shownIds.contains(q['id'] as int)).toList();

    // 4) Cycle finished? reset
    if (pool.isEmpty) {
      await d.delete('quote_history');
      pool = all;
    }

    final picked = pool[Random().nextInt(pool.length)];
    await d.insert('quote_history', {'quote_id': picked['id'], 'shown_date': today});
    return Quote.fromMap(picked);
  }
}

// ---------- HOME ----------
class HomePage extends StatefulWidget {
  final ThemeMode mode; final VoidCallback onToggleMode;
  const HomePage({super.key, required this.mode, required this.onToggleMode});
  @override State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  DateTime _sel = DateTime.now();
  List<DayTask> _tasks = [];
  Map<int, int> _streaks = {};
  Quote? _quote;
  bool _loading = true; bool _showSkipped = false;
  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final l = await DB.forDate(_sel);
    final s = await DB.streaks(DateTime.now());
    final q = await DB.todayQuote();
    setState(() { _tasks = l; _streaks = s; _quote = q; _loading = false; });
  }
  void _shift(int d) { setState(() => _sel = _sel.add(Duration(days: d))); _load(); }
  Future<void> _pickDate() async {
    final p = await showDatePicker(context: context, initialDate: _sel, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (p != null) { setState(() => _sel = p); _load(); }
  }
  Future<void> _onReorder(int oldI, int newI) async {
    if (newI > oldI) newI--;
    final moved = _tasks.removeAt(oldI); _tasks.insert(newI, moved); setState(() {});
    final prev = newI > 0 ? _tasks[newI - 1].todo.sortOrder : null;
    final next = newI < _tasks.length - 1 ? _tasks[newI + 1].todo.sortOrder : null;
    int ord;
    if (prev == null && next == null) ord = 1000;
    else if (prev == null) ord = next! - 1000;
    else if (next == null) ord = prev + 1000;
    else ord = (prev + next) ~/ 2;
    await DB.updateSortOrder(moved.todo.id!, ord);
  }
  Future<void> _openSheet({Todo? existing}) async {
    final s = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      builder: (_) => AddTodoSheet(initialDate: _sel, existing: existing));
    if (s == true) _load();
  }
  Future<void> _openOverride(DayTask dt) async {
    final r = await showModalBottomSheet<Map<String, dynamic>?>(context: context, isScrollControlled: true,
      builder: (_) => OverrideSheet(dt: dt));
    if (r == null) return;
    if (r['reset'] == true) await DB.removeOverride(dt.todo.id!, _sel);
    else await DB.setOverride(dt.todo.id!, _sel, r['title'] as String, r['description'] as String?, r['dueTime'] as String?);
    _load();
  }
  Future<void> _confirmDelete(Todo t) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete this task?'),
      content: Text('This will remove "${t.title}" and all its history.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ]));
    if (ok == true) { await DB.delete(t.id!); _load(); }
  }
  Future<void> _openMenu(DayTask dt) async {
    final a = await showModalBottomSheet<String>(context: context, builder: (_) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.edit), title: const Text('Edit series'), onTap: () => Navigator.pop(context, 'edit')),
        ListTile(leading: Icon(dt.overridden ? Icons.restart_alt : Icons.tune),
          title: Text(dt.overridden ? 'Reset to series default' : 'Override this day'),
          onTap: () => Navigator.pop(context, 'override')),
        ListTile(leading: Icon(dt.skipped ? Icons.undo : Icons.event_busy_outlined),
          title: Text(dt.skipped ? 'Unskip this day' : 'Skip this day'),
          onTap: () => Navigator.pop(context, 'skip')),
        ListTile(leading: const Icon(Icons.delete_outline, color: Colors.red),
          title: const Text('Delete series', style: TextStyle(color: Colors.red)),
          onTap: () => Navigator.pop(context, 'delete')),
      ])));
    if (a == 'edit') await _openSheet(existing: dt.todo);
    if (a == 'override') await _openOverride(dt);
    if (a == 'skip') { await DB.toggleSkip(dt.todo.id!, _sel, !dt.skipped); _load(); }
    if (a == 'delete') await _confirmDelete(dt.todo);
  }
  Future<void> _openQuotes() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuotesScreen()));
    _load();
  }
  Color _pc(int p) => p == 1 ? Colors.red : p == 2 ? Colors.orange : Colors.blue;
  String _t12(String hhmm) {
    final h = int.parse(hhmm.split(':')[0]); final m = int.parse(hhmm.split(':')[1]);
    return '${h % 12 == 0 ? 12 : h % 12}:${m.toString().padLeft(2, '0')} ${h >= 12 ? "PM" : "AM"}';
  }
  String _sub(DayTask dt) {
    const n = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final t = dt.todo; final e = t.endDate != null ? ' · until ${t.endDate}' : '';
    String s;
    switch (t.recurrence) {
      case 'daily': s = 'Every day · from ${t.date}$e'; break;
      case 'weekly': s = 'Weekly: ${t.weekdays.map((d) => n[d]).join(', ')} · from ${t.date}$e'; break;
      default: s = 'One-time · ${t.date}';
    }
    if (dt.displayTime != null) s = '${_t12(dt.displayTime!)} · $s';
    if (dt.overridden) s = '✏️ Override · $s';
    return s;
  }

  @override Widget build(BuildContext ctx) {
    final label = DateFormat('EEEE, d MMM yyyy').format(_sel);
    final vis = _showSkipped ? _tasks : _tasks.where((t) => !t.skipped).toList();
    final skipped = _tasks.where((t) => t.skipped).length;
    return Scaffold(
      appBar: AppBar(title: const Text('My Tasks'), actions: [
        if (skipped > 0)
          IconButton(icon: Icon(_showSkipped ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _showSkipped = !_showSkipped)),
        IconButton(icon: Icon(widget.mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode),
          onPressed: widget.onToggleMode),
        IconButton(icon: const Icon(Icons.calendar_month), onPressed: _pickDate),
      ]),
      body: Column(children: [
        // ---------- QUOTE CARD ----------
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _openQuotes,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  Theme.of(ctx).colorScheme.primary.withOpacity(0.12),
                  Theme.of(ctx).colorScheme.secondary.withOpacity(0.08),
                ]),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(ctx).colorScheme.primary.withOpacity(0.2)),
              ),
              child: Row(children: [
                Icon(Icons.format_quote, color: Theme.of(ctx).colorScheme.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(child: _quote == null
                  ? Text('Add your first quote →', style: TextStyle(color: Theme.of(ctx).colorScheme.primary, fontStyle: FontStyle.italic))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_quote!.text, style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13, height: 1.35)),
                      if (_quote!.author != null && _quote!.author!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text('— ${_quote!.author}', style: TextStyle(fontSize: 11, color: Theme.of(ctx).colorScheme.primary)),
                      ],
                    ])),
                Icon(Icons.chevron_right, color: Theme.of(ctx).colorScheme.primary, size: 18),
              ]),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Row(children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _shift(-1)),
          Expanded(child: Center(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)))),
          IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _shift(1)),
        ])),
        const Divider(height: 1),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : vis.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(
                _tasks.isEmpty ? 'No tasks for this day.\nTap + to add one.' : 'All tasks hidden or skipped.',
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey))))
            : ReorderableListView.builder(
                buildDefaultDragHandles: false, itemCount: vis.length, onReorder: _onReorder,
                itemBuilder: (_, i) {
                  final dt = vis[i]; final t = dt.todo;
                  final strike = dt.done || dt.skipped;
                  final streak = t.recurrence == 'daily' ? (_streaks[t.id] ?? 0) : 0;
                  return Card(key: ValueKey(t.id), margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      leading: Checkbox(value: dt.done,
                        onChanged: dt.skipped ? null : (v) async { await DB.toggleDone(t.id!, _sel, v!); _load(); }),
                      title: Row(children: [
                        Container(width: 22, height: 22,
                          decoration: BoxDecoration(color: _pc(t.priority), shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Text('${t.priority}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))),
                        const SizedBox(width: 8),
                        Expanded(child: Text(dt.displayTitle, overflow: TextOverflow.ellipsis,
                          style: TextStyle(decoration: strike ? TextDecoration.lineThrough : null,
                            color: dt.skipped ? Colors.orange : (dt.done ? Colors.grey : null)))),
                        if (streak > 0) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.local_fire_department, color: Colors.orange, size: 16),
                          Text('$streak', style: const TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ]),
                      subtitle: Text(_sub(dt), style: TextStyle(fontSize: 12, color: dt.skipped ? Colors.orange : null)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                        IconButton(icon: const Icon(Icons.more_vert), onPressed: () => _openMenu(dt)),
                      ]),
                      onLongPress: () => _openMenu(dt),
                    ));
                }))
      ]),
      floatingActionButton: FloatingActionButton(onPressed: () => _openSheet(), child: const Icon(Icons.add)),
    );
  }
}

// ---------- QUOTES SCREEN ----------
class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key});
  @override State<QuotesScreen> createState() => _QuotesScreenState();
}
class _QuotesScreenState extends State<QuotesScreen> {
  List<Quote> _quotes = []; Quote? _today; bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final q = await DB.allQuotes(); final t = await DB.todayQuote();
    setState(() { _quotes = q; _today = t; _loading = false; });
  }
  Future<void> _add() async {
    final ctrl = TextEditingController(); final ac = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Add quote'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: ctrl, autofocus: true, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Quote', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: ac,
          decoration: const InputDecoration(labelText: 'Author (optional)', border: OutlineInputBorder())),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
      ]));
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await DB.addQuote(Quote(text: ctrl.text.trim(), author: ac.text.trim().isEmpty ? null : ac.text.trim()));
      _load();
    }
  }
  Future<void> _del(Quote q) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete quote?'),
      content: Text(q.text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ]));
    if (ok == true) { await DB.deleteQuote(q.id!); _load(); }
  }
  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quotes')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _quotes.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32),
              child: Text('No quotes yet.\nTap + to add your first one.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: _quotes.length,
              itemBuilder: (_, i) {
                final q = _quotes[i];
                final isToday = _today?.id == q.id;
                return Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    leading: Icon(isToday ? Icons.star : Icons.format_quote,
                      color: isToday ? Theme.of(c).colorScheme.primary : Colors.grey),
                    title: Text(q.text),
                    subtitle: Text([
                      if (q.author != null && q.author!.isNotEmpty) '— ${q.author}',
                      if (isToday) 'Today\'s quote',
                    ].join(' · '), style: TextStyle(color: isToday ? Theme.of(c).colorScheme.primary : Colors.grey)),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _del(q)),
                  ));
              }),
      floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)),
    );
  }
}

// ---------- ADD/EDIT SHEET ----------
class AddTodoSheet extends StatefulWidget {
  final DateTime initialDate; final Todo? existing;
  const AddTodoSheet({super.key, required this.initialDate, this.existing});
  @override State<AddTodoSheet> createState() => _AddTodoSheetState();
}
class _AddTodoSheetState extends State<AddTodoSheet> {
  final _ti = TextEditingController(); final _de = TextEditingController();
  late DateTime _start; DateTime? _end;
  String _rec = 'once'; Set<int> _wd = {DateTime.now().weekday};
  int _pri = 2; String? _time; bool _saving = false;
  static const _dl = ['', 'M', 'T', 'W', 'T', 'F', 'S', 'S'];
  @override void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _ti.text = e.title; _de.text = e.description ?? '';
      _start = DateTime.parse(e.date);
      _end = e.endDate != null ? DateTime.parse(e.endDate!) : null;
      _rec = e.recurrence; _wd = e.weekdays.toSet();
      if (_wd.isEmpty && e.recurrence == 'weekly') _wd = {DateTime.now().weekday};
      _pri = e.priority; _time = e.dueTime;
    } else { _start = widget.initialDate; }
  }
  @override void dispose() { _ti.dispose(); _de.dispose(); super.dispose(); }
  Future<void> _pickS() async { final p = await showDatePicker(context: context, initialDate: _start, firstDate: DateTime(2020), lastDate: DateTime(2100)); if (p != null) setState(() => _start = p); }
  Future<void> _pickE() async { final p = await showDatePicker(context: context, initialDate: _end ?? _start.add(const Duration(days: 90)), firstDate: _start, lastDate: DateTime(2100)); if (p != null) setState(() => _end = p); }
  Future<void> _pickT() async {
    final init = _time != null ? TimeOfDay(hour: int.parse(_time!.split(':')[0]), minute: int.parse(_time!.split(':')[1])) : TimeOfDay.now();
    final p = await showTimePicker(context: context, initialTime: init);
    if (p != null) setState(() => _time = '${p.hour.toString().padLeft(2, '0')}:${p.minute.toString().padLeft(2, '0')}');
  }
  Future<void> _save() async {
    final t = _ti.text.trim();
    if (t.isEmpty) return;
    if (_rec == 'weekly' && _wd.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pick at least one weekday'))); return;
    }
    setState(() => _saving = true);
    final todo = Todo(id: widget.existing?.id, title: t,
      description: _de.text.trim().isEmpty ? null : _de.text.trim(),
      date: fmtDate(_start), endDate: _end != null ? fmtDate(_end!) : null,
      recurrence: _rec, weekdays: _rec == 'weekly' ? (_wd.toList()..sort()) : const [],
      priority: _pri, sortOrder: widget.existing?.sortOrder ?? 0, dueTime: _time);
    if (widget.existing == null) await DB.insert(todo); else await DB.update(todo);
    if (mounted) Navigator.of(context).pop(true);
  }
  Color _pc(int p) => p == 1 ? Colors.red : p == 2 ? Colors.orange : Colors.blue;
  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.existing == null ? 'New Task' : 'Edit Task', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _ti, autofocus: widget.existing == null, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _de, decoration: const InputDecoration(labelText: 'Description (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: Text('Start: ${fmtDate(_start)}')), TextButton.icon(onPressed: _pickS, icon: const Icon(Icons.event), label: const Text('Pick'))]),
        Row(children: [Expanded(child: Text(_end == null ? 'End: never' : 'End: ${fmtDate(_end!)}')), TextButton(onPressed: _pickE, child: const Text('Pick')),
          if (_end != null) IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _end = null))]),
        Row(children: [Expanded(child: Text(_time == null ? 'Time: not set' : 'Time: $_time')), TextButton.icon(onPressed: _pickT, icon: const Icon(Icons.access_time), label: const Text('Set')),
          if (_time != null) IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _time = null))]),
        const SizedBox(height: 8),
        const Text('Priority', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [for (final p in [1, 2, 3])
          ChoiceChip(label: Text('$p ${p == 1 ? "High" : p == 2 ? "Med" : "Low"}'),
            selected: _pri == p, selectedColor: _pc(p).withOpacity(0.3),
            onSelected: (_) => setState(() => _pri = p))]),
        const SizedBox(height: 8),
        const Text('Repeat', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('One-time'), selected: _rec == 'once', onSelected: (_) => setState(() => _rec = 'once')),
          ChoiceChip(label: const Text('Every day'), selected: _rec == 'daily', onSelected: (_) => setState(() => _rec = 'daily')),
          ChoiceChip(label: const Text('Weekly'), selected: _rec == 'weekly', onSelected: (_) => setState(() => _rec = 'weekly'))]),
        if (_rec == 'weekly') ...[
          const SizedBox(height: 12),
          Wrap(spacing: 6, children: [for (var d = 1; d <= 7; d++)
            FilterChip(label: Text(_dl[d]), selected: _wd.contains(d),
              onSelected: (s) => setState(() { if (s) _wd.add(d); else _wd.remove(d); }))]),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            ActionChip(label: const Text('Mon–Fri'), onPressed: () => setState(() => _wd = {1, 2, 3, 4, 5})),
            ActionChip(label: const Text('Mon–Sat'), onPressed: () => setState(() => _wd = {1, 2, 3, 4, 5, 6})),
            ActionChip(label: const Text('Every day'), onPressed: () => setState(() => _wd = {1, 2, 3, 4, 5, 6, 7})),
            ActionChip(label: const Text('Weekend'), onPressed: () => setState(() => _wd = {6, 7}))]),
        ],
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : _save,
          child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(widget.existing == null ? 'Save task' : 'Update task')),
        const SizedBox(height: 8),
      ])));
  }
}

// ---------- OVERRIDE SHEET ----------
class OverrideSheet extends StatefulWidget {
  final DayTask dt; const OverrideSheet({super.key, required this.dt});
  @override State<OverrideSheet> createState() => _OverrideSheetState();
}
class _OverrideSheetState extends State<OverrideSheet> {
  final _ti = TextEditingController(); final _de = TextEditingController();
  String? _time; bool _saving = false;
  @override void initState() { super.initState(); _ti.text = widget.dt.displayTitle; _de.text = widget.dt.displayDesc ?? ''; _time = widget.dt.displayTime; }
  @override void dispose() { _ti.dispose(); _de.dispose(); super.dispose(); }
  Future<void> _pickT() async {
    final init = _time != null ? TimeOfDay(hour: int.parse(_time!.split(':')[0]), minute: int.parse(_time!.split(':')[1])) : TimeOfDay.now();
    final p = await showTimePicker(context: context, initialTime: init);
    if (p != null) setState(() => _time = '${p.hour.toString().padLeft(2, '0')}:${p.minute.toString().padLeft(2, '0')}');
  }
  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Override this day only', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Affects this date only — the rest of the series stays unchanged.', style: TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 12),
        TextField(controller: _ti, autofocus: true, decoration: const InputDecoration(labelText: 'Title for this day', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _de, decoration: const InputDecoration(labelText: 'Description for this day', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: Text(_time == null ? 'Time: not set' : 'Time: $_time')),
          TextButton.icon(onPressed: _pickT, icon: const Icon(Icons.access_time), label: const Text('Set')),
          if (_time != null) IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _time = null))]),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : () {
          if (_ti.text.trim().isEmpty) return;
          setState(() => _saving = true);
          Navigator.of(c).pop({'title': _ti.text.trim(),
            'description': _de.text.trim().isEmpty ? null : _de.text.trim(), 'dueTime': _time});
        }, child: const Text('Save override')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => Navigator.of(c).pop({'reset': true}), child: const Text('Reset to series default')),
        const SizedBox(height: 8),
      ])));
  }
}
