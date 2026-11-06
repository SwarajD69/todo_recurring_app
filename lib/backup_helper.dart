import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'db.dart';

class BackupHelper {
  // Every single table in the app
  static const _tables = [
    'todos', 'completions', 'skips', 'overrides',
    'quotes', 'quote_history',
    'notes', 'folders', 'files',
    'mocks', 'math_sessions',
    'exams', 'exam_stages',
    'watch_items', 'credentials',
    'transactions', 'budgets',
    'habits', 'habit_logs',
    'diary', 'skills', 'skill_logs',
    'workout_plans', 'workout_logs', 'weight_logs', 'water_logs', 'focus_sessions',
    'daily_log', 'user_profile'
  ];

  static Future<Map<String, dynamic>> exportAll() async {
    final db = await DB.db;
    final data = <String, dynamic>{};
    
    for (final t in _tables) {
      try {
        data[t] = await db.query(t);
      } catch (_) {
        data[t] = []; // Table might not exist yet, skip safely
      }
    }
    
    return {
      'app': 'StudyBuddy',
      'version': 18, // Upgraded version
      'exported_at': DateTime.now().toIso8601String(),
      'data': data,
    };
  }

  static Future<File> writeToFile() async {
    final json = await exportAll();
    final str = const JsonEncoder.withIndent('  ').convert(json);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/studybuddy_backup_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(str);
    return file;
  }

  static Future<void> shareBackup() async {
    final file = await writeToFile();
    await Share.shareXFiles([XFile(file.path)], text: 'My StudyBuddy Backup');
  }

  static Future<bool> importFromFile() async {
    final res = await FilePicker.pickFile();
    if (res == null || res.path == null) return false;
    
    final content = await File(res.path!).readAsString();
    final Map<String, dynamic> json = jsonDecode(content);
    final data = json['data'] as Map<String, dynamic>?;
    if (data == null) throw 'Invalid backup file format.';

    final db = await DB.db;
    
    // Wipe old data and insert new data
    await db.transaction((txn) async {
      // 1. Clear all tables
      for (final t in _tables) {
        try { await txn.delete(t); } catch (_) {}
      }
      
      // 2. Insert backed up data
      for (final t in _tables) {
        final rows = data[t] as List?;
        if (rows == null) continue;
        for (final row in rows) {
          try {
            await txn.insert(t, Map<String, dynamic>.from(row));
          } catch (_) {
            // Skip if row is corrupted or schema mismatch
          }
        }
      }
    });
    
    return true;
  }
}
