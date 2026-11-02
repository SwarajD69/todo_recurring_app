import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'main.dart';

class BackupHelper {
  static const _tables = [
    'todos', 'completions', 'skips', 'overrides',
    'quotes', 'quote_history',
    'notes', 'folders', 'files',
    'mocks', 'exams', 'exam_stages',
    'watch_items', 'credentials', 'daily_log',
  ];

  static Future<Map<String, dynamic>> exportAll() async {
    final db = await DB.db;
    final data = <String, dynamic>{};
    for (final t in _tables) {
      try {
        data[t] = await db.query(t);
      } catch (_) {
        data[t] = [];
      }
    }
    return {
      'app': 'StudyBuddy',
      'version': 9,
      'exported_at': DateTime.now().toIso8601String(),
      'data': data,
    };
  }

  static Future<File> writeToFile() async {
    final json = await exportAll();
    final str = const JsonEncoder.withIndent('  ').convert(json);
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/studybuddy_backup_${DateTime.now().millisecondsSinceEpoch}.json',
    );
    await file.writeAsString(str);
    return file;
  }

  static Future<void> shareBackup() async {
    final file = await writeToFile();
    await Share.shareXFiles([XFile(file.path)], text: 'StudyBuddy backup');
  }

  static Future<bool> importFromFile() async {
    final res = await FilePicker.pickFile();
    if (res == null || res.path == null) return false;
    final content = await File(res.path!).readAsString();
    final Map<String, dynamic> json = jsonDecode(content);
    final data = json['data'] as Map<String, dynamic>?;
    if (data == null) throw 'Invalid backup file';

    final db = await DB.db;
    await db.transaction((txn) async {
      for (final t in _tables) {
        try {
          await txn.delete(t);
        } catch (_) {}
      }
      for (final t in _tables) {
        final rows = data[t] as List?;
        if (rows == null) continue;
        for (final row in rows) {
          try {
            await txn.insert(t, Map<String, dynamic>.from(row));
          } catch (_) {}
        }
      }
    });
    return true;
  }
}
