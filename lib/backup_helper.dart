import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'db.dart';

class BackupHelper {
  // Every table in the app
  static const List<String> _tables = [
    'todos', 'completions', 'skips', 'overrides',
    'quotes', 'quote_history',
    'notes', 'folders', 'files',
    'mocks', 'math_sessions', 'math_session_details',
    'exams', 'exam_stages',
    'watch_items',
    'credentials',
    'transactions', 'budgets',
    'habits', 'habit_logs',
    'diary',
    'skills', 'skill_logs',
    'workout_plans', 'workout_logs', 'weight_logs', 'water_logs', 'unlocked_skills',
    'user_profile', 'daily_log',
    'focus_sessions',
    'courses',
  ];

  // ---------- EXPORT ----------
  static Future<Map<String, dynamic>> exportAll() async {
    final db = await DB.db;
    final data = <String, dynamic>{};
    final counts = <String, int>{};

    for (final t in _tables) {
      try {
        final rows = await db.query(t);
        data[t] = rows;
        counts[t] = rows.length;
      } catch (_) {
        data[t] = [];
        counts[t] = 0;
      }
    }

    return {
      'app': 'StudyBuddy',
      'version': 3,
      'schema_version': 14,
      'exported_at': DateTime.now().toIso8601String(),
      'counts': counts,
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
    await _markBackupDone();
  }

  // ---------- IMPORT ----------
  static Future<File?> _pickFile() async {
    try {
      final result = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
      if (result != null && result.path != null) {
        return File(result.path!);
      }
    } catch (e) {
      print('pickFile failed: $e');
    }
    return null;
  }

  static Future<Map<String, dynamic>> readBackupFile() async {
    final file = await _pickFile();
    if (file == null) throw 'No file selected';
    final content = await file.readAsString();
    final Map<String, dynamic> json = jsonDecode(content);
    if (json['app'] != 'StudyBuddy') throw 'Not a StudyBuddy backup file';
    if (json['data'] == null) throw 'Backup file is corrupted';
    return json;
  }

  static Future<Map<String, dynamic>> previewBackup(File file) async {
    final content = await file.readAsString();
    return jsonDecode(content);
  }

  static Future<int> importFromFile() async {
    final file = await _pickFile();
    if (file == null) return -1;
    
    final content = await file.readAsString();
    final Map<String, dynamic> json = jsonDecode(content);
    
    if (json['app'] != 'StudyBuddy') throw 'Not a StudyBuddy backup file';
    final data = json['data'] as Map<String, dynamic>?;
    if (data == null) throw 'Backup file is corrupted';

    final db = await DB.db;
    int totalRestored = 0;
    
    await db.transaction((txn) async {
      // Wipe all tables
      for (final t in _tables) {
        try { await txn.delete(t); } catch (_) {}
      }
      
      // Insert everything from backup
      for (final t in _tables) {
        final rows = data[t] as List?;
        if (rows == null) continue;
        for (final row in rows) {
          try {
            await txn.insert(t, Map<String, dynamic>.from(row));
            totalRestored++;
          } catch (_) {}
        }
      }
    });
    
    await _markBackupDone();
    return totalRestored;
  }

  // ---------- BACKUP TRACKING ----------
  static const _lastBackupKey = 'last_backup_date';

  static Future<void> _markBackupDone() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_lastBackupKey, DateTime.now().toIso8601String());
  }

  static Future<String> getLastBackupStatus() async {
    final sp = await SharedPreferences.getInstance();
    final dateStr = sp.getString(_lastBackupKey);
    if (dateStr == null) return 'Never backed up';
    final date = DateTime.parse(dateStr);
    final days = DateTime.now().difference(date).inDays;
    if (days == 0) return 'Last backup: Today';
    if (days == 1) return 'Last backup: Yesterday';
    return 'Last backup: $days days ago';
  }

  static Future<bool> shouldRemindBackup() async {
    final sp = await SharedPreferences.getInstance();
    final dateStr = sp.getString(_lastBackupKey);
    if (dateStr == null) return true;
    final days = DateTime.now().difference(DateTime.parse(dateStr)).inDays;
    return days >= 7;
  }
}
