import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/intl.dart';
import 'db.dart';
import 'models.dart';

class NotificationHelper {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static DateTime? _lastSync;

  static const _taskDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'tasks_channel', 'Task reminders',
      channelDescription: 'Reminders for tasks with due time',
      importance: Importance.high, priority: Priority.high,
    ),
  );

  static const _mathDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'math_channel', 'Daily math goal',
      channelDescription: 'Evening nudge to finish Speed Math',
      importance: Importance.defaultImportance, priority: Priority.defaultPriority,
    ),
  );

  static const _examDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'exams_channel', 'Exam countdown',
      channelDescription: 'Days remaining until exams',
      importance: Importance.high, priority: Priority.high,
    ),
  );

  static Future<void> init() async {
    if (_ready) return;
    tz.initializeTimeZones();
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
    } catch (e) {
      debugPrint('Timezone error: $e');
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);
    await _plugin.initialize(settings: settings);
    _ready = true;
  }

  static Future<void> requestPermissions() async {
    await init();
    final a = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (a == null) return;
    try { await a.requestNotificationsPermission(); } catch (_) {}
    try {
      final can = await a.canScheduleExactNotifications() ?? false;
      if (!can) await a.requestExactAlarmsPermission();
    } catch (_) {}
  }

  static Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required NotificationDetails details,
    DateTimeComponents? repeat,
  }) async {
    if (when.isBefore(tz.TZDateTime.now(tz.local))) return;
    try {
      await _plugin.zonedSchedule(
        id: id, title: title, body: body, scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: repeat,
      );
    } catch (e) {
      debugPrint('Schedule $id failed: $e');
    }
  }

  static Future<void> syncAll({bool force = false}) async {
    await init();
    final now = DateTime.now();
    if (!force && _lastSync != null && now.difference(_lastSync!).inSeconds < 30) return;
    _lastSync = now;
    try {
      await _syncTasks();
      await _syncMath();
      await _syncHabits();
      await _syncWorkout();
      await _syncExams();
    } catch (e) {
      debugPrint('syncAll error: $e');
    }
  }

  // ---------- TASKS ----------
  static Future<void> _syncTasks() async {
    final todos = await DB.allTodosWithDueTime();
    for (final t in todos) {
      for (var slot = 0; slot <= 7; slot++) {
        await _plugin.cancel(id: 100000 + t.id! * 10 + slot);
      }
    }
    final now = tz.TZDateTime.now(tz.local);
    for (final t in todos) {
      if (t.dueTime == null || t.id == null) continue;
      final parts = t.dueTime!.split(':');
      final h = int.parse(parts[0]);
      final m = int.parse(parts[1]);
      final start = DateTime.parse(t.date);

      if (t.recurrence == 'once') {
        final day = DateTime(start.year, start.month, start.day, h, m);
        if (day.isBefore(DateTime.now())) continue;
        await _schedule(id: 100000 + t.id! * 10 + 7, title: t.title,
          body: t.description ?? 'Scheduled task',
          when: tz.TZDateTime.from(day, tz.local), details: _taskDetails);
      } else if (t.recurrence == 'daily') {
        var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
        if (next.isBefore(now)) next = next.add(const Duration(days: 1));
        await _schedule(id: 100000 + t.id! * 10 + 7, title: t.title,
          body: t.description ?? 'Daily task',
          when: next, details: _taskDetails, repeat: DateTimeComponents.time);
      } else if (t.recurrence == 'weekly') {
        for (final wd in t.weekdays) {
          var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
          while (next.weekday != wd || next.isBefore(now)) {
            next = next.add(const Duration(days: 1));
          }
          await _schedule(id: 100000 + t.id! * 10 + (wd - 1), title: t.title,
            body: t.description ?? 'Weekly task',
            when: next, details: _taskDetails,
            repeat: DateTimeComponents.dayOfWeekAndTime);
        }
      }
    }
  }

  // ---------- MATH ----------
  static Future<void> _syncMath() async {
    await _plugin.cancel(id: 900001);
    final done = (await DB.todayCompletedTopics()).length;
    if (done >= 15) return;
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, 20, 0);
    if (next.isBefore(now)) return;
    await _schedule(id: 900001, title: 'Speed Math — $done/15 done',
      body: '${15 - done} topics left.', when: next, details: _mathDetails);
  }

  // ---------- HABITS ----------
  static Future<void> _syncHabits() async {
    await _plugin.cancel(id: 700001);
    final habits = await DB.getHabits();
    if (habits.isEmpty) return;
    final logs = await DB.getHabitLogs(DateFormat('yyyy-MM').format(DateTime.now()));
    final today = DateTime.now();
    final todayStr = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final done = habits.where((h) => logs.contains('${h['id']}_$todayStr')).length;
    if (done >= habits.length) return;
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, 21, 0);
    if (next.isBefore(now)) return;
    await _schedule(id: 700001, title: 'Habit Check-in',
      body: '${habits.length - done} habits remaining today.',
      when: next, details: _mathDetails);
  }

  // ---------- WORKOUT ----------
  static Future<void> _syncWorkout() async {
    await _plugin.cancel(id: 600001);
    final today = DateTime.now().weekday;
    final plans = await DB.getPlanForDay(today);
    if (plans.isEmpty) return;
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(tz.local, now.year, now.month, now.day, 18, 0);
    if (next.isBefore(now)) return;
    await _schedule(id: 600001, title: 'Time to Train',
      body: '${plans.length} exercises planned today.',
      when: next, details: _taskDetails);
  }

  // ---------- EXAMS ----------
  static Future<void> _syncExams() async {
    final exams = await DB.upcomingExams(60);
    for (final e in exams) {
      for (var d = 0; d < 7; d++) {
        await _plugin.cancel(id: 800000 + (e['id'] as int) * 10 + d);
      }
    }
    for (final e in exams) {
      final id = e['id'] as int;
      final name = e['name'] as String;
      final date = DateTime.parse(e['exam_date'] as String);
      final today = DateTime.now();
      final todayOnly = DateTime(today.year, today.month, today.day);
      final daysLeft = DateTime(date.year, date.month, date.day).difference(todayOnly).inDays;
      if (daysLeft < 0) continue;
      for (var d = 0; d < 7; d++) {
        final notifyDay = todayOnly.add(Duration(days: d));
        final remaining = daysLeft - d;
        if (remaining < 0) break;
        final when = tz.TZDateTime(tz.local, notifyDay.year, notifyDay.month, notifyDay.day, 9, 0);
        if (when.isBefore(tz.TZDateTime.now(tz.local))) continue;
        await _schedule(id: 800000 + id * 10 + d,
          title: remaining == 0 ? '🎯 $name — TODAY' : '📅 $name — $remaining day${remaining == 1 ? "" : "s"} left',
          body: 'Exam date: ${e['exam_date']}',
          when: when, details: _examDetails);
      }
    }
  }

  // ---------- CANCEL ALL ----------
  static Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }
}
