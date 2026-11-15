import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';
import '../workout_helper.dart';
import 'workout_plan_editor.dart';
import 'workout_history_page.dart';
import 'exercise_progress_page.dart';

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});
  @override State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  List<Map<String, dynamic>> _todayPlan = [];
  List<Map<String, dynamic>> _todayLogs = [];
  Map<String, dynamic>? _profile;
  Map<String, dynamic> _stats = {};
  Map<String, dynamic> _streakInfo = {};
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final today = DateTime.now().weekday;
      _todayPlan = await DB.getPlanForDay(today);
      final logs = await DB.getWorkoutLogs();
      _todayLogs = logs.where((l) => (l['date'] as String).startsWith(fmtDate(DateTime.now()))).toList();
      _profile = await DB.getProfile();
      _stats = await DB.getWorkoutStats();
      _streakInfo = await DB.getStreakInfo();
    } catch (e) { print('Load error: ' + e.toString()); }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _editProfile() async {
    final p = _profile ?? {};
    final w = TextEditingController(text: '${p['weight'] ?? 68}');
    final bf = TextEditingController(text: '${p['body_fat'] ?? 25}');
    final goal = TextEditingController(text: '${p['goal'] ?? 'Fat Loss (Cut)'}');

    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Edit Profile'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: w, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: bf, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Body Fat (%)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: goal, decoration: const InputDecoration(labelText: 'Goal', border: OutlineInputBorder())),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
      ],
    ));

    if (ok == true) {
      await DB.updateUserProfile({
        'weight': double.tryParse(w.text) ?? 68.0,
        'body_fat': double.tryParse(bf.text) ?? 25.0,
        'goal': goal.text.trim().isEmpty ? 'Fat Loss' : goal.text.trim(),
      });
      await _load();
    }
  }

  Future<void> _log(String name) async {
    final typeEnum = WorkoutHelper.getType(name);
    final typeStr = typeEnum.toString().split('.').last;
    final lastLog = await DB.getLastLogForExercise(name);
    if (!mounted) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, 
      builder: (_) => LogSheet(exercise: name, type: typeStr, lastLog: lastLog),
    );
    if (result != null) {
      final oldPR = await DB.getPersonalRecord(name, typeStr);
      await DB.insertWorkoutLog(name, result['weight'], result['reps'], result['sets'], distance: result['distance'], duration: result['duration']);
      
      // XP Calculation
      int xpGained = 0;
      if (typeStr == 'weight') {
        xpGained = (((result['weight'] ?? 0) * (result['reps'] ?? 0) * (result['sets'] ?? 0)) / 10).toInt();
      } else if (typeStr == 'bodyweight') {
        xpGained = (result['reps'] ?? 0) * (result['sets'] ?? 0) * 2;
      } else if (typeStr == 'cardio') {
        xpGained = ((result['distance'] ?? 0) * 10).toInt() + ((result['duration'] ?? 0) * 2);
      }
      if (xpGained > 0) {
        await DB.addXpAndPoints(xpGained, xpGained ~/ 2);
      }
      
      double newVal = 0;
      if (typeStr == 'weight') newVal = result['weight'] ?? 0;
      else if (typeStr == 'bodyweight') newVal = (result['reps'] ?? 0).toDouble();
      else if (typeStr == 'cardio') newVal = result['distance'] ?? 0;
      else if (typeStr == 'time') newVal = (result['duration'] ?? 0).toDouble();

      if (newVal > oldPR && mounted) {
        HapticFeedback.heavyImpact();
        showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text('🏆 NEW PERSONAL RECORD!'),
          content: Text('Old record: $oldPR\nNew record: $newVal'),
          actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Awesome'))],
        ));
      }
      _load();
    }
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    final rank = _profile?['rank'] ?? 'E';
    final xp = _profile?['xp'] ?? 0;
    final w = _profile?['weight'] ?? 0;
    final bf = _profile?['body_fat'] ?? 0;
    final goal = _profile?['goal'] ?? 'Not set';
    final streak = (_streakInfo['streak'] as int?) ?? 0;
    final gap = (_streakInfo['gapDays'] as int?) ?? -1;
    final lastDate = _streakInfo['lastDate'] as String?;

    return _loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('Workout', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24)),
        Row(children: [
          IconButton(icon: const Icon(Icons.timer), tooltip: 'Rest Timer', onPressed: () => showModalBottomSheet(context: context, builder: (_) => const RestTimerSheet())),
          IconButton(icon: const Icon(Icons.history), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutHistoryPage())).then((_) => _load())),
          IconButton(icon: const Icon(Icons.edit_calendar), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutPlanEditor())).then((_) => _load())),
        ]),
      ]),
      const SizedBox(height: 12),
      
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [c.colorScheme.primary, c.colorScheme.secondary], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: c.colorScheme.primary.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.white24,
                  child: Text(rank, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('HUNTER STATUS', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                      Text('$w kg · $bf% BF', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                    ],
                  ),
                ),
                IconButton(icon: const Icon(Icons.edit, color: Colors.white), onPressed: _editProfile),
              ],
            ),
            const SizedBox(height: 16),
            // XP Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (xp % 500) / 500, // Simple cycle for UI purposes
                minHeight: 8,
                backgroundColor: Colors.black26,
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Rank $rank', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                Text('$xp XP', style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            )
          ],
        ),
      ),
      const SizedBox(height: 12),
      
      Row(children: [
        Expanded(child: _stat('${_stats['totalSessions']}', 'Total\nSessions', Icons.fitness_center, Colors.blue)),
        const SizedBox(width: 8),
        Expanded(child: _stat('${_stats['monthSessions']}', 'This\nMonth', Icons.calendar_month, Colors.purple)),
        const SizedBox(width: 8),
        Expanded(child: _stat('${(_stats['totalVolume'] as double).toInt()}', 'kg\nVolume', Icons.trending_up, Colors.green)),
      ]),
      const SizedBox(height: 12),
      
      Card(
        color: streak == 0 ? Colors.grey.withOpacity(0.1) : (gap > 1 ? Colors.red.withOpacity(0.1) : Colors.orange.withOpacity(0.15)),
        child: ListTile(
          leading: Icon(Icons.local_fire_department, color: streak == 0 ? Colors.grey : (gap > 1 ? Colors.red : Colors.orange), size: 36),
          title: Text(
            streak == 0 ? 'No Streak' : (gap > 1 ? '🔥 $streak Day Streak (Paused)' : '🔥 $streak Day Streak'),
            style: TextStyle(fontWeight: FontWeight.bold, color: streak == 0 ? Colors.grey : (gap > 1 ? Colors.red : Colors.orange)),
          ),
          subtitle: Text(
            streak == 0 ? 'Log a workout to start'
            : gap == 0 ? 'You worked out today!'
            : gap == 1 ? 'Active yesterday. Log today to keep the streak!'
            : '⚠️ $gap days since last workout ($lastDate). Start fresh today!',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ),
      const SizedBox(height: 24),
      
      Row(children: [
        const Icon(Icons.calendar_today, size: 18),
        const SizedBox(width: 8),
        Text(DateFormat('EEEE, d MMM').format(DateTime.now()), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ]),
      const SizedBox(height: 8),

      if (_todayPlan.isEmpty)
        Container(
          padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            const Text('Rest Day', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutPlanEditor())).then((_) => _load()), icon: const Icon(Icons.add), label: const Text('Plan Workout')),
          ]),
        )
      else
        ..._todayPlan.map((p) {
          final name = (p['exercise'] as String?) ?? 'Unknown';
          final logged = _todayLogs.where((l) => l['exercise'] == name).toList();
          final isDone = logged.isNotEmpty;
          final typeEnum = WorkoutHelper.getType(name);
          final typeStr = typeEnum.toString().split('.').last;
          
          String sub = 'Tap to log';
          if (isDone) {
            final l = logged.first;
            final wt = (l['weight'] as num? ?? 0).toDouble();
            final r = (l['reps'] as int? ?? 0);
            final s = (l['sets'] as int? ?? 0);
            final d = (l['distance'] as num? ?? 0).toDouble();
            final t = (l['duration'] as int? ?? 0);
            
            if (typeEnum == ExerciseType.weight) sub = wt > 0 ? '$s sets × $r reps @ ${wt}kg' : '$s sets × $r reps (⚠️ no weight)';
            else if (typeEnum == ExerciseType.bodyweight) sub = '$s sets × $r reps';
            else if (typeEnum == ExerciseType.time) sub = '$t seconds';
            else if (typeEnum == ExerciseType.cardio) sub = '${d}km in ${t}mins';
          }

          return FutureBuilder<double>(
            future: DB.getPersonalRecord(name, typeStr),
            builder: (context, snap) {
              final pr = snap.data ?? 0;
              String prText = '';
              if (pr > 0) {
                final unit = typeEnum == ExerciseType.weight ? 'kg' : typeEnum == ExerciseType.cardio ? 'km' : typeEnum == ExerciseType.time ? 's' : 'reps';
                prText = '🏆 PR: ${pr % 1 == 0 ? pr.toInt() : pr}$unit';
              }
              
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: isDone ? Colors.green.withOpacity(0.1) : null,
                shape: RoundedRectangleBorder(side: BorderSide(color: isDone ? Colors.green : c.colorScheme.outlineVariant), borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: isDone ? Colors.green : c.colorScheme.primary.withOpacity(0.1), child: Icon(isDone ? Icons.check : Icons.fitness_center, color: isDone ? Colors.white : c.colorScheme.primary)),
                  title: Text(name, style: TextStyle(fontWeight: FontWeight.bold, decoration: isDone ? TextDecoration.lineThrough : null)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sub, style: TextStyle(color: isDone ? Colors.green[700] : null)),
                    if (prText.isNotEmpty) Text(prText, style: const TextStyle(fontSize: 11, color: Colors.amber, fontWeight: FontWeight.bold)),
                  ]),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      icon: const Icon(Icons.show_chart, size: 22, color: Colors.blue),
                      tooltip: 'View Progress',
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ExerciseProgressPage(exercise: name))),
                    ),
                    isDone ? const SizedBox() : const Icon(Icons.play_arrow),
                  ]),
                  onTap: isDone ? null : () => _log(name),
                ),
              );
            },
          );
        }),
    ]);
  }

  Widget _stat(String v, String l, IconData i, Color col) => Card(
    color: col.withOpacity(0.1),
    child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Icon(i, color: col, size: 24), const SizedBox(height: 8),
      Text(v, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: col)),
      Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: Colors.grey)),
    ])),
  );
}

class LogSheet extends StatefulWidget {
  final String exercise; final String type; final Map<String, dynamic>? lastLog;
  const LogSheet({super.key, required this.exercise, required this.type, this.lastLog});
  @override State<LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<LogSheet> {
  late TextEditingController _w, _r, _s, _d, _t;
  bool _warn = false;

  @override void initState() {
    super.initState();
    final l = widget.lastLog;
    _w = TextEditingController(text: l != null ? '${l['weight']}' : '20');
    _r = TextEditingController(text: l != null ? '${l['reps']}' : '10');
    _s = TextEditingController(text: l != null ? '${l['sets']}' : '3');
    _d = TextEditingController(text: l != null ? '${l['distance']}' : '5');
    _t = TextEditingController(text: l != null ? '${l['duration']}' : '30');
    _w.addListener(_check); _r.addListener(_check);
  }

  void _check() {
    if (widget.lastLog == null) return;
    setState(() {
      if (widget.type == 'weight') _warn = (double.tryParse(_w.text) ?? 0) < ((widget.lastLog!['weight'] as num?)?.toDouble() ?? 0);
      else if (widget.type == 'bodyweight') _warn = (int.tryParse(_r.text) ?? 0) < ((widget.lastLog!['reps'] as int?) ?? 0);
    });
  }

  @override void dispose() { _w.dispose(); _r.dispose(); _s.dispose(); _d.dispose(); _t.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.exercise, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        if (_warn) Container(padding: const EdgeInsets.all(8), margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: Colors.orange.withOpacity(0.2), borderRadius: BorderRadius.circular(8)), child: const Text('Warning: Lower than last time!', style: TextStyle(color: Colors.orange, fontSize: 12))),
        
        if (widget.type == 'weight') Row(children: [_in(_w, 'Weight (kg)'), const SizedBox(width: 8), _in(_r, 'Reps'), const SizedBox(width: 8), _in(_s, 'Sets')])
        else if (widget.type == 'bodyweight') Row(children: [_in(_r, 'Reps'), const SizedBox(width: 8), _in(_s, 'Sets')])
        else if (widget.type == 'time') _in(_t, 'Time (Seconds)')
        else if (widget.type == 'cardio') Row(children: [_in(_d, 'Distance (km)'), const SizedBox(width: 8), _in(_t, 'Time (Mins)')]),

        const SizedBox(height: 20),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () {
          Navigator.pop(context, {
            'weight': widget.type == 'weight' ? double.tryParse(_w.text) : null,
            'reps': (widget.type == 'weight' || widget.type == 'bodyweight') ? int.tryParse(_r.text) : null,
            'sets': (widget.type == 'weight' || widget.type == 'bodyweight') ? int.tryParse(_s.text) : null,
            'distance': widget.type == 'cardio' ? double.tryParse(_d.text) : null,
            'duration': (widget.type == 'time' || widget.type == 'cardio') ? int.tryParse(_t.text) : null,
          });
        }, child: const Text('Save Log')),
      ]),
    );
  }
  Widget _in(TextEditingController c, String l) => Expanded(child: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: l, border: const OutlineInputBorder())));
}

class RestTimerSheet extends StatefulWidget {
  const RestTimerSheet({super.key});
  @override State<RestTimerSheet> createState() => _RestTimerSheetState();
}

class _RestTimerSheetState extends State<RestTimerSheet> {
  int _seconds = 60;
  bool _isRunning = false;
  Timer? _timer;

  @override void dispose() { _timer?.cancel(); super.dispose(); }

  void _toggle() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_seconds > 0) {
          setState(() => _seconds--);
        } else {
          t.cancel();
          setState(() => _isRunning = false);
          Navigator.pop(context);
        }
      });
    }
  }

  @override Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('REST TIMER', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 2)),
        const SizedBox(height: 24),
        Text('$_seconds s', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.bold)),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [30, 60, 90, 120].map((s) => OutlinedButton(
          onPressed: () { _timer?.cancel(); setState(() { _seconds = s; _isRunning = false; }); },
          child: Text('${s}s'),
        )).toList()),
        const SizedBox(height: 32),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _isRunning ? Colors.red : Colors.green, minimumSize: const Size(200, 50)),
          onPressed: _toggle,
          icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
          label: Text(_isRunning ? 'STOP' : 'START', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        )
      ]),
    );
  }
}
