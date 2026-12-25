import 'dart:io';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import 'models.dart';
import 'encryption_helper.dart';

class DB {
  static Database? _db;

  static Future<Database> get db async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'todo.db');
    _db = await openDatabase(
      path,
      version: 15,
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
            id INTEGER PRIMARY KEY AUTOINCREMENT, test_date TEXT NOT NULL, test_name TEXT NOT NULL, test_type TEXT NOT NULL,
            subject TEXT, topic TEXT, marks_obtained REAL NOT NULL, total_marks REAL NOT NULL,
            time_minutes INTEGER, notes TEXT, created_at TEXT NOT NULL)''');
        }
        if (oldV < 7) {
          await d.execute('CREATE TABLE IF NOT EXISTS folders(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, parent_id INTEGER, created_at TEXT NOT NULL)');
          await d.execute('CREATE TABLE IF NOT EXISTS files(id INTEGER PRIMARY KEY AUTOINCREMENT, folder_id INTEGER, file_name TEXT NOT NULL, file_path TEXT NOT NULL, created_at TEXT NOT NULL)');
        }
        if (oldV < 8) {
          await d.execute('CREATE TABLE IF NOT EXISTS exams(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, exam_date TEXT, notes TEXT, created_at TEXT NOT NULL)');
          await d.execute('CREATE TABLE IF NOT EXISTS exam_stages(id INTEGER PRIMARY KEY AUTOINCREMENT, exam_id INTEGER NOT NULL, name TEXT NOT NULL, status TEXT NOT NULL, stage_date TEXT, fee REAL, updated_at TEXT NOT NULL)');
          await d.execute('CREATE TABLE IF NOT EXISTS watch_items(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, item_type TEXT NOT NULL, status TEXT NOT NULL, current_season INTEGER DEFAULT 0, current_episode INTEGER DEFAULT 0, total_seasons INTEGER, total_episodes INTEGER, rating REAL, notes TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
          await d.execute('CREATE TABLE IF NOT EXISTS credentials(id INTEGER PRIMARY KEY AUTOINCREMENT, media TEXT NOT NULL, account_name TEXT, username TEXT, password TEXT, phone TEXT, link TEXT, notes TEXT, created_at TEXT NOT NULL)');
        }
        if (oldV < 9) {
          await d.execute('CREATE TABLE IF NOT EXISTS daily_log(date TEXT PRIMARY KEY, tasks_shown INTEGER NOT NULL, tasks_done INTEGER NOT NULL, updated_at TEXT NOT NULL)');
        }
        if (oldV < 10) {
          await d.execute('CREATE TABLE IF NOT EXISTS math_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT, topic TEXT NOT NULL, total_questions INTEGER NOT NULL, correct INTEGER NOT NULL, total_time_ms INTEGER NOT NULL, avg_time_ms INTEGER NOT NULL, session_date TEXT NOT NULL, started_at TEXT NOT NULL, finished_at TEXT NOT NULL)');
        }
        if (oldV < 11) {
          await d.execute('CREATE TABLE IF NOT EXISTS user_profile(id INTEGER PRIMARY KEY, dob TEXT, age INTEGER, gender TEXT, height REAL, weight REAL, body_fat REAL, target_body_fat REAL, goal TEXT, diet_type TEXT, days_per_week INTEGER, body_type TEXT, rank TEXT, xp INTEGER, points INTEGER)');
          await d.execute('CREATE TABLE IF NOT EXISTS water_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, amount_ml INTEGER NOT NULL)');
          await d.execute('CREATE TABLE IF NOT EXISTS workout_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, exercise TEXT NOT NULL, weight REAL DEFAULT 0, reps INTEGER DEFAULT 0, sets INTEGER DEFAULT 0, distance REAL DEFAULT 0, duration INTEGER DEFAULT 0)');
        }
        if (oldV < 12) {
          await d.execute('ALTER TABLE user_profile ADD COLUMN days_per_week INTEGER DEFAULT 3');
          await d.execute('ALTER TABLE user_profile ADD COLUMN body_type TEXT DEFAULT "Skinny"');
          await d.execute("ALTER TABLE user_profile ADD COLUMN rank TEXT DEFAULT 'E'");
          await d.execute('ALTER TABLE user_profile ADD COLUMN xp INTEGER DEFAULT 0');
          await d.execute('ALTER TABLE user_profile ADD COLUMN points INTEGER DEFAULT 0');
        }
        if (oldV < 13) {
          await d.execute('CREATE TABLE IF NOT EXISTS transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, note TEXT, date TEXT NOT NULL)');
        }
        if (oldV < 14) {
          await d.execute('CREATE TABLE IF NOT EXISTS unlocked_skills(id INTEGER PRIMARY KEY AUTOINCREMENT, skill_name TEXT NOT NULL, unlocked_at TEXT NOT NULL)');
        }
        if (oldV < 15) {
          await d.execute('CREATE TABLE IF NOT EXISTS math_session_details(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id INTEGER, question TEXT, correct_answer TEXT, user_answer TEXT, is_correct INTEGER, time_ms INTEGER)');
        }
      },
    );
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
    await d.execute('''CREATE TABLE notes(id INTEGER PRIMARY KEY AUTOINCREMENT, subject TEXT NOT NULL, topic TEXT NOT NULL, subtopic TEXT NOT NULL, file_path TEXT NOT NULL, file_name TEXT NOT NULL, created_at TEXT NOT NULL)''');
    await d.execute('''CREATE TABLE mocks(id INTEGER PRIMARY KEY AUTOINCREMENT, test_date TEXT NOT NULL, test_name TEXT NOT NULL, test_type TEXT NOT NULL, subject TEXT, topic TEXT, marks_obtained REAL NOT NULL, total_marks REAL NOT NULL, time_minutes INTEGER, notes TEXT, created_at TEXT NOT NULL)''');
    await d.execute('CREATE TABLE folders(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, parent_id INTEGER, created_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE files(id INTEGER PRIMARY KEY AUTOINCREMENT, folder_id INTEGER, file_name TEXT NOT NULL, file_path TEXT NOT NULL, created_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE exams(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, exam_date TEXT, notes TEXT, created_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE exam_stages(id INTEGER PRIMARY KEY AUTOINCREMENT, exam_id INTEGER NOT NULL, name TEXT NOT NULL, status TEXT NOT NULL, stage_date TEXT, fee REAL, updated_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE watch_items(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, item_type TEXT NOT NULL, status TEXT NOT NULL, current_season INTEGER DEFAULT 0, current_episode INTEGER DEFAULT 0, total_seasons INTEGER, total_episodes INTEGER, rating REAL, notes TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE credentials(id INTEGER PRIMARY KEY AUTOINCREMENT, media TEXT NOT NULL, account_name TEXT, username TEXT, password TEXT, phone TEXT, link TEXT, notes TEXT, created_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE daily_log(date TEXT PRIMARY KEY, tasks_shown INTEGER NOT NULL, tasks_done INTEGER NOT NULL, updated_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE math_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT, topic TEXT NOT NULL, total_questions INTEGER NOT NULL, correct INTEGER NOT NULL, total_time_ms INTEGER NOT NULL, avg_time_ms INTEGER NOT NULL, session_date TEXT NOT NULL, started_at TEXT NOT NULL, finished_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE math_session_details(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id INTEGER, question TEXT, correct_answer TEXT, user_answer TEXT, is_correct INTEGER, time_ms INTEGER)');
    await d.execute('CREATE TABLE user_profile(id INTEGER PRIMARY KEY, dob TEXT, age INTEGER, gender TEXT, height REAL, weight REAL, body_fat REAL, target_body_fat REAL, goal TEXT, diet_type TEXT, days_per_week INTEGER, body_type TEXT, rank TEXT, xp INTEGER, points INTEGER)');
    await d.execute('CREATE TABLE water_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, amount_ml INTEGER NOT NULL)');
    await d.execute('CREATE TABLE workout_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, exercise TEXT NOT NULL, weight REAL DEFAULT 0, reps INTEGER DEFAULT 0, sets INTEGER DEFAULT 0, distance REAL DEFAULT 0, duration INTEGER DEFAULT 0)');
    await d.execute('CREATE TABLE workout_plans(id INTEGER PRIMARY KEY AUTOINCREMENT, day_of_week INTEGER, exercise TEXT, type TEXT DEFAULT "weight")');
    await d.execute('CREATE TABLE weight_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, weight REAL NOT NULL)');
    await d.execute('CREATE TABLE unlocked_skills(id INTEGER PRIMARY KEY AUTOINCREMENT, skill_name TEXT NOT NULL, unlocked_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, note TEXT, date TEXT NOT NULL)');
    await d.execute('CREATE TABLE budgets(id INTEGER PRIMARY KEY AUTOINCREMENT, category TEXT, limit_amount REAL, month TEXT, UNIQUE(category, month))');
    await d.execute('CREATE TABLE habits(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT)');
    await d.execute('CREATE TABLE habit_logs(habit_id INTEGER, date TEXT, PRIMARY KEY(habit_id, date))');
    await d.execute('CREATE TABLE diary(id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT, date TEXT, mood TEXT)');
    await d.execute('CREATE TABLE skills(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, total_lessons INTEGER, completed_lessons INTEGER DEFAULT 0, created_at TEXT)');
    await d.execute('CREATE TABLE skill_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, skill_id INTEGER, note TEXT, date TEXT)');
    await d.execute('CREATE TABLE focus_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT, minutes INTEGER, task_name TEXT, date TEXT)');
    await d.execute('CREATE TABLE courses(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, status TEXT, start_date TEXT, end_date TEXT, total_lessons INTEGER, completed_lessons INTEGER, link TEXT, notes TEXT, created_at TEXT)');
  }

  // ========== TODOS ==========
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
        AND ((t.recurrence='once' AND t.date = ?)
          OR (t.recurrence='daily' AND t.date <= ?)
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
      return DayTask(t, done: done.contains(t.id), skipped: skip.contains(t.id), ovTitle: o?['title'] as String?, ovDesc: o?['description'] as String?, ovTime: o?['due_time'] as String?);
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
  static Future<List<Todo>> allTodosWithDueTime() async {
    final rows = await (await db).query('todos', where: "due_time IS NOT NULL AND due_time != ''");
    return rows.map(Todo.fromMap).toList();
  }

  // ========== QUOTES ==========
  static Future<List<Quote>> allQuotes() async =>
    (await db).query('quotes', orderBy: 'id DESC').then((r) => r.map(Quote.fromMap).toList());
  static Future<int> addQuote(Quote q) async => (await db).insert('quotes', q.toMap());
  static Future<void> updateQuote(int id, String text, String? author) async {
    try { await (await db).update('quotes', {'text': text, 'author': author}, where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }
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

  // ========== NOTES & FILES ==========
  static Future<List<Map<String, dynamic>>> folderContents(int? parentId) async {
    final d = await db;
    final folders = parentId == null ? await d.query('folders', where: 'parent_id IS NULL', orderBy: 'name') : await d.query('folders', where: 'parent_id = ?', whereArgs: [parentId], orderBy: 'name');
    final files = parentId == null ? await d.query('files', where: 'folder_id IS NULL', orderBy: 'created_at DESC') : await d.query('files', where: 'folder_id = ?', whereArgs: [parentId], orderBy: 'created_at DESC');
    return [...folders.map((f) => <String, dynamic>{'type': 'folder', ...f}), ...files.map((f) => <String, dynamic>{'type': 'file', ...f})];
  }
  static Future<int> createFolder(String name, int? parentId) async =>
    (await db).insert('folders', {'name': name, 'parent_id': parentId, 'created_at': fmtDate(DateTime.now())});
  static Future<void> renameFolder(int id, String name) async => (await db).update('folders', {'name': name}, where: 'id = ?', whereArgs: [id]);
  static Future<void> deleteFolder(int id) async {
    final d = await db;
    final ids = <int>[id]; final queue = [id];
    while (queue.isNotEmpty) {
      final pid = queue.removeAt(0);
      final kids = await d.query('folders', columns: ['id'], where: 'parent_id = ?', whereArgs: [pid]);
      for (final k in kids) { ids.add(k['id'] as int); queue.add(k['id'] as int); }
    }
    for (final fid in ids) {
      final files = await d.query('files', where: 'folder_id = ?', whereArgs: [fid]);
      for (final f in files) { try { final fp = File(f['file_path'] as String); if (await fp.exists()) await fp.delete(); } catch (_) {} }
      await d.delete('files', where: 'folder_id = ?', whereArgs: [fid]);
    }
    for (final fid in ids) await d.delete('folders', where: 'id = ?', whereArgs: [fid]);
  }
  static Future<int> addFile(int? folderId, String fileName, String filePath) async =>
    (await db).insert('files', {'folder_id': folderId, 'file_name': fileName, 'file_path': filePath, 'created_at': fmtDate(DateTime.now())});
  static Future<void> deleteFile(int id, String filePath) async {
    await (await db).delete('files', where: 'id = ?', whereArgs: [id]);
    try { final f = File(filePath); if (await f.exists()) await f.delete(); } catch (_) {}
  }
  static Future<List<Map<String, dynamic>>> folderPath(int? folderId) async {
    final d = await db; final path = <Map<String, dynamic>>[]; int? current = folderId;
    while (current != null) {
      final rows = await d.query('folders', where: 'id = ?', whereArgs: [current]);
      if (rows.isEmpty) break;
      path.insert(0, rows.first);
      current = rows.first['parent_id'] as int?;
    }
    return path;
  }

  // ========== MOCKS ==========
  static Future<int> insertMock({required String testDate, required String testName, required String testType, String? subject, String? topic, required double marksObtained, required double totalMarks, int? timeMinutes, String? notes}) async =>
    (await db).insert('mocks', {'test_date': testDate, 'test_name': testName, 'test_type': testType, 'subject': subject, 'topic': topic, 'marks_obtained': marksObtained, 'total_marks': totalMarks, 'time_minutes': timeMinutes, 'notes': notes, 'created_at': fmtDate(DateTime.now())});
  static Future<void> deleteMock(int id) async => (await db).delete('mocks', where: 'id = ?', whereArgs: [id]);
  static Future<List<MockTest>> allMocks({String? typeFilter}) async {
    final d = await db;
    final rows = typeFilter == null ? await d.query('mocks', orderBy: 'test_date DESC, id DESC') : await d.query('mocks', where: 'test_type = ?', whereArgs: [typeFilter], orderBy: 'test_date DESC, id DESC');
    return rows.map(MockTest.fromMap).toList();
  }

  // ========== EXAMS ==========
  static Future<int> insertExam(String name, String? examDate, String? notes) async {
    final d = await db;
    final id = await d.insert('exams', {'name': name, 'exam_date': examDate, 'notes': notes, 'created_at': fmtDate(DateTime.now())});
    for (final s in ['Application', 'Prelims', 'Mains', 'Interview']) {
      await d.insert('exam_stages', {'exam_id': id, 'name': s, 'status': 'not_started', 'updated_at': fmtDate(DateTime.now())});
    }
    return id;
  }
  static Future<void> updateExam(int id, String name, String? examDate, String? notes) async =>
    (await db).update('exams', {'name': name, 'exam_date': examDate, 'notes': notes}, where: 'id = ?', whereArgs: [id]);
  static Future<void> deleteExam(int id) async {
    final d = await db;
    await d.delete('exams', where: 'id = ?', whereArgs: [id]);
    await d.delete('exam_stages', where: 'exam_id = ?', whereArgs: [id]);
  }
  static Future<List<Map<String, dynamic>>> allExams() async => (await db).query('exams', orderBy: 'exam_date IS NULL, exam_date ASC, id DESC');
  static Future<List<Map<String, dynamic>>> examStages(int examId) async => (await db).query('exam_stages', where: 'exam_id = ?', whereArgs: [examId], orderBy: 'id ASC');
  static Future<void> addStage(int examId, String name) async => (await db).insert('exam_stages', {'exam_id': examId, 'name': name, 'status': 'not_started', 'updated_at': fmtDate(DateTime.now())});
  static Future<void> updateStage(int id, {String? name, String? status, String? date, double? fee}) async {
    final map = <String, dynamic>{'updated_at': fmtDate(DateTime.now())};
    if (name != null) map['name'] = name;
    if (status != null) map['status'] = status;
    if (date != null) map['stage_date'] = date;
    if (fee != null) map['fee'] = fee;
    await (await db).update('exam_stages', map, where: 'id = ?', whereArgs: [id]);
  }
  static Future<void> deleteStage(int id) async => (await db).delete('exam_stages', where: 'id = ?', whereArgs: [id]);
  static Future<List<Map<String, dynamic>>> upcomingExams(int days) async {
    final today = DateTime.now();
    final limit = fmtDate(today.add(Duration(days: days)));
    return (await db).query('exams', where: 'exam_date IS NOT NULL AND exam_date >= ? AND exam_date <= ?', whereArgs: [fmtDate(today), limit], orderBy: 'exam_date ASC');
  }

  // ========== WATCHLIST ==========
  static Future<List<Map<String, dynamic>>> allWatch() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS watch_items(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT, item_type TEXT, status TEXT, current_season INTEGER, current_episode INTEGER, total_seasons INTEGER, total_episodes INTEGER, start_date TEXT, end_date TEXT, rating REAL, notes TEXT, created_at TEXT, updated_at TEXT)');
      final info = await d.rawQuery('PRAGMA table_info(watch_items)');
      final cols = info.map((c) => c['name'] as String).toSet();
      if (!cols.contains('start_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN start_date TEXT'); } catch (_) {} }
      if (!cols.contains('end_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN end_date TEXT'); } catch (_) {} }
      return await d.query('watch_items', orderBy: 'updated_at DESC');
    } catch (e) { print('allWatch error: $e'); return []; }
  }
  static Future<int> insertWatch(Map<String, dynamic> m) async {
    try { return await (await db).insert('watch_items', m); } catch (e) { print('insertWatch: $e'); return 0; }
  }
  static Future<void> updateWatch(int id, Map<String, dynamic> m) async {
    try { await (await db).update('watch_items', m, where: 'id = ?', whereArgs: [id]); } catch (e) { print('updateWatch: $e'); }
  }
  static Future<void> deleteWatch(int id) async => (await db).delete('watch_items', where: 'id = ?', whereArgs: [id]);

  // ========== CREDENTIALS ==========
  static Future<int> insertCred(Map<String, dynamic> m) async {
    final copy = Map<String, dynamic>.from(m);
    final pw = copy['password'] as String?;
    if (pw != null && pw.isNotEmpty) copy['password'] = EncryptionHelper.encrypt(pw);
    return (await db).insert('credentials', copy);
  }
  static Future<void> updateCred(int id, Map<String, dynamic> m) async {
    final copy = Map<String, dynamic>.from(m);
    final pw = copy['password'] as String?;
    if (pw != null && pw.isNotEmpty) copy['password'] = EncryptionHelper.encrypt(pw);
    await (await db).update('credentials', copy, where: 'id = ?', whereArgs: [id]);
  }
  static Future<void> deleteCred(int id) async => (await db).delete('credentials', where: 'id = ?', whereArgs: [id]);
  static Future<List<Map<String, dynamic>>> allCreds() async {
    final rows = await (await db).query('credentials', orderBy: 'media ASC, id DESC');
    return rows.map((r) {
      final copy = Map<String, dynamic>.from(r);
      final pw = copy['password'] as String?;
      if (pw != null && pw.isNotEmpty) copy['password'] = EncryptionHelper.decrypt(pw);
      return copy;
    }).toList();
  }

  // ========== TRANSACTIONS & BUDGETS ==========
  static Future<void> addTransaction(double amount, String type, String category, String? note, String date) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, note TEXT, date TEXT NOT NULL)');
      await d.insert('transactions', {'amount': amount, 'type': type, 'category': category, 'note': note, 'date': date});
    } catch (e) {}
  }
  static Future<void> deleteTransaction(int id) async => (await db).delete('transactions', where: 'id = ?', whereArgs: [id]);
  static Future<void> updateTransaction(int id, double amount, String type, String category, String? note, String date) async =>
    (await db).update('transactions', {'amount': amount, 'type': type, 'category': category, 'note': note, 'date': date}, where: 'id = ?', whereArgs: [id]);
  static Future<List<Map<String, dynamic>>> getTransactions() async {
    try { return await (await db).query('transactions', orderBy: 'date DESC, id DESC'); } catch (e) { return []; }
  }
  static Future<void> setBudget(String category, double limit, String month) async =>
    (await db).insert('budgets', {'category': category, 'limit_amount': limit, 'month': month}, conflictAlgorithm: ConflictAlgorithm.replace);
  static Future<Map<String, double>> getBudgets(String month) async {
    final rows = await (await db).query('budgets', where: 'month = ?', whereArgs: [month]);
    return {for (var r in rows) r['category'] as String: (r['limit_amount'] as num).toDouble()};
  }

  // ========== HABITS ==========
  static Future<void> addHabit(String name) async => (await db).insert('habits', {'name': name});
  static Future<void> updateHabit(int id, String name) async => (await db).update('habits', {'name': name}, where: 'id = ?', whereArgs: [id]);
  static Future<void> deleteHabit(int id) async {
    final d = await db;
    await d.delete('habits', where: 'id = ?', whereArgs: [id]);
    await d.delete('habit_logs', where: 'habit_id = ?', whereArgs: [id]);
  }
  static Future<List<Map<String, dynamic>>> getHabits() async => (await db).query('habits');
  static Future<Set<String>> getHabitLogs(String month) async {
    final rows = await (await db).query('habit_logs', where: 'date LIKE ?', whereArgs: ['$month%']);
    return rows.map((r) => '${r['habit_id']}_${r['date']}').toSet();
  }
  static Future<void> toggleHabit(int habitId, String date) async {
    final d = await db;
    final existing = await d.query('habit_logs', where: 'habit_id = ? AND date = ?', whereArgs: [habitId, date]);
    if (existing.isEmpty) await d.insert('habit_logs', {'habit_id': habitId, 'date': date});
    else await d.delete('habit_logs', where: 'habit_id = ? AND date = ?', whereArgs: [habitId, date]);
  }
  static Future<int> getTotalHabitCheckins() async {
    final rows = await (await db).rawQuery('SELECT COUNT(*) as total FROM habit_logs');
    return (rows.first['total'] as int?) ?? 0;
  }

  // ========== DIARY ==========
  static Future<void> addDiaryEntryWithMood(String content, String mood) async =>
    (await db).insert('diary', {'content': content, 'date': DateTime.now().toIso8601String(), 'mood': mood});
  static Future<void> updateDiaryEntry(int id, String content, String mood) async =>
    (await db).update('diary', {'content': content, 'mood': mood}, where: 'id = ?', whereArgs: [id]);
  static Future<void> deleteDiaryEntry(int id) async => (await db).delete('diary', where: 'id = ?', whereArgs: [id]);
  static Future<List<Map<String, dynamic>>> getDiaryEntries() async => (await db).query('diary', orderBy: 'date DESC');

  // ========== SKILLS ==========
  static Future<void> addSkill(String name, int totalLessons) async =>
    (await db).insert('skills', {'name': name, 'total_lessons': totalLessons, 'completed_lessons': 0, 'created_at': fmtDate(DateTime.now())});
  static Future<void> updateSkill(int id, String name, int totalLessons) async =>
    (await db).update('skills', {'name': name, 'total_lessons': totalLessons}, where: 'id = ?', whereArgs: [id]);
  static Future<List<Map<String, dynamic>>> getSkills() async => (await db).query('skills', orderBy: 'id DESC');
  static Future<void> deleteSkill(int id) async {
    final d = await db;
    await d.delete('skills', where: 'id = ?', whereArgs: [id]);
    await d.delete('skill_logs', where: 'skill_id = ?', whereArgs: [id]);
  }
  static Future<void> incrementSkillProgress(int id) async {
    final d = await db;
    final rows = await d.query('skills', where: 'id = ?', whereArgs: [id]);
    if (rows.isNotEmpty) {
      int completed = (rows.first['completed_lessons'] as int) + 1;
      int total = rows.first['total_lessons'] as int;
      if (completed > total) completed = total;
      await d.update('skills', {'completed_lessons': completed}, where: 'id = ?', whereArgs: [id]);
    }
  }
  static Future<void> addSkillLog(int skillId, String note) async =>
    (await db).insert('skill_logs', {'skill_id': skillId, 'note': note, 'date': DateTime.now().toIso8601String()});
  static Future<void> updateSkillLog(int id, String note) async => (await db).update('skill_logs', {'note': note}, where: 'id = ?', whereArgs: [id]);
  static Future<void> deleteSkillLog(int id) async => (await db).delete('skill_logs', where: 'id = ?', whereArgs: [id]);
  static Future<List<Map<String, dynamic>>> getSkillLogs(int skillId) async => (await db).query('skill_logs', where: 'skill_id = ?', whereArgs: [skillId], orderBy: 'date DESC');

  // ========== FOCUS / POMODORO ==========
  static Future<void> addFocusSession(int minutes, String taskName) async =>
    (await db).insert('focus_sessions', {'minutes': minutes, 'task_name': taskName, 'date': fmtDate(DateTime.now())});
  static Future<List<Map<String, dynamic>>> getTodayFocusSessions() async =>
    (await db).query('focus_sessions', where: 'date = ?', whereArgs: [fmtDate(DateTime.now())], orderBy: 'id DESC');

  // ========== COURSES ==========
  static Future<List<Map<String, dynamic>>> allCourses() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS courses(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, status TEXT, start_date TEXT, end_date TEXT, total_lessons INTEGER, completed_lessons INTEGER, link TEXT, notes TEXT, created_at TEXT)');
      return await d.query('courses', orderBy: 'id DESC');
    } catch (e) { return []; }
  }
  static Future<int> insertCourse(Map<String, dynamic> map) async {
    try { return await (await db).insert('courses', map); } catch (e) { return 0; }
  }
  static Future<void> updateCourse(int id, Map<String, dynamic> map) async => (await db).update('courses', map, where: 'id = ?', whereArgs: [id]);
  static Future<void> deleteCourse(int id) async => (await db).delete('courses', where: 'id = ?', whereArgs: [id]);

  // ========== USER PROFILE ==========
  static Future<Map<String, dynamic>?> getProfile() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS user_profile(id INTEGER PRIMARY KEY, dob TEXT, age INTEGER, gender TEXT, height REAL, weight REAL, body_fat REAL, target_body_fat REAL, goal TEXT, diet_type TEXT, days_per_week INTEGER, body_type TEXT, rank TEXT, xp INTEGER, points INTEGER)');
      final info = await d.rawQuery('PRAGMA table_info(user_profile)');
      if (!info.any((c) => c['name'] == 'dob')) { try { await d.execute('ALTER TABLE user_profile ADD COLUMN dob TEXT'); } catch (_) {} }
      final rows = await d.query('user_profile', limit: 1);
      return rows.isEmpty ? null : rows.first;
    } catch (e) { return null; }
  }
  static Future<void> saveProfile(Map<String, dynamic> p) async {
    final d = await db;
    await d.delete('user_profile');
    await d.insert('user_profile', p);
  }
  static Future<void> updateUserProfile(Map<String, dynamic> updates) async {
    try {
      final d = await db;
      final rows = await d.query('user_profile', limit: 1);
      if (rows.isEmpty) {
        await d.insert('user_profile', {'id': 1, 'age': 26, 'gender': 'Male', 'height': 165.0, 'weight': 68.0, 'body_fat': 25.0, 'target_body_fat': 15.0, 'goal': 'Fat Loss', 'diet_type': 'Natural', 'days_per_week': 3, 'body_type': 'Skinny', 'rank': 'E', 'xp': 0, 'points': 0, ...updates});
      } else {
        await d.update('user_profile', updates, where: 'id = ?', whereArgs: [rows.first['id']]);
      }
    } catch (e) { print('updateUserProfile error: $e'); }
  }
  static Future<void> addXpAndPoints(int xp, int pts) async {
    try {
      final profile = await getProfile();
      if (profile == null) return;
      int newXp = (profile['xp'] as int? ?? 0) + xp;
      int newPts = (profile['points'] as int? ?? 0) + pts;
      String rank = profile['rank'] as String? ?? 'E';
      if (newXp >= 10000000000000) rank = 'S';
      else if (newXp >= 100000000000) rank = 'A';
      else if (newXp >= 1000000000) rank = 'B';
      else if (newXp >= 10000000) rank = 'C';
      else if (newXp >= 100000) rank = 'D';
      await (await db).update('user_profile', {'xp': newXp, 'points': newPts, 'rank': rank}, where: 'id = ?', whereArgs: [profile['id']]);
    } catch (e) {}
  }

  // ========== WATER ==========
  static Future<int> getTodayWater() async {
    final rows = await (await db).rawQuery("SELECT SUM(amount_ml) as total FROM water_logs WHERE date = ?", [fmtDate(DateTime.now())]);
    return (rows.first['total'] as int?) ?? 0;
  }
  static Future<void> addWater(int amt) async => (await db).insert('water_logs', {'date': fmtDate(DateTime.now()), 'amount_ml': amt});

  // ========== WORKOUT ==========
  static Future<void> addExerciseToPlan(int dayOfWeek, String exercise, String type) async {
    await (await db).execute('CREATE TABLE IF NOT EXISTS workout_plans(id INTEGER PRIMARY KEY AUTOINCREMENT, day_of_week INTEGER, exercise TEXT, type TEXT)');
    await (await db).insert('workout_plans', {'day_of_week': dayOfWeek, 'exercise': exercise, 'type': type});
  }
  static Future<void> removeExerciseFromPlan(int id) async => (await db).delete('workout_plans', where: 'id = ?', whereArgs: [id]);
  static Future<List<Map<String, dynamic>>> getPlanForDay(int dayOfWeek) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS workout_plans(id INTEGER PRIMARY KEY AUTOINCREMENT, day_of_week INTEGER, exercise TEXT, type TEXT DEFAULT "weight")');
      return await d.query('workout_plans', where: 'day_of_week = ?', whereArgs: [dayOfWeek], orderBy: 'id ASC');
    } catch (e) { return []; }
  }
  static Future<List<Map<String, dynamic>>> getAllPlans() async {
    try { return await (await db).query('workout_plans', orderBy: 'day_of_week ASC, id ASC'); } catch (e) { return []; }
  }
  static Future<void> insertWorkoutLog(String exercise, double? weight, int? reps, int? sets, {double? distance, int? duration}) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS workout_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT, exercise TEXT, weight REAL, reps INTEGER, sets INTEGER, distance REAL, duration INTEGER)');
      final info = await d.rawQuery('PRAGMA table_info(workout_logs)');
      final cols = info.map((c) => c['name'] as String).toSet();
      if (!cols.contains('distance')) await d.execute('ALTER TABLE workout_logs ADD COLUMN distance REAL DEFAULT 0');
      if (!cols.contains('duration')) await d.execute('ALTER TABLE workout_logs ADD COLUMN duration INTEGER DEFAULT 0');
      await d.insert('workout_logs', {'date': fmtDate(DateTime.now()) + ' ' + DateTime.now().toIso8601String().substring(11, 16), 'exercise': exercise, 'weight': weight ?? 0, 'reps': reps ?? 0, 'sets': sets ?? 0, 'distance': distance ?? 0, 'duration': duration ?? 0});
    } catch (e) { print('insertWorkoutLog error: $e'); }
  }
  static Future<List<Map<String, dynamic>>> getWorkoutLogs() async {
    try { return await (await db).query('workout_logs', orderBy: 'date DESC, id DESC'); } catch (e) { return []; }
  }
  static Future<Map<String, dynamic>?> getLastLogForExercise(String ex) async {
    final rows = await (await db).query('workout_logs', where: 'exercise = ?', whereArgs: [ex], orderBy: 'id DESC', limit: 1);
    return rows.isEmpty ? null : rows.first;
  }
  static Future<void> deleteWorkoutLog(int id) async => (await db).delete('workout_logs', where: 'id = ?', whereArgs: [id]);
  static Future<void> updateWorkoutLog(int id, double? weight, int? reps, int? sets, {double? distance, int? duration}) async {
    await (await db).update('workout_logs', {'weight': weight ?? 0, 'reps': reps ?? 0, 'sets': sets ?? 0, 'distance': distance ?? 0, 'duration': duration ?? 0}, where: 'id = ?', whereArgs: [id]);
  }
  static Future<Map<String, dynamic>> getWorkoutStats() async {
    try {
      final d = await db;
      final thisMonth = DateFormat('yyyy-MM').format(DateTime.now());
      final allTime = await d.rawQuery('SELECT COUNT(*) as sessions, COALESCE(SUM(weight * reps * sets), 0) as volume FROM workout_logs');
      final monthRes = await d.rawQuery("SELECT COUNT(*) as sessions FROM workout_logs WHERE date LIKE ?", [thisMonth + '%']);
      return {'totalSessions': (allTime.first['sessions'] as int?) ?? 0, 'totalVolume': ((allTime.first['volume'] as num?) ?? 0).toDouble(), 'monthSessions': (monthRes.first['sessions'] as int?) ?? 0};
    } catch (e) { return {'totalSessions': 0, 'totalVolume': 0.0, 'monthSessions': 0}; }
  }
  
  static Future<Map<String, dynamic>> getStreakInfo() async {
    try {
      final logs = await getWorkoutLogs();
      final plans = await getAllPlans();

      // Get scheduled workout weekdays.
      final plannedDays = <int>{};

      for (final plan in plans) {
        plannedDays.add(plan['day_of_week'] as int);
      }

      // Get unique workout dates.
      final workoutDates = logs
          .map((l) => (l['date'] as String).substring(0, 10))
          .toSet();

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      if (workoutDates.isEmpty) {
        return {
          'streak': 0,
          'gapDays': -1,
          'lastDate': null,
        };
      }

      // Find the latest workout date.
      final sortedDates = workoutDates.toList()..sort();
      final lastDateStr = sortedDates.last;
      final lastDate = DateTime.parse(lastDateStr);

      int streak = 0;

      // Determine where streak calculation starts.
      DateTime checkDay = today;

      if (!workoutDates.contains(fmtDate(today))) {
        if (plannedDays.contains(today.weekday)) {
          // Today's planned workout is not completed yet.
          checkDay = today.subtract(const Duration(days: 1));
        }
      }

      // Count workouts while skipping scheduled rest days.
      for (int i = 0; i < 365; i++) {
        if (checkDay.isBefore(lastDate)) break;

        final dateStr = fmtDate(checkDay);

        if (workoutDates.contains(dateStr)) {
          streak++;
        } else if (plannedDays.contains(checkDay.weekday)) {
          // Missed scheduled workout day.
          break;
        }

        checkDay = checkDay.subtract(const Duration(days: 1));
      }

      final gapDays = today.difference(lastDate).inDays;

      return {
        'streak': streak,
        'gapDays': gapDays,
        'lastDate': lastDateStr,
      };
    } catch (e) {
      print('getStreakInfo error: $e');

      return {
        'streak': 0,
        'gapDays': -1,
        'lastDate': null,
      };
    }
  }

  static Future<int> getRestDays() async {
    try {
      final logs = await getWorkoutLogs();
      if (logs.isEmpty) return 0;
      Set<String> dates = logs.map((l) => (l['date'] as String).substring(0, 10)).toSet();
      String firstDateStr = dates.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
      DateTime firstDate = DateTime.parse(firstDateStr);
      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);
      int totalDays = today.difference(firstDate).inDays + 1;
      return max(0, totalDays - dates.length);
    } catch (e) { return 0; }
  }
  static Future<List<Map<String, dynamic>>> getXpJourney() async {
    try {
      final d = await db;
      final allLogs = await d.query('workout_logs', orderBy: 'date ASC');
      if (allLogs.isEmpty) return [];
      final Map<String, int> dailyXp = {};
      for (var l in allLogs) {
        final ds = (l['date'] as String).substring(0, 10);
        final type = l['exercise'].toString().toLowerCase();
        int xp = 0;
        if (type.contains('run') || type.contains('cycle') || type.contains('jump') || type.contains('swim')) {
          xp = (((l['distance'] as num? ?? 0) * 5) + ((l['duration'] as num? ?? 0) / 2)).toInt();
        } else if (type.contains('push') || type.contains('pull') || type.contains('dip') || type.contains('chin')) {
          xp = (((l['reps'] as num? ?? 0) * (l['sets'] as num? ?? 0)) / 10).toInt();
        } else {
          xp = (((l['weight'] as num? ?? 0) * (l['reps'] as num? ?? 0) * (l['sets'] as num? ?? 0)) / 100).toInt();
        }
        dailyXp[ds] = (dailyXp[ds] ?? 0) + xp;
      }
      final sorted = dailyXp.keys.toList()..sort();
      DateTime current = DateTime.parse(sorted.first);
      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);
      List<Map<String, dynamic>> journey = [];
      int cumulativeXp = 0; int dayCounter = 1;
      while (!current.isAfter(today)) {
        final ds = fmtDate(current);
        final xpToday = dailyXp[ds] ?? 0;
        cumulativeXp += xpToday;
        journey.add({'day': dayCounter, 'xp': cumulativeXp, 'earned': xpToday, 'date': ds});
        current = current.add(const Duration(days: 1));
        dayCounter++;
      }
      return journey;
    } catch (e) { return []; }
  }
  static Future<double> getPersonalRecord(String exercise, String type) async {
    final d = await db;
    if (type == 'weight') {
      final rows = await d.rawQuery('SELECT MAX(weight) as pr FROM workout_logs WHERE exercise = ?', [exercise]);
      return (rows.first['pr'] as num?)?.toDouble() ?? 0;
    } else if (type == 'bodyweight') {
      final rows = await d.rawQuery('SELECT MAX(reps) as pr FROM workout_logs WHERE exercise = ?', [exercise]);
      return (rows.first['pr'] as num?)?.toDouble() ?? 0;
    } else if (type == 'cardio') {
      final rows = await d.rawQuery('SELECT MAX(distance) as pr FROM workout_logs WHERE exercise = ?', [exercise]);
      return (rows.first['pr'] as num?)?.toDouble() ?? 0;
    }
    return 0;
  }
  static Future<List<Map<String, dynamic>>> getExerciseHistory(String exercise) async =>
    (await db).query('workout_logs', where: 'exercise = ?', whereArgs: [exercise], orderBy: 'date ASC');
  static Future<double> getTotalVolumeForExercise(String exercise) async {
    final rows = await (await db).rawQuery('SELECT SUM(reps * sets) as total FROM workout_logs WHERE exercise = ?', [exercise]);
    return (rows.first['total'] as num?)?.toDouble() ?? 0;
  }
  static Future<void> unlockSkill(String name) async => (await db).insert('unlocked_skills', {'skill_name': name, 'unlocked_at': fmtDate(DateTime.now())});
  static Future<List<String>> getUnlockedSkills() async {
    final rows = await (await db).query('unlocked_skills');
    return rows.map((r) => r['skill_name'] as String).toList();
  }

  // ========== MATH ==========
  static Future<int> insertMathSession({required String topic, required int totalQuestions, required int correct, required int totalTimeMs, required int avgTimeMs, required DateTime startedAt, required List<Map<String, dynamic>> questionLogs}) async {
    final d = await db;
    try { await d.execute('CREATE TABLE IF NOT EXISTS math_session_details(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id INTEGER, question TEXT, correct_answer TEXT, user_answer TEXT, is_correct INTEGER, time_ms INTEGER)'); } catch (_) {}
    final sessionId = await d.insert('math_sessions', {'topic': topic, 'total_questions': totalQuestions, 'correct': correct, 'total_time_ms': totalTimeMs, 'avg_time_ms': avgTimeMs, 'session_date': fmtDate(DateTime.now()), 'started_at': startedAt.toIso8601String(), 'finished_at': DateTime.now().toIso8601String()});
    for (var log in questionLogs) {
      try { await d.insert('math_session_details', {'session_id': sessionId, 'question': log['question'], 'correct_answer': log['correct'], 'user_answer': log['user'], 'is_correct': log['isCorrect'] ? 1 : 0, 'time_ms': log['timeMs']}); } catch (_) {}
    }
    return sessionId;
  }
  static Future<List<Map<String, dynamic>>> getMathSessionDetails(int sessionId) async =>
    (await db).query('math_session_details', where: 'session_id = ?', whereArgs: [sessionId], orderBy: 'id ASC');
  static Future<Map<String, dynamic>> mathSummary() async {
    final rows = await (await db).rawQuery('SELECT topic, COUNT(*) as sessions, SUM(correct) as total_correct, SUM(total_questions) as total_q, MIN(avg_time_ms) as best_avg_ms FROM math_sessions GROUP BY topic');
    return {for (var r in rows) r['topic'] as String: r};
  }
  static Future<Set<String>> todayCompletedTopics() async {
    final today = fmtDate(DateTime.now());
    final rows = await (await db).query('math_sessions', columns: ['topic'], where: 'session_date = ?', whereArgs: [today]);
    return rows.map((r) => r['topic'] as String).toSet();
  }
  static Future<int> todayQuestionCount() async {
    final today = fmtDate(DateTime.now());
    final rows = await (await db).rawQuery('SELECT COALESCE(SUM(total_questions), 0) as c FROM math_sessions WHERE session_date = ?', [today]);
    return (rows.first['c'] as int?) ?? 0;
  }
  static Future<Map<String, dynamic>> mathAggregateRange(DateTime from, DateTime to) async {
    final rows = await (await db).rawQuery('SELECT COALESCE(SUM(total_questions), 0) as q, COALESCE(SUM(correct), 0) as c, COALESCE(SUM(total_time_ms), 0) as t, COUNT(*) as s FROM math_sessions WHERE session_date >= ? AND session_date <= ?', [fmtDate(from), fmtDate(to)]);
    final r = rows.first;
    final q = (r['q'] as int?) ?? 0; final c = (r['c'] as int?) ?? 0; final t = (r['t'] as int?) ?? 0; final s = (r['s'] as int?) ?? 0;
    return {'questions': q, 'correct': c, 'time_ms': t, 'sessions': s, 'accuracy': q == 0 ? 0.0 : c * 100.0 / q, 'avg_time_ms': q == 0 ? 0 : t ~/ q};
  }
  static Future<List<Map<String, dynamic>>> mathDailyStats(int days) async {
    final since = fmtDate(DateTime.now().subtract(Duration(days: days - 1)));
    return (await db).rawQuery('SELECT session_date, SUM(total_questions) as q, SUM(correct) as c FROM math_sessions WHERE session_date >= ? GROUP BY session_date ORDER BY session_date ASC', [since]);
  }
  static Future<List<Map<String, dynamic>>> allMathSessions() async =>
    (await db).query('math_sessions', orderBy: 'started_at DESC');
  static Future<Map<String, dynamic>> getMathAllTimeStats() async {
    final rows = await (await db).rawQuery('SELECT COALESCE(SUM(total_questions), 0) as q, COALESCE(SUM(correct), 0) as c, COUNT(*) as sessions FROM math_sessions');
    final r = rows.first; final q = (r['q'] as int?) ?? 0; final c = (r['c'] as int?) ?? 0;
    return {'questions': q, 'correct': c, 'sessions': (r['sessions'] as int?) ?? 0, 'accuracy': q == 0 ? 0.0 : c * 100.0 / q};
  }
  static Future<List<Map<String, dynamic>>> getMathTopicBreakdown() async =>
    (await db).rawQuery('SELECT topic, SUM(total_questions) as q, SUM(correct) as c FROM math_sessions GROUP BY topic ORDER BY q DESC');
  static Future<void> pruneOldMathData() async {
    try {
      final d = await db;
      final cutoff = fmtDate(DateTime.now().subtract(const Duration(days: 7)));
      await d.delete('math_sessions', where: 'session_date < ?', whereArgs: [cutoff]);
      await d.execute('DELETE FROM math_session_details WHERE session_id NOT IN (SELECT id FROM math_sessions)');
    } catch (_) {}
  }

  // ========== DAILY LOG ==========
  static Future<void> logDaily(DateTime day, int shown, int done) async {
    await (await db).insert('daily_log', {'date': fmtDate(day), 'tasks_shown': shown, 'tasks_done': done, 'updated_at': DateTime.now().toIso8601String()}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
