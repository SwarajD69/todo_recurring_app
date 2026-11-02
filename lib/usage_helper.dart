import 'package:shared_preferences/shared_preferences.dart';

class UsageHelper {
  static const _keyFirst = 'first_install_date';
  static const _keyLast = 'last_open_date';
  static const _keyStreak = 'usage_streak';

  static String _todayStr() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static Future<void> recordOpen() async {
    final sp = await SharedPreferences.getInstance();
    final today = _todayStr();
    if (sp.getString(_keyFirst) == null) {
      await sp.setString(_keyFirst, today);
    }
    final last = sp.getString(_keyLast);
    int streak = sp.getInt(_keyStreak) ?? 1;
    if (last == null) {
      streak = 1;
    } else if (last != today) {
      final diff = DateTime.parse(today).difference(DateTime.parse(last)).inDays;
      streak = diff == 1 ? streak + 1 : 1;
    }
    await sp.setString(_keyLast, today);
    await sp.setInt(_keyStreak, streak);
  }

  static Future<int> dayCount() async {
    final sp = await SharedPreferences.getInstance();
    final first = sp.getString(_keyFirst);
    if (first == null) return 1;
    final f = DateTime.parse(first);
    final t = DateTime.now();
    final diff = DateTime(t.year, t.month, t.day).difference(DateTime(f.year, f.month, f.day)).inDays;
    return diff + 1;
  }

  static Future<int> streak() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getInt(_keyStreak) ?? 1;
  }
}
