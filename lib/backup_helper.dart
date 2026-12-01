import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'db.dart';

class BackupHelper {
  static const List<String> _tables = [
    'todos', 'completions', 'skips', 'overrides', 'quotes', 'quote_history',
    'notes', 'folders', 'files', 'mocks', 'math_sessions', 'math_session_details',
    'exams', 'exam_stages', 'watch_items', 'credentials', 'transactions', 'budgets',
    'habits', 'habit_logs', 'diary', 'skills', 'skill_logs', 'workout_plans',
    'workout_logs', 'weight_logs', 'water_logs', 'unlocked_skills',
    'user_profile', 'daily_log', 'focus_sessions', 'courses',
  ];

  static Future<Map<String, dynamic>> exportAll() async {
    final db = await DB.db;
    final data = <String, dynamic>{};
    for (final t in _tables) {
      try { data[t] = await db.query(t); } catch (_) { data[t] = []; }
    }
    return {'app': 'StudyBuddy', 'version': 3, 'exported_at': DateTime.now().toIso8601String(), 'data': data};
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

  static Future<File?> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
      if (result != null && result.files.isNotEmpty && result.files.single.path != null) {
        return File(result.files.single.path!);
      }
    } catch (e) { print('pickFile failed: $e'); }
    return null;
  }

  static Future<int> importFromFile() async {
    final file = await _pickFile();
    if (file == null) return -1;
    final content = await file.readAsString();
    final Map<String, dynamic> json = jsonDecode(content);
    if (json['app'] != 'StudyBuddy') throw 'Not a StudyBuddy backup';
    final data = json['data'] as Map<String, dynamic>?;
    if (data == null) throw 'Backup file is corrupted';

    final db = await DB.db;
    int totalRestored = 0;
    await db.transaction((txn) async {
      for (final t in _tables) { try { await txn.delete(t); } catch (_) {} }
      for (final t in _tables) {
        final rows = data[t] as List?;
        if (rows == null) continue;
        for (final row in rows) {
          try { await txn.insert(t, Map<String, dynamic>.from(row)); totalRestored++; } catch (_) {}
        }
      }
    });
    await _markBackupDone();
    return totalRestored;
  }

  static const _lastBackupKey = 'last_backup_date';
  static Future<void> _markBackupDone() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_lastBackupKey, DateTime.now().toIso8601String());
  }

  static Future<String> getLastBackupStatus() async {
    final sp = await SharedPreferences.getInstance();
    final dateStr = sp.getString(_lastBackupKey);
    if (dateStr == null) return 'Never backed up';
    final days = DateTime.now().difference(DateTime.parse(dateStr)).inDays;
    if (days == 0) return 'Last backup: Today';
    if (days == 1) return 'Last backup: Yesterday';
    return 'Last backup: $days days ago';
  }

  static Future<bool> shouldRemindBackup() async {
    final sp = await SharedPreferences.getInstance();
    final dateStr = sp.getString(_lastBackupKey);
    if (dateStr == null) return true;
    return DateTime.now().difference(DateTime.parse(dateStr)).inDays >= 7;
  }
}
