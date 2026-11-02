import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';

void main() => runApp(const TodoApp());
String fmtDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

// ============================================================
// APP + THEME + BOTTOM NAV SHELL
// ============================================================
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
    title: 'Study Buddy',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
    darkTheme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true, brightness: Brightness.dark),
    themeMode: _mode,
    home: MainShell(mode: _mode, onToggleMode: _toggle),
  );
}

class MainShell extends StatefulWidget {
  final ThemeMode mode; final VoidCallback onToggleMode;
  const MainShell({super.key, required this.mode, required this.onToggleMode});
  @override State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  @override Widget build(BuildContext c) {
    final pages = [
      TasksPage(mode: widget.mode, onToggleMode: widget.onToggleMode),
      const NotesPage(),
      const MocksPage(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
          NavigationDestination(icon: Icon(Icons.folder_outlined), label: 'Notes'),
          NavigationDestination(icon: Icon(Icons.quiz_outlined), label: 'Mocks'),
        ],
      ),
    );
  }
}

// ============================================================
// MODELS
// ============================================================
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

class NoteEntry {
  final int id; final String subject; final String topic; final String subtopic;
  final String filePath; final String fileName; final String createdAt;
  NoteEntry({required this.id, required this.subject, required this.topic,
    required this.subtopic, required this.filePath, required this.fileName, required this.createdAt});
  factory NoteEntry.fromMap(Map<String, dynamic> m) => NoteEntry(
    id: m['id'] as int, subject: m['subject'] as String, topic: m['topic'] as String,
    subtopic: m['subtopic'] as String, filePath: m['file_path'] as String,
    fileName: m['file_name'] as String, createdAt: m['created_at'] as String);
}

class MockTest {
  final int id; final String testDate; final String testName;
  final String testType; // 'full' | 'subject' | 'topic'
  final String? subject; final String? topic;
  final double marksObtained; final double totalMarks;
  final int? timeMinutes; final String? notes;
  MockTest({required this.id, required this.testDate, required this.testName,
    required this.testType, this.subject, this.topic,
    required this.marksObtained, required this.totalMarks,
    this.timeMinutes, this.notes});
  double get percentage => totalMarks == 0 ? 0 : marksObtained / totalMarks;
  factory MockTest.fromMap(Map<String, dynamic> m) => MockTest(
    id: m['id'] as int, testDate: m['test_date'] as String, testName: m['test_name'] as String,
    testType: m['test_type'] as String, subject: m['subject'] as String?,
    topic: m['topic'] as String?, marksObtained: (m['marks_obtained'] as num).toDouble(),
    totalMarks: (m['total_marks'] as num).toDouble(),
    timeMinutes: m['time_minutes'] as int?, notes: m['notes'] as String?);
  String get typeLabel => testType == 'full' ? 'Full Mock' : testType == 'subject' ? 'Subject Test' : 'Topic Test';
  String get scopeLabel {
    if (testType == 'topic') return '$subject › $topic';
    if (testType == 'subject') return subject ?? '';
    return 'Whole syllabus';
  }
}

// ============================================================
// DATABASE
// ============================================================
class DB {
  static Database? _db;
  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'todo.db');
    _db = await openDatabase(path, version: 7,
      onCreate: (d, v) => _createAll(d),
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
        if (oldV < 5) {
          await d.execute('''CREATE TABLE IF NOT EXISTS notes(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            subject TEXT NOT NULL, topic TEXT NOT NULL, subtopic TEXT NOT NULL,
            file_path TEXT NOT NULL, file_name TEXT NOT NULL, created_at TEXT NOT NULL)''');
        }
        if (oldV < 6) {
          await d.execute('''CREATE TABLE IF NOT EXISTS mocks(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            test_date TEXT NOT NULL, test_name TEXT NOT NULL, test_type TEXT NOT NULL,
            subject TEXT, topic TEXT,
            marks_obtained REAL NOT NULL, total_marks REAL NOT NULL,
            time_minutes INTEGER, notes TEXT, created_at TEXT NOT NULL)''');
        }
        if (oldV < 7) {
          await d.execute('CREATE TABLE IF NOT EXISTS folders(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, parent_id INTEGER, created_at TEXT NOT NULL)');
          await d.execute('CREATE TABLE IF NOT EXISTS files(id INTEGER PRIMARY KEY AUTOINCREMENT, folder_id INTEGER, file_name TEXT NOT NULL, file_path TEXT NOT NULL, created_at TEXT NOT NULL)');
          try {
            final oldNotes = await d.query('notes');
            final cache = <String, int>{};
            for (final n in oldNotes) {
              Future<int> getOrMake(String name, int? parentId) async {
                final key = '${parentId ?? 0}::$name';
                if (cache.containsKey(key)) return cache[key]!;
                final rows = await d.query('folders',
                  where: parentId == null ? 'name = ? AND parent_id IS NULL' : 'name = ? AND parent_id = ?',
                  whereArgs: parentId == null ? [name] : [name, parentId]);
                int id;
                if (rows.isNotEmpty) { id = rows.first['id'] as int; }
                else { id = await d.insert('folders', {'name': name, 'parent_id': parentId, 'created_at': fmtDate(DateTime.now())}); }
                cache[key] = id;
                return id;
              }
              final sId = await getOrMake(n['subject'] as String, null);
              final tId = await getOrMake(n['topic'] as String, sId);
              final stId = await getOrMake(n['subtopic'] as String, tId);
              await d.insert('files', {'folder_id': stId, 'file_name': n['file_name'], 'file_path': n['file_path'], 'created_at': n['created_at']});
            }
          } catch (_) {}
        }
      });
    return _db!;
  }

  static Future<void> _createAll(Database d) async {
    await d.execute('''CREATE TABLE todos(id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL, description TEXT, date TEXT NOT NULL, end_date TEXT,
      recurrence TEXT NOT NULL, weekdays TEXT, priority INTEGER DEFAULT 2,
      sort_order INTEGER DEFAULT 0, due_time TEXT)''');
    await d.execute('CREATE TABLE completions(todo_id INTEGER NOT NULL, date TEXT NOT NULL, PRIMARY KEY(todo_id, date))');
    await d.execute('CREATE TABLE skips(todo_id INTEGER NOT NULL, date TEXT NOT NULL, PRIMARY KEY(todo_id, date))');
    await d.execute('CREATE TABLE overrides(todo_id INTEGER NOT NULL, date TEXT NOT NULL, title TEXT NOT NULL, description TEXT, due_time TEXT, PRIMARY KEY(todo_id, date))');
    await d.execute('CREATE TABLE quotes(id INTEGER PRIMARY KEY AUTOINCREMENT, text TEXT NOT NULL, author TEXT)');
    await d.execute('CREATE TABLE quote_history(quote_id INTEGER NOT NULL, shown_date TEXT NOT NULL, PRIMARY KEY(quote_id, shown_date))');
    await d.execute('''CREATE TABLE notes(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      subject TEXT NOT NULL, topic TEXT NOT NULL, subtopic TEXT NOT NULL,
      file_path TEXT NOT NULL, file_name TEXT NOT NULL, created_at TEXT NOT NULL)''');
    await d.execute('''CREATE TABLE mocks(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      test_date TEXT NOT NULL, test_name TEXT NOT NULL, test_type TEXT NOT NULL,
      subject TEXT, topic TEXT,
      marks_obtained REAL NOT NULL, total_marks REAL NOT NULL,
      time_minutes INTEGER, notes TEXT, created_at TEXT NOT NULL)''');
    await d.execute('CREATE TABLE folders(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, parent_id INTEGER, created_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE files(id INTEGER PRIMARY KEY AUTOINCREMENT, folder_id INTEGER, file_name TEXT NOT NULL, file_path TEXT NOT NULL, created_at TEXT NOT NULL)');
  }

  // ---------- TODOS ----------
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
  static Future<void> updateSortOrder(int id, int o) async =>
    (await db).update('todos', {'sort_order': o}, where: 'id = ?', whereArgs: [id]);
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

  // ---------- QUOTES ----------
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
    final existing = await d.rawQuery('SELECT q.* FROM quotes q JOIN quote_history h ON h.quote_id = q.id WHERE h.shown_date = ? LIMIT 1', [today]);
    if (existing.isNotEmpty) return Quote.fromMap(existing.first);
    final all = await d.query('quotes');
    if (all.isEmpty) return null;
    final shownRows = await d.query('quote_history', columns: ['quote_id']);
    final shownIds = shownRows.map((r) => r['quote_id'] as int).toSet();
    var pool = all.where((q) => !shownIds.contains(q['id'] as int)).toList();
    if (pool.isEmpty) { await d.delete('quote_history'); pool = all; }
    final picked = pool[Random().nextInt(pool.length)];
    await d.insert('quote_history', {'quote_id': picked['id'], 'shown_date': today});
    return Quote.fromMap(picked);
  }

  // ---------- NOTES ----------
  static Future<int> insertNote({required String subject, required String topic,
    required String subtopic, required String filePath, required String fileName}) async =>
    (await db).insert('notes', {
      'subject': subject, 'topic': topic, 'subtopic': subtopic,
      'file_path': filePath, 'file_name': fileName,
      'created_at': fmtDate(DateTime.now()),
    });

  static Future<List<NoteEntry>> allNotes() async =>
    (await db).query('notes', orderBy: 'subject, topic, subtopic').then((r) => r.map(NoteEntry.fromMap).toList());

  static Future<void> deleteNote(int id, String filePath) async {
    await (await db).delete('notes', where: 'id = ?', whereArgs: [id]);
    try { final f = File(filePath); if (await f.exists()) await f.delete(); } catch (_) {}
  }

  // ---------- FOLDERS & FILES ----------
  static Future<List<Map<String, dynamic>>> folderContents(int? parentId) async {
    final d = await db;
    final folders = parentId == null
      ? await d.query('folders', where: 'parent_id IS NULL', orderBy: 'name')
      : await d.query('folders', where: 'parent_id = ?', whereArgs: [parentId], orderBy: 'name');
    final files = parentId == null
      ? await d.query('files', where: 'folder_id IS NULL', orderBy: 'created_at DESC')
      : await d.query('files', where: 'folder_id = ?', whereArgs: [parentId], orderBy: 'created_at DESC');
    return [
      ...folders.map((f) => <String, dynamic>{'type': 'folder', ...f}),
      ...files.map((f) => <String, dynamic>{'type': 'file', ...f}),
    ];
  }

  static Future<int> createFolder(String name, int? parentId) async =>
    (await db).insert('folders', {'name': name, 'parent_id': parentId, 'created_at': fmtDate(DateTime.now())});

  static Future<void> renameFolder(int id, String name) async =>
    (await db).update('folders', {'name': name}, where: 'id = ?', whereArgs: [id]);

  static Future<void> deleteFolder(int id) async {
    final d = await db;
    final ids = <int>[id];
    final queue = [id];
    while (queue.isNotEmpty) {
      final pid = queue.removeAt(0);
      final kids = await d.query('folders', columns: ['id'], where: 'parent_id = ?', whereArgs: [pid]);
      for (final k in kids) { ids.add(k['id'] as int); queue.add(k['id'] as int); }
    }
    for (final fid in ids) {
      final files = await d.query('files', where: 'folder_id = ?', whereArgs: [fid]);
      for (final f in files) {
        try { final fp = File(f['file_path'] as String); if (await fp.exists()) await fp.delete(); } catch (_) {}
      }
      await d.delete('files', where: 'folder_id = ?', whereArgs: [fid]);
    }
    for (final fid in ids) {
      await d.delete('folders', where: 'id = ?', whereArgs: [fid]);
    }
  }

  static Future<int> addFile(int? folderId, String fileName, String filePath) async =>
    (await db).insert('files', {'folder_id': folderId, 'file_name': fileName, 'file_path': filePath, 'created_at': fmtDate(DateTime.now())});

  static Future<void> deleteFile(int id, String filePath) async {
    await (await db).delete('files', where: 'id = ?', whereArgs: [id]);
    try { final f = File(filePath); if (await f.exists()) await f.delete(); } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> folderPath(int? folderId) async {
    final d = await db;
    final path = <Map<String, dynamic>>[];
    int? current = folderId;
    while (current != null) {
      final rows = await d.query('folders', where: 'id = ?', whereArgs: [current]);
      if (rows.isEmpty) break;
      path.insert(0, rows.first);
      current = rows.first['parent_id'] as int?;
    }
    return path;
  }

  // ---------- MOCKS ----------
  static Future<int> insertMock({
    required String testDate, required String testName, required String testType,
    String? subject, String? topic, required double marksObtained,
    required double totalMarks, int? timeMinutes, String? notes}) async =>
    (await db).insert('mocks', {
      'test_date': testDate, 'test_name': testName, 'test_type': testType,
      'subject': subject, 'topic': topic,
      'marks_obtained': marksObtained, 'total_marks': totalMarks,
      'time_minutes': timeMinutes, 'notes': notes,
      'created_at': fmtDate(DateTime.now()),
    });

  static Future<void> deleteMock(int id) async =>
    (await db).delete('mocks', where: 'id = ?', whereArgs: [id]);

  static Future<List<MockTest>> allMocks({String? typeFilter}) async {
    final d = await db;
    final rows = typeFilter == null
      ? await d.query('mocks', orderBy: 'test_date DESC, id DESC')
      : await d.query('mocks', where: 'test_type = ?', whereArgs: [typeFilter], orderBy: 'test_date DESC, id DESC');
    return rows.map(MockTest.fromMap).toList();
  }

  static Future<List<String>> allSubjects() async {
    final d = await db;
    final rows = await d.rawQuery('''
      SELECT DISTINCT subject FROM mocks WHERE subject IS NOT NULL AND subject != ''
      UNION SELECT DISTINCT subject FROM notes WHERE subject != ''
    ''');
    return rows.map((r) => r['subject'] as String).toList()..sort();
  }

  static Future<List<String>> topicsOfSubject(String subject) async {
    final d = await db;
    final rows = await d.rawQuery('''
      SELECT DISTINCT topic FROM mocks WHERE subject = ? AND topic IS NOT NULL AND topic != ''
      UNION SELECT DISTINCT topic FROM notes WHERE subject = ?
    ''', [subject, subject]);
    return rows.map((r) => r['topic'] as String).toList()..sort();
  }
}

// ============================================================
// TASKS PAGE (was HomePage)
// ============================================================
class TasksPage extends StatefulWidget {
  final ThemeMode mode; final VoidCallback onToggleMode;
  const TasksPage({super.key, required this.mode, required this.onToggleMode});
  @override State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  DateTime _sel = DateTime.now();
  List<DayTask> _tasks = []; Map<int, int> _streaks = {};
  Quote? _quote;
  bool _loading = true; bool _showSkipped = false;
  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final l = await DB.forDate(_sel); final s = await DB.streaks(DateTime.now());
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
        Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: InkWell(
          borderRadius: BorderRadius.circular(12), onTap: _openQuotes,
          child: Container(width: double.infinity, padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                Theme.of(ctx).colorScheme.primary.withOpacity(0.12),
                Theme.of(ctx).colorScheme.secondary.withOpacity(0.08)]),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(ctx).colorScheme.primary.withOpacity(0.2))),
            child: Row(children: [
              Icon(Icons.format_quote, color: Theme.of(ctx).colorScheme.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(child: _quote == null
                ? Text('Add your first quote →', style: TextStyle(color: Theme.of(ctx).colorScheme.primary, fontStyle: FontStyle.italic))
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_quote!.text, style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13, height: 1.35)),
                    if (_quote!.author != null && _quote!.author!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text('— ${_quote!.author}', style: TextStyle(fontSize: 11, color: Theme.of(ctx).colorScheme.primary))],
                  ])),
              Icon(Icons.chevron_right, color: Theme.of(ctx).colorScheme.primary, size: 18),
            ]))),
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
                          Text('$streak', style: const TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold))],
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

// ============================================================
// QUOTES SCREEN
// ============================================================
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
          : ListView.builder(padding: const EdgeInsets.only(bottom: 80), itemCount: _quotes.length,
              itemBuilder: (_, i) {
                final q = _quotes[i]; final isToday = _today?.id == q.id;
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

// ============================================================
// NOTES PAGE — Subject > Topic > Subtopic with file upload
// ============================================================
class NotesPage extends StatefulWidget {
  const NotesPage({super.key});
  @override State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  int? _currentFolderId;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _breadcrumb = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items = await DB.folderContents(_currentFolderId);
    final crumbs = await DB.folderPath(_currentFolderId);
    setState(() { _items = items; _breadcrumb = crumbs; _loading = false; });
  }

  void _enterFolder(int id) { setState(() => _currentFolderId = id); _load(); }
  void _goUp() {
    if (_breadcrumb.isEmpty) return;
    final parent = _breadcrumb.length > 1 ? _breadcrumb[_breadcrumb.length - 2]['id'] as int : null;
    setState(() => _currentFolderId = parent);
    _load();
  }
  void _jumpTo(int? id) { setState(() => _currentFolderId = id); _load(); }

  Future<void> _openFile(String path) async {
    try { await OpenFile.open(path); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cannot open: $e'))); }
  }

  Future<void> _newFolder() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('New Folder'),
      content: TextField(controller: ctrl, autofocus: true,
        decoration: const InputDecoration(labelText: 'Folder name', border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
      ]));
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await DB.createFolder(ctrl.text.trim(), _currentFolderId);
      _load();
    }
  }

  Future<void> _uploadFile() async {
    final res = await FilePicker.pickFile();
    if (res == null || res.path == null) return;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final notesDir = Directory(p.join(appDir.path, 'notes'));
      if (!await notesDir.exists()) await notesDir.create(recursive: true);
      final uniqueName = '${DateTime.now().millisecondsSinceEpoch}_${res.name}';
      final localPath = p.join(notesDir.path, uniqueName);
      await File(res.path!).copy(localPath);
      await DB.addFile(_currentFolderId, res.name, localPath);
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  Future<void> _showAddMenu() async {
    final a = await showModalBottomSheet<String>(context: context, builder: (_) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.create_new_folder_outlined),
          title: const Text('New Folder'), onTap: () => Navigator.pop(context, 'folder')),
        ListTile(leading: const Icon(Icons.upload_file_outlined),
          title: const Text('Upload File'), onTap: () => Navigator.pop(context, 'file')),
      ])));
    if (a == 'folder') await _newFolder();
    if (a == 'file') await _uploadFile();
  }

  Future<void> _itemMenu(Map<String, dynamic> item) async {
    final isFolder = item['type'] == 'folder';
    final a = await showModalBottomSheet<String>(context: context, builder: (_) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        if (isFolder) ListTile(leading: const Icon(Icons.drive_file_rename_outline),
          title: const Text('Rename folder'), onTap: () => Navigator.pop(context, 'rename')),
        ListTile(leading: const Icon(Icons.delete_outline, color: Colors.red),
          title: Text(isFolder ? 'Delete folder + contents' : 'Delete file', style: const TextStyle(color: Colors.red)),
          onTap: () => Navigator.pop(context, 'delete')),
      ])));
    if (a == 'rename') {
      final ctrl = TextEditingController(text: item['name'] as String);
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        title: const Text('Rename folder'),
        content: TextField(controller: ctrl, autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Rename')),
        ]));
      if (ok == true && ctrl.text.trim().isNotEmpty) {
        await DB.renameFolder(item['id'] as int, ctrl.text.trim());
        _load();
      }
    }
    if (a == 'delete') {
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        title: Text(isFolder ? 'Delete this folder and everything inside?' : 'Delete this file?'),
        content: Text((item['name'] ?? item['file_name'] ?? '').toString()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ]));
      if (ok == true) {
        if (isFolder) await DB.deleteFolder(item['id'] as int);
        else await DB.deleteFile(item['id'] as int, item['file_path'] as String);
        _load();
      }
    }
  }

  IconData _iconFor(String name) {
    final l = name.toLowerCase();
    if (l.endsWith('.pdf')) return Icons.picture_as_pdf;
    if (l.endsWith('.png') || l.endsWith('.jpg') || l.endsWith('.jpeg')) return Icons.image;
    if (l.endsWith('.mp4') || l.endsWith('.mov')) return Icons.video_file;
    if (l.endsWith('.doc') || l.endsWith('.docx')) return Icons.description;
    return Icons.insert_drive_file;
  }

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(
        leading: _currentFolderId != null
          ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _goUp)
          : null,
        title: const Text('Class Notes'),
        actions: [
          if (_items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Delete all in this folder',
              onPressed: () async {
                final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
                  title: const Text('Delete all contents?'),
                  content: const Text('This removes every folder and file shown here.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete all')),
                  ]));
                if (ok == true) {
                  for (final it in _items) {
                    if (it['type'] == 'folder') await DB.deleteFolder(it['id'] as int);
                    else await DB.deleteFile(it['id'] as int, it['file_path'] as String);
                  }
                  _load();
                }
              }),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 44,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              InkWell(
                onTap: () => _jumpTo(null),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Row(children: const [
                    Icon(Icons.home_outlined, size: 16),
                    SizedBox(width: 4),
                    Text('Root', style: TextStyle(fontSize: 13)),
                  ])),
              ),
              for (int i = 0; i < _breadcrumb.length; i++) ...[
                const Icon(Icons.chevron_right, size: 14),
                InkWell(
                  onTap: () => _jumpTo(_breadcrumb[i]['id'] as int),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                    child: Text(_breadcrumb[i]['name'] as String,
                      style: TextStyle(fontSize: 13,
                        fontWeight: i == _breadcrumb.length - 1 ? FontWeight.bold : FontWeight.normal))),
                ),
              ],
            ]),
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(32),
                child: Text(_currentFolderId == null
                    ? 'No notes yet.\nTap + to create a folder or upload a file.'
                    : 'This folder is empty.\nTap + to add a folder or file.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey))))
            : ListView.separated(
                itemCount: _items.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 56),
                itemBuilder: (_, i) {
                  final it = _items[i];
                  final isFolder = it['type'] == 'folder';
                  final name = isFolder ? it['name'] as String : it['file_name'] as String;
                  return ListTile(
                    leading: isFolder
                      ? const Icon(Icons.folder, color: Colors.amber, size: 32)
                      : Icon(_iconFor(name), color: Theme.of(c).colorScheme.primary, size: 28),
                    title: Text(name),
                    subtitle: isFolder
                      ? const Text('Folder', style: TextStyle(fontSize: 11, color: Colors.grey))
                      : Text('Added ${it['created_at']}', style: const TextStyle(fontSize: 11)),
                    trailing: IconButton(icon: const Icon(Icons.more_vert),
                      onPressed: () => _itemMenu(it)),
                    onTap: isFolder
                      ? () => _enterFolder(it['id'] as int)
                      : () => _openFile(it['file_path'] as String),
                  );
                })),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: _showAddMenu, child: const Icon(Icons.add)),
    );
  }
}

// ============================================================
// MOCKS PAGE — add & view mock test scores
// ============================================================
class MocksPage extends StatefulWidget {
  const MocksPage({super.key});
  @override State<MocksPage> createState() => _MocksPageState();
}

class _MocksPageState extends State<MocksPage> {
  List<MockTest> _mocks = []; bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final m = await DB.allMocks();
    setState(() { _mocks = m; _loading = false; });
  }
  Future<void> _add() async {
    final created = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      builder: (_) => const AddMockSheet());
    if (created == true) _load();
  }
  Future<void> _delete(MockTest m) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete this mock result?'),
      content: Text('${m.testName} (${m.testDate})'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ]));
    if (ok == true) { await DB.deleteMock(m.id); _load(); }
  }
  Color _color(double pct) => pct >= 0.75 ? Colors.green : pct >= 0.5 ? Colors.orange : Colors.red;

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mock Tests'), actions: [
        IconButton(icon: const Icon(Icons.analytics_outlined), tooltip: 'Analysis',
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MockAnalysisScreen()));
            _load();
          }),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _mocks.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32),
              child: Text('No mocks yet.\nTap + to log your first mock test.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
          : ListView.builder(padding: const EdgeInsets.only(bottom: 100), itemCount: _mocks.length,
              itemBuilder: (_, i) {
                final m = _mocks[i];
                final pct = (m.percentage * 100).toStringAsFixed(1);
                return Card(margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _color(m.percentage).withOpacity(0.2),
                      child: Text('$pct%', style: TextStyle(color: _color(m.percentage), fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    title: Text(m.testName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m.typeLabel} · ${m.scopeLabel}', style: const TextStyle(fontSize: 12)),
                      Text('${m.testDate} · ${m.marksObtained.toStringAsFixed(m.marksObtained % 1 == 0 ? 0 : 1)} / ${m.totalMarks.toStringAsFixed(m.totalMarks % 1 == 0 ? 0 : 1)}'
                        '${m.timeMinutes != null ? " · ${m.timeMinutes} min" : ""}',
                        style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ]),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => _delete(m)),
                  ));
              }),
      floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)),
    );
  }
}

class AddMockSheet extends StatefulWidget {
  const AddMockSheet({super.key});
  @override State<AddMockSheet> createState() => _AddMockSheetState();
}
class _AddMockSheetState extends State<AddMockSheet> {
  DateTime _date = DateTime.now();
  final _name = TextEditingController();
  String _type = 'full';
  final _subject = TextEditingController();
  final _topic = TextEditingController();
  final _got = TextEditingController();
  final _total = TextEditingController();
  final _time = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override void dispose() {
    _name.dispose(); _subject.dispose(); _topic.dispose();
    _got.dispose(); _total.dispose(); _time.dispose(); _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final p = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (p != null) setState(() => _date = p);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final got = double.tryParse(_got.text.trim());
    final total = double.tryParse(_total.text.trim());
    if (name.isEmpty || got == null || total == null || total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill name, marks obtained and total marks')));
      return;
    }
    if (_type != 'full' && _subject.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Subject required')));
      return;
    }
    if (_type == 'topic' && _topic.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Topic required')));
      return;
    }
    setState(() => _saving = true);
    await DB.insertMock(
      testDate: fmtDate(_date), testName: name, testType: _type,
      subject: _type == 'full' ? null : _subject.text.trim(),
      topic: _type == 'topic' ? _topic.text.trim() : null,
      marksObtained: got, totalMarks: total,
      timeMinutes: int.tryParse(_time.text.trim()),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Log Mock Test', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text('Date: ${fmtDate(_date)}')),
          TextButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: const Text('Pick')),
        ]),
        const SizedBox(height: 8),
        TextField(controller: _name,
          decoration: const InputDecoration(labelText: 'Test name (e.g. Mock 1)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        const Text('Type', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('Full Mock'), selected: _type == 'full', onSelected: (_) => setState(() => _type = 'full')),
          ChoiceChip(label: const Text('Per Subject'), selected: _type == 'subject', onSelected: (_) => setState(() => _type = 'subject')),
          ChoiceChip(label: const Text('Per Topic'), selected: _type == 'topic', onSelected: (_) => setState(() => _type = 'topic')),
        ]),
        if (_type != 'full') ...[
          const SizedBox(height: 12),
          TextField(controller: _subject,
            decoration: const InputDecoration(labelText: 'Subject (e.g. Computer)', border: OutlineInputBorder())),
        ],
        if (_type == 'topic') ...[
          const SizedBox(height: 12),
          TextField(controller: _topic,
            decoration: const InputDecoration(labelText: 'Topic (e.g. Python)', border: OutlineInputBorder())),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _got, keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Marks got', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _total, keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Total marks', border: OutlineInputBorder()))),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _time, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Time taken (minutes, optional)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _notes, maxLines: 2,
          decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : _save,
          child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('Save result')),
        const SizedBox(height: 8),
      ])));
  }
}

// ============================================================
// MOCK ANALYSIS SCREEN — progression
// ============================================================
class MockAnalysisScreen extends StatefulWidget {
  const MockAnalysisScreen({super.key});
  @override State<MockAnalysisScreen> createState() => _MockAnalysisScreenState();
}
class _MockAnalysisScreenState extends State<MockAnalysisScreen> {
  List<MockTest> _all = []; bool _loading = true;
  String _filter = 'all'; // all | full | subject | topic

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final m = await DB.allMocks();
    setState(() { _all = m; _loading = false; });
  }
  Color _color(double pct) => pct >= 0.75 ? Colors.green : pct >= 0.5 ? Colors.orange : Colors.red;

  List<MockTest> get _filtered => _filter == 'all' ? _all : _all.where((m) => m.testType == _filter).toList();

  @override Widget build(BuildContext c) {
    final mocks = _filtered;
    final total = mocks.length;
    final avg = total == 0 ? 0.0 : mocks.map((m) => m.percentage).reduce((a, b) => a + b) / total;
    final best = total == 0 ? 0.0 : mocks.map((m) => m.percentage).reduce((a, b) => a > b ? a : b);

    // chronological order for the chart
    final chart = [...mocks]..sort((a, b) => a.testDate.compareTo(b.testDate));
    final chartWindow = chart.length > 12 ? chart.sublist(chart.length - 12) : chart;

    // group by subject
    final bySubject = <String, List<MockTest>>{};
    for (final m in mocks.where((m) => m.subject != null && m.subject!.isNotEmpty)) {
      bySubject.putIfAbsent(m.subject!, () => []).add(m);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Mock Analysis')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _all.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32),
              child: Text('Log a few mocks first.\nAnalysis will appear here.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
          : ListView(padding: const EdgeInsets.all(12), children: [
              // Summary cards
              Row(children: [
                Expanded(child: _statCard('Total', '$total', Icons.event_note, Colors.blue)),
                const SizedBox(width: 8),
                Expanded(child: _statCard('Average', '${(avg * 100).toStringAsFixed(1)}%', Icons.trending_up, _color(avg))),
                const SizedBox(width: 8),
                Expanded(child: _statCard('Best', '${(best * 100).toStringAsFixed(1)}%', Icons.emoji_events, Colors.amber)),
              ]),
              const SizedBox(height: 16),

              // Filter chips
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('All'), selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
                ChoiceChip(label: const Text('Full'), selected: _filter == 'full', onSelected: (_) => setState(() => _filter = 'full')),
                ChoiceChip(label: const Text('Subject'), selected: _filter == 'subject', onSelected: (_) => setState(() => _filter = 'subject')),
                ChoiceChip(label: const Text('Topic'), selected: _filter == 'topic', onSelected: (_) => setState(() => _filter = 'topic')),
              ]),
              const SizedBox(height: 20),

              // Progression chart
              if (chartWindow.isNotEmpty) ...[
                const Text('Progression (recent)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                Card(child: Padding(padding: const EdgeInsets.all(12), child: SizedBox(
                  height: 160,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final m in chartWindow) Expanded(child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text('${(m.percentage * 100).round()}',
                          style: TextStyle(fontSize: 10, color: _color(m.percentage), fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Container(height: (m.percentage * 120).clamp(4.0, 120.0),
                          decoration: BoxDecoration(color: _color(m.percentage), borderRadius: BorderRadius.circular(4))),
                        const SizedBox(height: 4),
                        Text(m.testDate.substring(5), style: const TextStyle(fontSize: 8, color: Colors.grey), overflow: TextOverflow.clip),
                      ]),
                    )),
                  ]),
                ))),
                const SizedBox(height: 20),
              ],

              // Breakdown by subject
              if (bySubject.isNotEmpty) ...[
                const Text('By Subject', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                ...bySubject.entries.map((e) {
                  final sAvg = e.value.map((m) => m.percentage).reduce((a, b) => a + b) / e.value.length;
                  return Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                        Text('${(sAvg * 100).toStringAsFixed(1)}% · ${e.value.length} mocks',
                          style: TextStyle(fontSize: 12, color: _color(sAvg), fontWeight: FontWeight.bold)),
                      ]),
                      const SizedBox(height: 8),
                      ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(
                        value: sAvg, minHeight: 8,
                        backgroundColor: _color(sAvg).withOpacity(0.15),
                        valueColor: AlwaysStoppedAnimation(_color(sAvg)),
                      )),
                    ]),
                  ));
                }),
                const SizedBox(height: 20),
              ],

              // All mocks list
              const Text('All results', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 8),
              ...mocks.map((m) => Card(margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(radius: 18,
                    backgroundColor: _color(m.percentage).withOpacity(0.2),
                    child: Text('${(m.percentage * 100).round()}%',
                      style: TextStyle(fontSize: 11, color: _color(m.percentage), fontWeight: FontWeight.bold))),
                  title: Text(m.testName, style: const TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('${m.testDate} · ${m.scopeLabel}',
                    style: const TextStyle(fontSize: 11)),
                ))),
              const SizedBox(height: 20),
            ]),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) => Card(
    child: Padding(padding: const EdgeInsets.all(12), child: Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ])));
}

// ============================================================
// ADD / EDIT TODO SHEET
// ============================================================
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

// ============================================================
// OVERRIDE SHEET
// ============================================================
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
