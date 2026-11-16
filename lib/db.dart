import 'dart:math';
import 'dart:io';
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
    _db = await openDatabase(path, version: 12,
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
    await d.execute('CREATE TABLE IF NOT EXISTS math_session_details(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id INTEGER, question TEXT, correct_answer TEXT, user_answer TEXT, is_correct INTEGER, time_ms INTEGER)');
        }
        if (oldV < 11) {
          await d.execute('CREATE TABLE IF NOT EXISTS user_profile(id INTEGER PRIMARY KEY, age INTEGER, gender TEXT, height REAL, weight REAL, body_fat REAL, target_body_fat REAL, goal TEXT, diet_type TEXT)');
        }
        if (oldV < 12) {
          await d.execute('ALTER TABLE user_profile ADD COLUMN days_per_week INTEGER DEFAULT 3');
          await d.execute('ALTER TABLE user_profile ADD COLUMN body_type TEXT DEFAULT "Skinny"');
          await d.execute("ALTER TABLE user_profile ADD COLUMN rank TEXT DEFAULT 'E'");
          await d.execute('ALTER TABLE user_profile ADD COLUMN xp INTEGER DEFAULT 0');
          await d.execute('ALTER TABLE user_profile ADD COLUMN points INTEGER DEFAULT 0');
          await d.execute('CREATE TABLE IF NOT EXISTS water_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, amount_ml INTEGER NOT NULL)');
          await d.execute('CREATE TABLE IF NOT EXISTS workout_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, exercise TEXT NOT NULL, weight REAL NOT NULL, reps INTEGER NOT NULL, sets INTEGER NOT NULL)');
          try {
            final creds = await d.query('credentials');
            for (final cr in creds) {
              final pw = cr['password'] as String?;
              if (pw != null && pw.isNotEmpty && !pw.contains(':')) {
                await d.update('credentials', {'password': EncryptionHelper.encrypt(pw)},
                  where: 'id = ?', whereArgs: [cr['id']]);
              }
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
    await d.execute('CREATE TABLE exams(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, exam_date TEXT, notes TEXT, created_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE exam_stages(id INTEGER PRIMARY KEY AUTOINCREMENT, exam_id INTEGER NOT NULL, name TEXT NOT NULL, status TEXT NOT NULL, stage_date TEXT, fee REAL, updated_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE watch_items(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, item_type TEXT NOT NULL, status TEXT NOT NULL, current_season INTEGER DEFAULT 0, current_episode INTEGER DEFAULT 0, total_seasons INTEGER, total_episodes INTEGER, rating REAL, notes TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE credentials(id INTEGER PRIMARY KEY AUTOINCREMENT, media TEXT NOT NULL, account_name TEXT, username TEXT, password TEXT, phone TEXT, link TEXT, notes TEXT, created_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE daily_log(date TEXT PRIMARY KEY, tasks_shown INTEGER NOT NULL, tasks_done INTEGER NOT NULL, updated_at TEXT NOT NULL)');
    await d.execute('CREATE TABLE user_profile(id INTEGER PRIMARY KEY, dob TEXT, age INTEGER, gender TEXT, height REAL, weight REAL, body_fat REAL, target_body_fat REAL, goal TEXT, diet_type TEXT, days_per_week INTEGER, body_type TEXT, rank TEXT, xp INTEGER, points INTEGER)');
    await d.execute('CREATE TABLE math_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT, topic TEXT NOT NULL, total_questions INTEGER NOT NULL, correct INTEGER NOT NULL, total_time_ms INTEGER NOT NULL, avg_time_ms INTEGER NOT NULL, session_date TEXT NOT NULL, started_at TEXT NOT NULL, finished_at TEXT NOT NULL)');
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
    final normal = rows.map((r) {
      final t = Todo.fromMap(r); final o = ov[t.id];
      return DayTask(t, done: done.contains(t.id), skipped: skip.contains(t.id),
        ovTitle: o?['title'] as String?, ovDesc: o?['description'] as String?, ovTime: o?['due_time'] as String?);
    }).toList();
    final now = DateTime.now();
    final todayOnly = DateTime(now.year, now.month, now.day);
    final dayOnly = DateTime(day.year, day.month, day.day);
    final carryovers = <DayTask>[];
    if (!dayOnly.isAfter(todayOnly)) {
      carryovers.addAll(await _carryOvers(day));
    }
    return [...carryovers, ...normal];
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

  static DateTime? _latestMissedDate(Todo task, DateTime day) {
    final dayOnly = DateTime(day.year, day.month, day.day);
    if (task.recurrence == 'once') {
      final d = DateTime.parse(task.date);
      return d.isBefore(dayOnly) ? d : null;
    }
    if (task.recurrence == 'daily') {
      var candidate = dayOnly.subtract(const Duration(days: 1));
      final start = DateTime.parse(task.date);
      if (task.endDate != null) {
        final end = DateTime.parse(task.endDate!);
        if (candidate.isAfter(end)) candidate = end;
      }
      if (candidate.isBefore(start)) return null;
      return candidate;
    }
    if (task.recurrence == 'weekly') {
      var candidate = dayOnly.subtract(const Duration(days: 1));
      final start = DateTime.parse(task.date);
      final end = task.endDate != null ? DateTime.parse(task.endDate!) : null;
      for (var i = 0; i < 14; i++) {
        if (task.weekdays.contains(candidate.weekday)) {
          if (candidate.isBefore(start)) return null;
          if (end != null && candidate.isAfter(end)) {
            candidate = candidate.subtract(const Duration(days: 1));
            continue;
          }
          return candidate;
        }
        candidate = candidate.subtract(const Duration(days: 1));
      }
    }
    return null;
  }

  static Future<List<DayTask>> _carryOvers(DateTime day) async {
    final d = await db;
    final all = await d.query('todos');
    if (all.isEmpty) return [];
    final since = fmtDate(DateTime(day.year, day.month, day.day).subtract(const Duration(days: 60)));
    final compRows = await d.query('completions', where: 'date >= ?', whereArgs: [since]);
    final skipRows = await d.query('skips', where: 'date >= ?', whereArgs: [since]);
    final compSet = <String>{};
    for (final r in compRows) compSet.add("${r['todo_id']}:${r['date']}");
    final skipSet = <String>{};
    for (final r in skipRows) skipSet.add("${r['todo_id']}:${r['date']}");
    final now = DateTime.now();
    final todayOnly = DateTime(now.year, now.month, now.day);
    final result = <DayTask>[];
    for (final row in all) {
      final t = Todo.fromMap(row);
      final missed = _latestMissedDate(t, day);
      if (missed == null) continue;
      if (todayOnly.difference(missed).inDays > 30) continue;
      final key = "${t.id}:${fmtDate(missed)}";
      if (compSet.contains(key) || skipSet.contains(key)) continue;
      result.add(DayTask(t, carriedOverFrom: missed));
    }
    return result;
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

  static Future<List<Todo>> allTodosWithDueTime() async {
    final rows = await (await db).query('todos',
      where: "due_time IS NOT NULL AND due_time != ''");
    return rows.map(Todo.fromMap).toList();
  }

  static Future<List<Map<String, dynamic>>> upcomingExams(int days) async {
    final today = DateTime.now();
    final limit = fmtDate(today.add(Duration(days: days)));
    return (await db).query('exams',
      where: 'exam_date IS NOT NULL AND exam_date >= ? AND exam_date <= ?',
      whereArgs: [fmtDate(today), limit],
      orderBy: 'exam_date ASC');
  }

  // ---------- EXAMS ----------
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
  static Future<List<Map<String, dynamic>>> allExams() async =>
    (await db).query('exams', orderBy: 'exam_date IS NULL, exam_date ASC, id DESC');
  static Future<List<Map<String, dynamic>>> examStages(int examId) async =>
    (await db).query('exam_stages', where: 'exam_id = ?', whereArgs: [examId], orderBy: 'id ASC');
  static Future<void> addStage(int examId, String name) async =>
    (await db).insert('exam_stages', {'exam_id': examId, 'name': name, 'status': 'not_started', 'updated_at': fmtDate(DateTime.now())});
  static Future<void> updateStage(int id, {String? name, String? status, String? date, double? fee}) async {
    final map = <String, dynamic>{'updated_at': fmtDate(DateTime.now())};
    if (name != null) map['name'] = name;
    if (status != null) map['status'] = status;
    if (date != null) map['stage_date'] = date;
    if (fee != null) map['fee'] = fee;
    await (await db).update('exam_stages', map, where: 'id = ?', whereArgs: [id]);
  }
  static Future<void> deleteStage(int id) async =>
    (await db).delete('exam_stages', where: 'id = ?', whereArgs: [id]);

  // ---------- WATCHLIST ----------

  // ---------- QUOTES BULK IMPORT ----------
  static Future<int> importQuotes(List<Quote> quotes) async {
    final d = await db;
    final batch = d.batch();
    for (final q in quotes) { batch.insert('quotes', q.toMap()); }
    await batch.commit(noResult: true);
    return quotes.length;
  }

  static Future<void> logDaily(DateTime day, int shown, int done) async {
    await (await db).insert('daily_log',
      {'date': fmtDate(day), 'tasks_shown': shown, 'tasks_done': done,
       'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------- MATH ----------
  static Future<int> insertMathSession({
    required String topic, required int totalQuestions, required int correct,
    required int totalTimeMs, required int avgTimeMs, required DateTime startedAt,
    required List<Map<String, dynamic>> questionLogs,
  }) async {
    final d = await db;
    try { await d.execute('CREATE TABLE IF NOT EXISTS math_session_details(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id INTEGER, question TEXT, correct_answer TEXT, user_answer TEXT, is_correct INTEGER, time_ms INTEGER)'); } catch (_) {}
    final now = DateTime.now();
    final sessionId = await d.insert('math_sessions', {
      'topic': topic, 'total_questions': totalQuestions, 'correct': correct,
      'total_time_ms': totalTimeMs, 'avg_time_ms': avgTimeMs,
      'session_date': fmtDate(now),
      'started_at': startedAt.toIso8601String(),
      'finished_at': now.toIso8601String(),
    });
    for (var log in questionLogs) {
      try {
        await d.insert('math_session_details', {
          'session_id': sessionId, 'question': log['question'],
          'correct_answer': log['correct'], 'user_answer': log['user'],
          'is_correct': log['isCorrect'] ? 1 : 0, 'time_ms': log['timeMs'],
        });
      } catch (e) { print('detail insert error: \$e'); }
    }
    return sessionId;
  }

  static Future<List<Map<String, dynamic>>> getMathSessionDetails(int sessionId) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS math_session_details(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id INTEGER, question TEXT, correct_answer TEXT, user_answer TEXT, is_correct INTEGER, time_ms INTEGER)');
      return await d.query('math_session_details', where: 'session_id = ?', whereArgs: [sessionId], orderBy: 'id ASC');
    } catch (e) { return []; }
  }

  static Future<List<Map<String, dynamic>>> allMathSessions() async =>
    (await db).query('math_sessions', orderBy: 'started_at DESC');

  static Future<Map<String, dynamic>?> lastMathSession(String topic) async {
    final rows = await (await db).query('math_sessions',
      where: 'topic = ?', whereArgs: [topic], orderBy: 'started_at DESC', limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  static Future<Map<String, Map<String, dynamic>>> mathSummary() async {
    final rows = await (await db).rawQuery('''
      SELECT topic, COUNT(*) as sessions, SUM(correct) as total_correct,
        SUM(total_questions) as total_q, SUM(total_time_ms) as total_ms,
        MIN(avg_time_ms) as best_avg_ms
      FROM math_sessions GROUP BY topic
    ''');
    return {for (final r in rows) r['topic'] as String: r};
  }

  static Future<Set<String>> todayCompletedTopics() async {
    final today = fmtDate(DateTime.now());
    final rows = await (await db).query('math_sessions',
      columns: ['topic'], where: 'session_date = ?', whereArgs: [today]);
    return rows.map((r) => r['topic'] as String).toSet();
  }

  static Future<int> todayQuestionCount() async {
    final today = fmtDate(DateTime.now());
    final rows = await (await db).rawQuery(
      'SELECT COALESCE(SUM(total_questions), 0) as c FROM math_sessions WHERE session_date = ?',
      [today]);
    return (rows.first['c'] as int?) ?? 0;
  }

  static Future<Map<String, dynamic>> mathAggregateRange(DateTime from, DateTime to) async {
    final rows = await (await db).rawQuery('''
      SELECT COALESCE(SUM(total_questions), 0) as q,
             COALESCE(SUM(correct), 0) as c,
             COALESCE(SUM(total_time_ms), 0) as t,
             COUNT(*) as s
      FROM math_sessions WHERE session_date >= ? AND session_date <= ?
    ''', [fmtDate(from), fmtDate(to)]);
    final r = rows.first;
    final q = (r['q'] as int?) ?? 0;
    final c = (r['c'] as int?) ?? 0;
    final t = (r['t'] as int?) ?? 0;
    final s = (r['s'] as int?) ?? 0;
    return {
      'questions': q, 'correct': c, 'time_ms': t, 'sessions': s,
      'accuracy': q == 0 ? 0.0 : c * 100.0 / q,
      'avg_time_ms': q == 0 ? 0 : t ~/ q,
    };
  }

  static Future<List<Map<String, dynamic>>> mathDailyStats(int days) async {
    final since = fmtDate(DateTime.now().subtract(Duration(days: days - 1)));
    return (await db).rawQuery('''
      SELECT session_date,
             SUM(total_questions) as q,
             SUM(correct) as c
      FROM math_sessions
      WHERE session_date >= ?
      GROUP BY session_date
      ORDER BY session_date ASC
    ''', [since]);
  }

  // ---------- WORKOUT & PROFILE ----------
  static Future<Map<String, dynamic>?> getProfile() async {
    try {
      final d = await db;
      // Safety net: Create table if it somehow didn't get created
      await d.execute('CREATE TABLE IF NOT EXISTS user_profile(id INTEGER PRIMARY KEY, dob TEXT, age INTEGER, gender TEXT, height REAL, weight REAL, body_fat REAL, target_body_fat REAL, goal TEXT, diet_type TEXT, days_per_week INTEGER, body_type TEXT, rank TEXT, xp INTEGER, points INTEGER)');
      try { await d.execute('ALTER TABLE user_profile ADD COLUMN dob TEXT'); } catch (_) {}
      final rows = await d.query('user_profile', limit: 1);
      return rows.isEmpty ? null : rows.first;
    } catch (e) {
      print("Profile fetch error: \$e");
      return null;
    }
  }

  static Future<void> saveProfile(Map<String, dynamic> profile) async {
    final d = await db;
    await d.delete('user_profile');
    await d.insert('user_profile', profile);
  }

  static Future<int> getTodayWater() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS water_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, amount_ml INTEGER NOT NULL)');
      final today = fmtDate(DateTime.now());
      final rows = await d.rawQuery("SELECT SUM(amount_ml) as total FROM water_logs WHERE date = ?", [today]);
      return (rows.first['total'] as int?) ?? 0;
    } catch (e) {
      print("Water fetch error: \$e");
      return 0;
    }
  }

  static Future<void> addWater(int amount) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS water_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, amount_ml INTEGER NOT NULL)');
      final today = fmtDate(DateTime.now());
      await d.insert('water_logs', {'date': today, 'amount_ml': amount});
    } catch (e) {
      print("Water add error: \$e");
    }
  }

    
  
  
  // ---------- SYSTEM HELPERS ----------
  static Future<void> addXpAndPoints(int xp, int points) async {
    final d = await db;
    final profile = await getProfile();
    if (profile == null) return;
    
    int currentXp = (profile['xp'] as int?) ?? 0;
    int currentPts = (profile['points'] as int?) ?? 0;
    String currentRank = profile['rank'] as String? ?? 'E';
    
    int newXp = currentXp + xp;
    String newRank = currentRank;
    
    // Rank thresholds (E: 0, D: 500, C: 1500, B: 3000, A: 5000, S: 10000)
    if (newXp >= 10000) newRank = 'S';
    else if (newXp >= 5000) newRank = 'A';
    else if (newXp >= 3000) newRank = 'B';
    else if (newXp >= 1500) newRank = 'C';
    else if (newXp >= 500) newRank = 'D';

    await d.update('user_profile', {
      'xp': newXp,
      'points': currentPts + points,
      'rank': newRank
    }, where: 'id = 1');
  }

  // ---------- WORKOUT LOGGER ----------
  static Future<List<String>> getExercisesForGoal(String goal) async {
    if (goal.contains('Muscle') || goal.contains('Weight Gain')) {
      return ['Bench Press', 'Squats', 'Deadlift', 'Pull Ups', 'Shoulder Press', 'Barbell Rows', 'Bicep Curls', 'Tricep Pushdowns'];
    } else if (goal.contains('Fat Loss')) {
      return ['Push Ups', 'Bodyweight Squats', 'Burpees', 'Plank', 'Mountain Climbers', 'Jumping Jacks', 'Lunges', 'Russian Twists'];
    }
    return ['Push Ups', 'Pull Ups', 'Squats', 'Plank', 'Dumbbell Press', 'Dumbbell Rows'];
  }

  static Future<void> finishWorkout(List<Map<String, dynamic>> session) async {
    final d = await db;
    int totalSets = 0;
    for (var log in session) {
      await d.execute('CREATE TABLE IF NOT EXISTS workout_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL, exercise TEXT NOT NULL, weight REAL NOT NULL, reps INTEGER NOT NULL, sets INTEGER NOT NULL)');
      await d.insert('workout_logs', {
        'date': fmtDate(DateTime.now()) + ' ' + DateTime.now().toIso8601String().substring(11, 16),
        'exercise': log['exercise'],
        'weight': log['weight'],
        'reps': log['reps'],
        'sets': log['sets'],
      });
      totalSets += (log['sets'] as int);
    }
    
    // Award XP and Points (e.g., 5 XP and 2 Points per set)
    int xpEarned = totalSets * 5;
    int ptsEarned = totalSets * 2;
    await addXpAndPoints(xpEarned, ptsEarned);
  }
  // ---------- TRANSACTIONS ----------
  static Future<void> addTransaction(double amount, String type, String category, String? note, String date) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, note TEXT, date TEXT NOT NULL)');
      await d.insert('transactions', {'amount': amount, 'type': type, 'category': category, 'note': note, 'date': date});
    } catch (e) {}
  }

  static Future<void> updateTransaction(int id, double amount, String type, String category, String? note, String date) async {
    try {
      final d = await db;
      await d.update('transactions', {'amount': amount, 'type': type, 'category': category, 'note': note, 'date': date}, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> deleteTransaction(int id) async {
    try {
      await (await db).delete('transactions', where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getTransactions() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL, type TEXT NOT NULL, category TEXT NOT NULL, note TEXT, date TEXT NOT NULL)');
      return await d.query('transactions', orderBy: 'date DESC, id DESC');
    } catch (e) { return []; }
  }

  // ---------- BUDGETS ----------
  static Future<void> setBudget(String category, double limit, String month) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS budgets(id INTEGER PRIMARY KEY AUTOINCREMENT, category TEXT, limit_amount REAL, month TEXT, UNIQUE(category, month))');
      await d.insert('budgets', {'category': category, 'limit_amount': limit, 'month': month}, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {}
  }

  static Future<Map<String, double>> getBudgets(String month) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS budgets(id INTEGER PRIMARY KEY AUTOINCREMENT, category TEXT, limit_amount REAL, month TEXT, UNIQUE(category, month))');
      final rows = await d.query('budgets', where: 'month = ?', whereArgs: [month]);
      return {for (var r in rows) r['category'] as String: (r['limit_amount'] as num).toDouble()};
    } catch (e) { return {}; }
  }

  // ---------- HABITS ----------
  static Future<void> addHabit(String name) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS habits(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT)');
      await d.insert('habits', {'name': name});
    } catch (e) {}
  }

  static Future<void> deleteHabit(int id) async {
    try {
      final d = await db;
      await d.delete('habits', where: 'id = ?', whereArgs: [id]);
      await d.delete('habit_logs', where: 'habit_id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getHabits() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS habits(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT)');
      return await d.query('habits');
    } catch (e) { return []; }
  }

  static Future<Set<String>> getHabitLogs(String month) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS habit_logs(habit_id INTEGER, date TEXT, PRIMARY KEY(habit_id, date))');
      final rows = await d.query('habit_logs', where: 'date LIKE ?', whereArgs: ['$month%']);
      return rows.map((r) => '${r['habit_id']}_${r['date']}').toSet();
    } catch (e) { return {}; }
  }

  static Future<void> toggleHabit(int habitId, String date) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS habit_logs(habit_id INTEGER, date TEXT, PRIMARY KEY(habit_id, date))');
      final existing = await d.query('habit_logs', where: 'habit_id = ? AND date = ?', whereArgs: [habitId, date]);
      if (existing.isEmpty) {
        await d.insert('habit_logs', {'habit_id': habitId, 'date': date});
      } else {
        await d.delete('habit_logs', where: 'habit_id = ? AND date = ?', whereArgs: [habitId, date]);
      }
    } catch (e) {}
  }

  // ---------- DIARY ----------
  static Future<void> addDiaryEntry(String content) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS diary(id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT, date TEXT)');
      await d.insert('diary', {'content': content, 'date': DateTime.now().toIso8601String()});
    } catch (e) {}
  }

  static Future<void> deleteDiaryEntry(int id) async {
    try {
      await (await db).delete('diary', where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getDiaryEntries() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS diary(id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT, date TEXT)');
      return await d.query('diary', orderBy: 'date DESC');
    } catch (e) { return []; }
  }

  // ---------- SKILL TRACKER ----------
  static Future<void> addSkill(String name, int totalLessons) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS skills(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, total_lessons INTEGER, completed_lessons INTEGER DEFAULT 0, created_at TEXT)');
      await d.insert('skills', {'name': name, 'total_lessons': totalLessons, 'completed_lessons': 0, 'created_at': fmtDate(DateTime.now())});
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getSkills() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS skills(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, total_lessons INTEGER, completed_lessons INTEGER DEFAULT 0, created_at TEXT)');
      return await d.query('skills', orderBy: 'id DESC');
    } catch (e) { return []; }
  }

  static Future<void> deleteSkill(int id) async {
    try {
      final d = await db;
      await d.delete('skills', where: 'id = ?', whereArgs: [id]);
      await d.delete('skill_logs', where: 'skill_id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> incrementSkillProgress(int id) async {
    try {
      final d = await db;
      final rows = await d.query('skills', where: 'id = ?', whereArgs: [id]);
      if (rows.isNotEmpty) {
        int completed = (rows.first['completed_lessons'] as int) + 1;
        int total = rows.first['total_lessons'] as int;
        if (completed > total) completed = total;
        await d.update('skills', {'completed_lessons': completed}, where: 'id = ?', whereArgs: [id]);
      }
    } catch (e) {}
  }

  static Future<void> addSkillLog(int skillId, String note) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS skill_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, skill_id INTEGER, note TEXT, date TEXT)');
      await d.insert('skill_logs', {'skill_id': skillId, 'note': note, 'date': DateTime.now().toIso8601String()});
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getSkillLogs(int skillId) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS skill_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, skill_id INTEGER, note TEXT, date TEXT)');
      return await d.query('skill_logs', where: 'skill_id = ?', whereArgs: [skillId], orderBy: 'date DESC');
    } catch (e) { return []; }
  }

  
  
  // ---------- WORKOUT PLANS ----------

  static Future<void> removeExerciseFromPlan(int id) async {
    try { await (await db).delete('workout_plans', where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }



  // ---------- FOCUS SESSIONS ----------
  static Future<void> addFocusSession(int minutes, String taskName) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS focus_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT, minutes INTEGER, task_name TEXT, date TEXT)');
      await d.insert('focus_sessions', {'minutes': minutes, 'task_name': taskName, 'date': fmtDate(DateTime.now())});
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getTodayFocusSessions() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS focus_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT, minutes INTEGER, task_name TEXT, date TEXT)');
      return await d.query('focus_sessions', where: 'date = ?', whereArgs: [fmtDate(DateTime.now())], orderBy: 'id DESC');
    } catch (e) { return []; }
  }

  // ---------- BILLS & GROCERIES ----------
  static Future<void> addBill(String name, double amount, String dueDate) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS bills(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, amount REAL, due_date TEXT, is_paid INTEGER DEFAULT 0)');
      await d.insert('bills', {'name': name, 'amount': amount, 'due_date': dueDate, 'is_paid': 0});
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getBills() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS bills(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, amount REAL, due_date TEXT, is_paid INTEGER DEFAULT 0)');
      return await d.query('bills', orderBy: 'is_paid ASC, due_date ASC');
    } catch (e) { return []; }
  }

  static Future<void> markBillPaid(int id, String name, double amount) async {
    try {
      final d = await db;
      await d.update('bills', {'is_paid': 1}, where: 'id = ?', whereArgs: [id]);
      // Auto-log to Expenses
      await d.insert('transactions', {
        'amount': amount, 'type': 'expense', 'category': 'Bills', 
        'note': name, 'date': fmtDate(DateTime.now())
      });
    } catch (e) {}
  }

  static Future<void> deleteBill(int id) async {
    try { await (await db).delete('bills', where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }


  // ---------- ADVANCED GROCERIES ----------
  static Future<void> addGrocery(String name, double qty, String unit, double price) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS groceries(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, qty REAL, price REAL, is_bought INTEGER DEFAULT 0, bought_date TEXT)');
      await d.insert('groceries', {'name': name, 'qty': qty, 'unit': unit, 'price': price, 'is_bought': 0});
    } catch (e) {}
  }

  static Future<void> updateGrocery(int id, String name, double qty, String unit, double price) async {
    try {
      await (await db).update('groceries', {'name': name, 'qty': qty, 'unit': unit, 'price': price}, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> deleteGrocery(int id) async {
    try { await (await db).delete('groceries', where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getGroceries() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS groceries(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, qty REAL, price REAL, is_bought INTEGER DEFAULT 0, bought_date TEXT)');
      // Migration: add columns if they exist on an old schema
      try { await d.execute('ALTER TABLE groceries ADD COLUMN qty REAL DEFAULT 1'); } catch (_) {}
      try { await d.execute('ALTER TABLE groceries ADD COLUMN price REAL DEFAULT 0'); } catch (_) {}
      try { await d.execute('ALTER TABLE groceries ADD COLUMN bought_date TEXT'); } catch (_) {}
      try { await d.execute("ALTER TABLE groceries ADD COLUMN unit TEXT DEFAULT 'pcs'"); } catch (_) {}
      return await d.query('groceries', orderBy: 'is_bought ASC, id DESC');
    } catch (e) { return []; }
  }

  static Future<void> toggleGrocery(int id, bool isBought) async {
    try {
      final d = await db;
      final date = isBought ? fmtDate(DateTime.now()) : null;
      await d.update('groceries', {'is_bought': isBought ? 1 : 0, 'bought_date': date}, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> clearBoughtGroceries() async {
    try { await (await db).delete('groceries', where: 'is_bought = 1'); } catch (e) {}
  }

  // Get last bought price to compare
  static Future<double?> getLastPrice(String name) async {
    try {
      final d = await db;
      final rows = await d.query('groceries', where: 'name = ? AND is_bought = 1', whereArgs: [name], orderBy: 'id DESC', limit: 1);
      return rows.isEmpty ? null : (rows.first['price'] as num).toDouble();
    } catch (e) { return null; }
  }

  // Repeat items from a previous month
  static Future<int> repeatLastMonthGroceries() async {
    try {
      final d = await db;
      // Find all bought items from the previous calendar month
      final now = DateTime.now();
      final lastMonth = DateTime(now.year, now.month - 1, 1);
      final lastMonthStr = '${lastMonth.year}-${lastMonth.month.toString().padLeft(2, '0')}%';

      final rows = await d.query('groceries', where: 'is_bought = 1 AND bought_date LIKE ?', whereArgs: [lastMonthStr]);
      
      // Prevent duplicates if the item is already in the current list
      final current = await d.query('groceries', where: 'is_bought = 0');
      final currentNames = current.map((c) => c['name'] as String).toSet();
      
      int added = 0;
      for (var row in rows) {
        if (!currentNames.contains(row['name'])) {
          await d.insert('groceries', {
            'name': row['name'], 'qty': row['qty'], 'price': row['price'], 'is_bought': 0
          });
          added++;
        }
      }
      return added;
    } catch (e) { return 0; }
  }

  // ---------- PANTRY & GROCERY SPEND ----------
  static Future<double> getGrocerySpend(String month) async {
    try {
      final d = await db;
      final rows = await d.rawQuery("SELECT SUM(qty * price) as total FROM groceries WHERE bought_date LIKE ?", ['$month%']);
      return (rows.first['total'] as num?)?.toDouble() ?? 0.0;
    } catch (e) { return 0.0; }
  }

  static Future<void> addPantryItem(String name, double qty, String unit) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS pantry(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, qty REAL, unit TEXT)');
      await d.insert('pantry', {'name': name, 'qty': qty, 'unit': unit});
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> getPantry() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS pantry(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, qty REAL, unit TEXT)');
      return await d.query('pantry', orderBy: 'name ASC');
    } catch (e) { return []; }
  }

  static Future<void> updatePantryQty(int id, double newQty) async {
    try {
      final d = await db;
      if (newQty <= 0) {
        await d.delete('pantry', where: 'id = ?', whereArgs: [id]);
      } else {
        await d.update('pantry', {'qty': newQty}, where: 'id = ?', whereArgs: [id]);
      }
    } catch (e) {}
  }

  // ---------- MATH ANALYTICS ----------
  static Future<Map<String, dynamic>> getMathAllTimeStats() async {
    try {
      final d = await db;
      final rows = await d.rawQuery('SELECT COALESCE(SUM(total_questions), 0) as q, COALESCE(SUM(correct), 0) as c, COUNT(*) as sessions FROM math_sessions');
      final r = rows.first;
      final q = (r['q'] as int?) ?? 0;
      final c = (r['c'] as int?) ?? 0;
      return {
        'questions': q, 'correct': c, 'sessions': (r['sessions'] as int?) ?? 0,
        'accuracy': q == 0 ? 0.0 : c * 100.0 / q,
      };
    } catch (e) { return {'questions': 0, 'correct': 0, 'sessions': 0, 'accuracy': 0.0}; }
  }

  static Future<List<Map<String, dynamic>>> getMathTopicBreakdown() async {
    try {
      final d = await db;
      return await d.rawQuery('SELECT topic, SUM(total_questions) as q, SUM(correct) as c FROM math_sessions GROUP BY topic ORDER BY q DESC');
    } catch (e) { return []; }
  }

  // ---------- AUTO CLEANUP ----------
  static Future<void> pruneOldMathData() async {
    try {
      final d = await db;
      final cutoff = fmtDate(DateTime.now().subtract(const Duration(days: 7)));
      await d.delete('math_sessions', where: 'session_date < ?', whereArgs: [cutoff]);
      await d.execute('DELETE FROM math_session_details WHERE session_id NOT IN (SELECT id FROM math_sessions)');
    } catch (e) { print('Prune error: \$e'); }
  }

  // ---------- WORKOUT STREAK & PROFILE ----------



  // ---------- WORKOUT STREAK & PROFILE ----------
  
  
  
  
  
  
  // ---------- WORKOUT STATS & HISTORY ----------

  // ---------- WORKOUT SECTION (CLEAN) ----------

  static Future<void> addExerciseToPlan(int dayOfWeek, String exercise, String type) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS workout_plans(id INTEGER PRIMARY KEY AUTOINCREMENT, day_of_week INTEGER, exercise TEXT, type TEXT)');
      await d.insert('workout_plans', {'day_of_week': dayOfWeek, 'exercise': exercise, 'type': type});
    } catch (e) {}
  }

  
  static Future<List<Map<String, dynamic>>> getPlanForDay(int dayOfWeek) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS workout_plans(id INTEGER PRIMARY KEY AUTOINCREMENT, day_of_week INTEGER, exercise TEXT, type TEXT DEFAULT "weight")');
      final info = await d.rawQuery('PRAGMA table_info(workout_plans)');
      if (!info.any((c) => c['name'] == 'type')) {
        await d.execute('ALTER TABLE workout_plans ADD COLUMN type TEXT DEFAULT "weight"');
      }
      return await d.query('workout_plans', where: 'day_of_week = ?', whereArgs: [dayOfWeek], orderBy: 'id ASC');
    } catch (e) { return []; }
  }

  static Future<List<Map<String, dynamic>>> getAllPlans() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS workout_plans(id INTEGER PRIMARY KEY AUTOINCREMENT, day_of_week INTEGER, exercise TEXT, type TEXT DEFAULT "weight")');
      final info = await d.rawQuery('PRAGMA table_info(workout_plans)');
      if (!info.any((c) => c['name'] == 'type')) {
        await d.execute('ALTER TABLE workout_plans ADD COLUMN type TEXT DEFAULT "weight"');
      }
      return await d.query('workout_plans', orderBy: 'day_of_week ASC, id ASC');
    } catch (e) { return []; }
  }

  static Future<void> insertWorkoutLog(String exercise, double? weight, int? reps, int? sets, {double? distance, int? duration}) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS workout_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT, exercise TEXT, weight REAL, reps INTEGER, sets INTEGER, distance REAL, duration INTEGER)');
      
      final info = await d.rawQuery('PRAGMA table_info(workout_logs)');
      final cols = info.map((c) => c['name'] as String).toList();
      if (!cols.contains('distance')) await d.execute('ALTER TABLE workout_logs ADD COLUMN distance REAL DEFAULT 0');
      if (!cols.contains('duration')) await d.execute('ALTER TABLE workout_logs ADD COLUMN duration INTEGER DEFAULT 0');
      
      await d.insert('workout_logs', {
        'date': fmtDate(DateTime.now()) + ' ' + DateTime.now().toIso8601String().substring(11, 16),
        'exercise': exercise,
        'weight': weight ?? 0,
        'reps': reps ?? 0,
        'sets': sets ?? 0,
        'distance': distance ?? 0,
        'duration': duration ?? 0,
      });
      print('✅ Saved: ' + exercise);
    } catch (e) { print('❌ Insert log error: ' + e.toString()); }
  }

  static Future<List<Map<String, dynamic>>> getWorkoutLogs() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS workout_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT, exercise TEXT, weight REAL, reps INTEGER, sets INTEGER, distance REAL, duration INTEGER)');
      return await d.query('workout_logs', orderBy: 'date DESC, id DESC');
    } catch (e) { return []; }
  }

  static Future<Map<String, dynamic>?> getLastLogForExercise(String ex) async {
    try {
      final d = await db;
      final rows = await d.query('workout_logs', where: 'exercise = ?', whereArgs: [ex], orderBy: 'id DESC', limit: 1);
      return rows.isEmpty ? null : rows.first;
    } catch (e) { return null; }
  }

  static Future<void> deleteWorkoutLog(int id) async {
    try { await (await db).delete('workout_logs', where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }

  static Future<void> updateWorkoutLog(int id, double? weight, int? reps, int? sets, {double? distance, int? duration}) async {
    try {
      final d = await db;
      await d.update('workout_logs', {
        'weight': weight ?? 0,
        'reps': reps ?? 0,
        'sets': sets ?? 0,
        'distance': distance ?? 0,
        'duration': duration ?? 0,
      }, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<Map<String, dynamic>> getWorkoutStats() async {
    try {
      final d = await db;
      final thisMonth = DateFormat('yyyy-MM').format(DateTime.now());
      final allTime = await d.rawQuery('SELECT COUNT(*) as sessions, COALESCE(SUM(weight * reps * sets), 0) as volume FROM workout_logs');
      final monthRes = await d.rawQuery("SELECT COUNT(*) as sessions FROM workout_logs WHERE date LIKE ?", [thisMonth + '%']);
      return {
        'totalSessions': (allTime.first['sessions'] as int?) ?? 0,
        'totalVolume': ((allTime.first['volume'] as num?) ?? 0).toDouble(),
        'monthSessions': (monthRes.first['sessions'] as int?) ?? 0,
      };
    } catch (e) { return {'totalSessions': 0, 'totalVolume': 0.0, 'monthSessions': 0}; }
  }

  // ---------- PROFILE (BULLETPROOF) ----------
  static Future<void> updateUserProfile(Map<String, dynamic> updates) async {
    try {
      final d = await db;
      try { await d.execute('ALTER TABLE user_profile ADD COLUMN dob TEXT'); } catch (_) {}
      await d.execute('CREATE TABLE IF NOT EXISTS user_profile(id INTEGER PRIMARY KEY, dob TEXT, age INTEGER, gender TEXT, height REAL, weight REAL, body_fat REAL, target_body_fat REAL, goal TEXT, diet_type TEXT, days_per_week INTEGER, body_type TEXT, rank TEXT, xp INTEGER, points INTEGER)');
      
      try { await d.execute('ALTER TABLE user_profile ADD COLUMN dob TEXT'); } catch (_) {}
      final rows = await d.query('user_profile', limit: 1);
      if (rows.isEmpty) {
        final newRow = <String, dynamic>{
          'id': 1, 'age': 26, 'gender': 'Male', 'height': 165.0, 'weight': 68.0,
          'body_fat': 25.0, 'target_body_fat': 15.0,
          'goal': 'Fat Loss (Cut)', 'diet_type': 'Natural',
          'days_per_week': 3, 'body_type': 'Skinny',
          'rank': 'E', 'xp': 0, 'points': 0,
        };
        newRow.addAll(updates);
        final id = await d.insert('user_profile', newRow);
        print('✅ Profile CREATED id=' + id.toString() + ' data=' + updates.toString());
      } else {
        final id = rows.first['id'];
        final n = await d.update('user_profile', updates, where: 'id = ?', whereArgs: [id]);
        print('✅ Profile UPDATED rows=' + n.toString() + ' id=' + id.toString() + ' data=' + updates.toString());
      }
    } catch (e) { print('❌ Profile update error: ' + e.toString()); }
  }

  // ---------- STREAK WITH GAP INFO ----------
  static Future<Map<String, dynamic>> getStreakInfo() async {
    try {
      final logs = await getWorkoutLogs();
      final plans = await getAllPlans();
      
      // 1. Map out the weekly plan (1=Mon, 7=Sun)
      final planMap = <int, bool>{};
      for (var p in plans) {
        planMap[p['day_of_week'] as int] = true;
      }
      
      // 2. Get dates with logs (YYYY-MM-DD)
      Set<String> dates = logs.map((l) => (l['date'] as String).substring(0, 10)).toSet();
      DateTime today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
      
      int streak = 0;
      int gapDays = -1;
      String? lastDateStr;
      
      // 3. Loop backwards up to 365 days
      for (var i = 0; i < 365; i++) {
        DateTime checkDay = today.subtract(Duration(days: i));
        String checkStr = fmtDate(checkDay);
        
        bool hasLog = dates.contains(checkStr);
        bool isPlanned = planMap[checkDay.weekday] ?? false;
        
        if (hasLog) {
          streak++;
          if (lastDateStr == null) {
            lastDateStr = checkStr;
            gapDays = i;
          }
        } else if (!isPlanned) {
          // REST DAY (No plan). Doesn't break streak.
          continue;
        } else {
          // Planned workout missed.
          if (i == 0) {
            // Today is planned but not done yet. Don't break streak.
            continue;
          }
          break; // Streak broken!
        }
      }
      
      if (lastDateStr == null) return {'streak': 0, 'gapDays': -1, 'lastDate': null};
      
      return {
        'streak': streak,
        'gapDays': gapDays,
        'lastDate': lastDateStr,
      };
    } catch (e) { return {'streak': 0, 'gapDays': -1, 'lastDate': null}; }
  }

  // ---------- WEEKLY XP CHART ----------
  static Future<List<Map<String, dynamic>>> getWeeklyXP() async {
    try {
      final d = await db;
      final now = DateTime.now();
      final List<Map<String, dynamic>> result = [];
      
      for (int i = 6; i >= 0; i--) {
        final day = now.subtract(Duration(days: i));
        final ds = fmtDate(day);
        final logs = await d.query('workout_logs', where: 'date LIKE ?', whereArgs: ['$ds%']);
        
        int xp = 0;
        for (var l in logs) {
          final type = l['exercise'].toString().toLowerCase();
          if (type.contains('run') || type.contains('cycle')) {
            xp += (((l['distance'] as num? ?? 0) * 5) + ((l['duration'] as num? ?? 0) / 2)).toInt();
          } else if (type.contains('push') || type.contains('pull') || type.contains('dip') || type.contains('chin')) {
            xp += (((l['reps'] as num? ?? 0) * (l['sets'] as num? ?? 0)) / 10).toInt();
          } else {
            xp += (((l['weight'] as num? ?? 0) * (l['reps'] as num? ?? 0) * (l['sets'] as num? ?? 0)) / 100).toInt();
          }
        }
        result.add({'date': ds, 'day': DateFormat('E').format(day), 'xp': xp});
      }
      return result;
    } catch (e) { return []; }
  }

  // ---------- EXERCISE PROGRESS & PRs ----------
  static Future<List<Map<String, dynamic>>> getExerciseHistory(String exercise) async {
    try {
      final d = await db;
      return await d.query('workout_logs', where: 'exercise = ?', whereArgs: [exercise], orderBy: 'date ASC');
    } catch (e) { return []; }
  }

  static Future<double> getPersonalRecord(String exercise, String type) async {
    try {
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
    } catch (e) { return 0; }
  }

  static Future<void> updateQuote(int id, String text, String? author) async {
    try {
      await (await db).update('quotes', {'text': text, 'author': author}, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> updateHabit(int id, String name) async {
    try { await (await db).update('habits', {'name': name}, where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }

  static Future<int> getTotalHabitCheckins() async {
    try {
      final d = await db;
      final rows = await d.rawQuery('SELECT COUNT(*) as total FROM habit_logs');
      return (rows.first['total'] as int?) ?? 0;
    } catch (e) { return 0; }
  }

  static Future<void> updateDiaryEntry(int id, String content, String mood) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS diary(id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT, date TEXT, mood TEXT)');
      final info = await d.rawQuery('PRAGMA table_info(diary)');
      if (!info.any((c) => c['name'] == 'mood')) {
        await d.execute('ALTER TABLE diary ADD COLUMN mood TEXT DEFAULT "neutral"');
      }
      await d.update('diary', {'content': content, 'mood': mood}, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> addDiaryEntryWithMood(String content, String mood) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS diary(id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT, date TEXT, mood TEXT)');
      final info = await d.rawQuery('PRAGMA table_info(diary)');
      if (!info.any((c) => c['name'] == 'mood')) {
        await d.execute('ALTER TABLE diary ADD COLUMN mood TEXT DEFAULT "neutral"');
      }
      await d.insert('diary', {'content': content, 'date': DateTime.now().toIso8601String(), 'mood': mood});
    } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> searchDiary(String query) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS diary(id INTEGER PRIMARY KEY AUTOINCREMENT, content TEXT, date TEXT, mood TEXT)');
      return await d.query('diary', where: 'content LIKE ?', whereArgs: ['%' + query + '%'], orderBy: 'date DESC');
    } catch (e) { return []; }
  }

  static Future<void> updateSkill(int id, String name, int totalLessons) async {
    try {
      await (await db).update('skills', {'name': name, 'total_lessons': totalLessons}, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> deleteSkillLog(int id) async {
    try {
      await (await db).delete('skill_logs', where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  static Future<void> updateSkillLog(int id, String note) async {
    try {
      await (await db).update('skill_logs', {'note': note}, where: 'id = ?', whereArgs: [id]);
    } catch (e) {}
  }

  // ---------- COURSES ----------
  static Future<List<Map<String, dynamic>>> allCourses() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS courses(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, status TEXT, start_date TEXT, end_date TEXT, total_lessons INTEGER, completed_lessons INTEGER, link TEXT, notes TEXT, created_at TEXT)');
      return await d.query('courses', orderBy: 'id DESC');
    } catch (e) { return []; }
  }

  static Future<int> insertCourse(Map<String, dynamic> map) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS courses(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, status TEXT, start_date TEXT, end_date TEXT, total_lessons INTEGER, completed_lessons INTEGER, link TEXT, notes TEXT, created_at TEXT)');
      return await d.insert('courses', map);
    } catch (e) { return 0; }
  }

  static Future<void> updateCourse(int id, Map<String, dynamic> map) async {
    try { await (await db).update('courses', map, where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }

  static Future<void> deleteCourse(int id) async {
    try { await (await db).delete('courses', where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> allWatch() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS watch_items(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT, item_type TEXT, status TEXT, current_season INTEGER, current_episode INTEGER, total_seasons INTEGER, total_episodes INTEGER, start_date TEXT, end_date TEXT, rating REAL, notes TEXT, created_at TEXT, updated_at TEXT)');
      final info = await d.rawQuery('PRAGMA table_info(watch_items)');
      final cols = info.map((c) => c['name'] as String).toSet();
      if (!cols.contains('start_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN start_date TEXT'); } catch (_) {} }
      if (!cols.contains('end_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN end_date TEXT'); } catch (_) {} }
      return await d.query('watch_items', orderBy: 'updated_at DESC');
    } catch (e) { print('allWatch error: ' + e.toString()); return []; }
  }

  static Future<int> insertWatch(Map<String, dynamic> m) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS watch_items(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT, item_type TEXT, status TEXT, current_season INTEGER, current_episode INTEGER, total_seasons INTEGER, total_episodes INTEGER, start_date TEXT, end_date TEXT, rating REAL, notes TEXT, created_at TEXT, updated_at TEXT)');
      final info = await d.rawQuery('PRAGMA table_info(watch_items)');
      final cols = info.map((c) => c['name'] as String).toSet();
      if (!cols.contains('start_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN start_date TEXT'); } catch (_) {} }
      if (!cols.contains('end_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN end_date TEXT'); } catch (_) {} }
      return await d.insert('watch_items', m);
    } catch (e) { print('insertWatch error: ' + e.toString()); return 0; }
  }

  static Future<void> updateWatch(int id, Map<String, dynamic> m) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS watch_items(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT, item_type TEXT, status TEXT, current_season INTEGER, current_episode INTEGER, total_seasons INTEGER, total_episodes INTEGER, start_date TEXT, end_date TEXT, rating REAL, notes TEXT, created_at TEXT, updated_at TEXT)');
      final info = await d.rawQuery('PRAGMA table_info(watch_items)');
      final cols = info.map((c) => c['name'] as String).toSet();
      if (!cols.contains('start_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN start_date TEXT'); } catch (_) {} }
      if (!cols.contains('end_date')) { try { await d.execute('ALTER TABLE watch_items ADD COLUMN end_date TEXT'); } catch (_) {} }
      await d.update('watch_items', m, where: 'id = ?', whereArgs: [id]);
    } catch (e) { print('updateWatch error: ' + e.toString()); }
  }

  static Future<void> deleteWatch(int id) async {
    try { await (await db).delete('watch_items', where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }

  static Future<int> insertCred(Map<String, dynamic> m) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS credentials(id INTEGER PRIMARY KEY AUTOINCREMENT, media TEXT, account_name TEXT, username TEXT, password TEXT, phone TEXT, link TEXT, notes TEXT, created_at TEXT)');
      final copy = Map<String, dynamic>.from(m);
      final pw = copy['password'] as String?;
      if (pw != null && pw.isNotEmpty) copy['password'] = EncryptionHelper.encrypt(pw);
      return await d.insert('credentials', copy);
    } catch (e) { print('insertCred error: ' + e.toString()); return 0; }
  }

  static Future<void> updateCred(int id, Map<String, dynamic> m) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS credentials(id INTEGER PRIMARY KEY AUTOINCREMENT, media TEXT, account_name TEXT, username TEXT, password TEXT, phone TEXT, link TEXT, notes TEXT, created_at TEXT)');
      final copy = Map<String, dynamic>.from(m);
      final pw = copy['password'] as String?;
      if (pw != null && pw.isNotEmpty) copy['password'] = EncryptionHelper.encrypt(pw);
      await d.update('credentials', copy, where: 'id = ?', whereArgs: [id]);
    } catch (e) { print('updateCred error: ' + e.toString()); }
  }

  static Future<void> deleteCred(int id) async {
    try { await (await db).delete('credentials', where: 'id = ?', whereArgs: [id]); } catch (e) {}
  }

  static Future<List<Map<String, dynamic>>> allCreds() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS credentials(id INTEGER PRIMARY KEY AUTOINCREMENT, media TEXT, account_name TEXT, username TEXT, password TEXT, phone TEXT, link TEXT, notes TEXT, created_at TEXT)');
      final rows = await d.query('credentials', orderBy: 'media ASC, id DESC');
      return rows.map((r) {
        final copy = Map<String, dynamic>.from(r);
        final pw = copy['password'] as String?;
        if (pw != null && pw.isNotEmpty) copy['password'] = EncryptionHelper.decrypt(pw);
        return copy;
      }).toList();
    } catch (e) { print('allCreds error: ' + e.toString()); return []; }
  }

  // ---------- SKILLS & FOUNDATIONS ----------
  static Future<void> unlockSkill(String skillName) async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS unlocked_skills(id INTEGER PRIMARY KEY AUTOINCREMENT, skill_name TEXT, unlocked_at TEXT)');
      await d.insert('unlocked_skills', {'skill_name': skillName, 'unlocked_at': DateTime.now().toIso8601String()});
    } catch (e) {}
  }

  static Future<List<String>> getUnlockedSkills() async {
    try {
      final d = await db;
      await d.execute('CREATE TABLE IF NOT EXISTS unlocked_skills(id INTEGER PRIMARY KEY AUTOINCREMENT, skill_name TEXT, unlocked_at TEXT)');
      final rows = await d.query('unlocked_skills');
      return rows.map((r) => r['skill_name'] as String).toList();
    } catch (e) { return []; }
  }

  static Future<double> getTotalVolumeForExercise(String exercise) async {
    try {
      final d = await db;
      final rows = await d.rawQuery('SELECT SUM(reps * sets) as total FROM workout_logs WHERE exercise = ?', [exercise]);
      return (rows.first['total'] as num?)?.toDouble() ?? 0;
    } catch (e) { return 0; }
  }

  // ---------- FULL JOURNEY CHART ----------

  // ---------- REST DAYS & JOURNEY ----------
  static Future<int> getRestDays() async {
    try {
      final logs = await getWorkoutLogs();
      if (logs.isEmpty) return 0;
      
      Set<String> dates = logs.map((l) => (l['date'] as String).substring(0, 10)).toSet();
      // Find the oldest log date
      String firstDateStr = dates.reduce((a, b) => a.compareTo(b) < 0 ? a : b);
      DateTime firstDate = DateTime.parse(firstDateStr);
      
      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);
      
      int totalDays = today.difference(firstDate).inDays + 1;
      int workoutDays = dates.length;
      int restDays = totalDays - workoutDays;
      
      return restDays < 0 ? 0 : restDays;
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
      
      final sortedDates = dailyXp.keys.toList()..sort();
      if (sortedDates.isEmpty) return [];
      
      DateTime current = DateTime.parse(sortedDates.first);
      DateTime now = DateTime.now();
      DateTime today = DateTime(now.year, now.month, now.day);
      
      List<Map<String, dynamic>> journey = [];
      int cumulativeXp = 0;
      int dayCounter = 1;
      
      while (!current.isAfter(today)) {
        final ds = fmtDate(current);
        final xpToday = dailyXp[ds] ?? 0;
        cumulativeXp += xpToday;
        
        journey.add({
          'day': dayCounter,
          'xp': cumulativeXp,
          'earned': xpToday,
          'date': ds,
        });
        
        current = current.add(const Duration(days: 1));
        dayCounter++;
      }
      
      return journey;
    } catch (e) { return []; }
  }
}
