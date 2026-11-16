import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';
import '../workout_helper.dart';
import 'workout_plan_editor.dart';
import 'workout_history_page.dart';
import 'workout_journey_page.dart';

const Color sysBlue = Color(0xFF0F172A);
const Color sysCyan = Color(0xFF00E5FF);
const Color sysText = Color(0xFFE2E8F0);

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
  int _restDays = 0;
  bool _loading = true;

  // Rest Timer Variables
  Timer? _restTimer;
  int _restSeconds = 0;
  bool _showRestTimer = false;

  @override void initState() { super.initState(); _load(); }
  @override void dispose() { _restTimer?.cancel(); super.dispose(); }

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
      _restDays = await DB.getRestDays();
    } catch (e) { print('Workout load error: ' + e.toString()); }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _log(String name, String type) async {
    final lastLog = await DB.getLastLogForExercise(name);
    if (!mounted) return;
    
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, backgroundColor: sysBlue,
      builder: (_) => LogSheet(exercise: name, type: type, lastLog: lastLog),
    );
    
    if (result != null) {
      final oldPR = await DB.getPersonalRecord(name, type);
      
      // Compare with last time
      double lastVal = 0;
      if (lastLog != null) {
        if (type == 'weight') lastVal = (lastLog['weight'] as num?)?.toDouble() ?? 0;
        else if (type == 'bodyweight') lastVal = (lastLog['reps'] as num?)?.toDouble() ?? 0;
        else if (type == 'cardio') lastVal = (lastLog['distance'] as num?)?.toDouble() ?? 0;
      }

      double newVal = 0;
      if (type == 'weight') newVal = result['weight'] ?? 0;
      else if (type == 'bodyweight') newVal = (result['reps'] ?? 0).toDouble();
      else if (type == 'cardio') newVal = result['distance'] ?? 0;

      // Base XP Calculation (Reduced)
      int baseXp = 0;
      if (type == 'weight') baseXp = (((result['weight'] ?? 0) * (result['reps'] ?? 0) * (result['sets'] ?? 0)) / 100).toInt();
      else if (type == 'bodyweight') baseXp = ((result['reps'] ?? 0) * (result['sets'] ?? 0) / 10).toInt();
      else if (type == 'cardio') baseXp = (((result['distance'] ?? 0) * 5) + ((result['duration'] ?? 0) / 2)).toInt();

      // Apply Multipliers
      int finalXp = baseXp;
      String xpText = '+$finalXp XP';
      
      if (lastLog != null && newVal <= lastVal) {
        if (newVal == lastVal) { finalXp = (baseXp * 0.5).toInt(); xpText = 'Only +$finalXp XP (Same)'; }
        else { finalXp = (baseXp * 0.2).toInt(); xpText = 'Only +$finalXp XP (Lower)'; }
      } else if (lastLog != null && newVal > lastVal) {
        finalXp = (baseXp * 1.5).toInt(); xpText = '🔥 BONUS! +$finalXp XP';
      }

      await DB.insertWorkoutLog(name, result['weight'], result['reps'], result['sets'], distance: result['distance'], duration: result['duration']);
      if (finalXp > 0) await DB.addXpAndPoints(finalXp, finalXp ~/ 2);

      // Check for Skill Unlock
      final totalVol = await DB.getTotalVolumeForExercise(name);
      for (var skill in WorkoutHelper.skillTree) {
        if (skill.requiredExercise == name && totalVol >= skill.requiredReps) {
          final unlocked = await DB.getUnlockedSkills();
          if (!unlocked.contains(skill.name)) {
            await DB.unlockSkill(skill.name);
            if (mounted) _showSkillUnlock(skill.name, skill.description);
          }
        }
      }

      // Show Popups
      if (mounted) {
        if (newVal > oldPR) {
          _showPRPopup(oldPR, newVal, xpText);
        } else if (lastLog != null && newVal <= lastVal) {
          _showWarningPopup(lastVal, newVal, xpText);
        }
      }

      // Start Rest Timer (90 seconds)
      _startRestTimer();
      _load();
    }
  }

  void _startRestTimer() {
    _restTimer?.cancel();
    setState(() { _restSeconds = 90; _showRestTimer = true; });
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_restSeconds > 0) {
        setState(() => _restSeconds--);
      } else {
        t.cancel();
        setState(() => _showRestTimer = false);
      }
    });
  }

  void _showPRPopup(double oldP, double newP, String xpText) {
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: sysBlue, shape: RoundedRectangleBorder(side: const BorderSide(color: Colors.amber, width: 2), borderRadius: BorderRadius.circular(12)),
      title: const Text('🏆 NEW RECORD!', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
      content: Text('Old: $oldP\nNew: $newP\n\n$xpText', style: const TextStyle(color: sysText)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('ACCEPT', style: TextStyle(color: sysCyan)))],
    ));
  }

  void _showWarningPopup(double lastV, double newV, String xpText) {
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: sysBlue, shape: RoundedRectangleBorder(side: const BorderSide(color: Colors.red, width: 2), borderRadius: BorderRadius.circular(12)),
      title: const Text('⚠️ SYSTEM WARNING', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
      content: Text('Lower or equal to last time.\nLast: $lastV\nToday: $newV\n\n$xpText', style: const TextStyle(color: sysText)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('ACKNOWLEDGE', style: TextStyle(color: sysCyan)))],
    ));
  }

  void _showSkillUnlock(String name, String desc) {
    showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: sysBlue, shape: RoundedRectangleBorder(side: const BorderSide(color: sysCyan, width: 2), borderRadius: BorderRadius.circular(12)),
      title: const Text('🔓 SKILL UNLOCKED!', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold)),
      content: Text('You have built the foundation for:\n\n$name\n$desc', style: const TextStyle(color: sysText)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('AWESOME', style: TextStyle(color: Colors.greenAccent)))],
    ));
  }

  @override Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: sysBlue, body: Center(child: CircularProgressIndicator(color: sysCyan)));
    
    final rank = _profile?['rank'] ?? 'E';
    final xp = _profile?['xp'] ?? 0;
    final streak = (_streakInfo['streak'] as int?) ?? 0;
    final gap = (_streakInfo['gapDays'] as int?) ?? -1;

    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0,
        title: const Text('[ SYSTEM : WORKOUT ]', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 16)),
        actions: [
          IconButton(icon: const Icon(Icons.edit_calendar, color: sysCyan), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutPlanEditor())).then((_) => _load())),
          IconButton(icon: const Icon(Icons.show_chart, color: sysCyan), tooltip: 'Rank Journey', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutJourneyPage()))),
          IconButton(icon: const Icon(Icons.calendar_month, color: sysCyan), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WorkoutHistoryPage()))),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hunter Status Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(border: Border.all(color: sysCyan, width: 2), borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: sysCyan.withOpacity(0.2), blurRadius: 10)]),
                child: Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('HUNTER STATUS', style: TextStyle(color: sysText, fontSize: 10, letterSpacing: 2)),
                      Text('$rank-RANK', style: const TextStyle(color: sysCyan, fontSize: 32, fontWeight: FontWeight.bold)),
                    ]),
                  ]),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: _getProgress(xp, rank), backgroundColor: sysCyan.withOpacity(0.2), valueColor: const AlwaysStoppedAnimation(sysCyan), minHeight: 8),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('${_profile?['weight'] ?? 0}kg · ${_profile?['body_fat'] ?? 0}% BF', style: const TextStyle(color: sysText, fontSize: 12)),
                    Text('$xp XP', style: const TextStyle(color: sysCyan, fontSize: 12)),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),



              // Streak & Stats
              Row(children: [
                Expanded(child: _statCard('🔥 $streak Days', 'Streak', gap > 1 ? Colors.red : Colors.orange)),
                const SizedBox(width: 8),
                Expanded(child: _statCard('$_restDays Days', 'Rest Days', Colors.green)),
              ]),
              const SizedBox(height: 24),

              // Daily Quests
              const Text('DAILY QUESTS', style: TextStyle(color: sysText, fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 12)),
              const SizedBox(height: 8),
              
              if (_todayPlan.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: sysCyan.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: sysCyan.withOpacity(0.2))),
                  child: const Center(child: Text('No quests assigned for today.', style: TextStyle(color: sysText))),
                )
              else
                ..._todayPlan.map((p) {
                  final name = (p['exercise'] as String?) ?? 'Unknown';
                  final type = (p['type'] as String?) ?? 'weight';
                  final logged = _todayLogs.where((l) => l['exercise'] == name).toList();
                  final isDone = logged.isNotEmpty;
                  
                  String sub = 'Tap to enter dungeon';
                  if (isDone) {
                    final l = logged.first;
                    if (type == 'weight') sub = '${l['sets']} sets × ${l['reps']} reps @ ${l['weight']}kg';
                    else if (type == 'bodyweight') sub = '${l['sets']} sets × ${l['reps']} reps';
                    else if (type == 'cardio') sub = '${l['distance']} km in ${l['duration']} mins';
                  }

                  return Card(
                    color: isDone ? Colors.green.withOpacity(0.1) : sysCyan.withOpacity(0.05),
                    shape: RoundedRectangleBorder(side: BorderSide(color: isDone ? Colors.green : sysCyan.withOpacity(0.3)), borderRadius: BorderRadius.circular(8)),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(isDone ? Icons.check_circle : Icons.play_circle_fill, color: isDone ? Colors.green : sysCyan),
                      title: Text(name, style: TextStyle(color: isDone ? Colors.green : sysText, fontWeight: FontWeight.bold)),
                      subtitle: Text(sub, style: TextStyle(color: isDone ? Colors.greenAccent : sysCyan.withOpacity(0.6), fontSize: 12)),
                      onTap: isDone ? null : () => _log(name, type),
                    ),
                  );
                }),
            ],
          ),
          
          // FLOATING REST TIMER
          if (_showRestTimer)
            Positioned(
              bottom: 20, left: 20, right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(30), border: Border.all(color: sysCyan, width: 2), boxShadow: [BoxShadow(color: sysCyan.withOpacity(0.5), blurRadius: 15)]),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('RESTING', style: TextStyle(color: sysText, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                  Text('$_restSeconds s', style: const TextStyle(color: sysCyan, fontSize: 24, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close, color: Colors.grey), onPressed: () => setState(() => _showRestTimer = false)),
                ]),
              ),
            ),
        ],
      ),
    );
  }


  double _getProgress(int xp, String rank) {
    int currentMin = 0;
    int nextMax = 100000; // Default to D-Rank requirement

    if (rank == 'D') { currentMin = 100000; nextMax = 10000000; }
    else if (rank == 'C') { currentMin = 10000000; nextMax = 1000000000; }
    else if (rank == 'B') { currentMin = 1000000000; nextMax = 100000000000; }
    else if (rank == 'A') { currentMin = 100000000000; nextMax = 10000000000000; }
    else if (rank == 'S') return 1.0; // Max rank

    if (xp <= currentMin) return 0.0;
    if (xp >= nextMax) return 1.0;
    return (xp - currentMin) / (nextMax - currentMin);
  }

  Widget _statCard(String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withOpacity(0.3))),
      child: Column(children: [
        Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: sysText, fontSize: 10)),
      ]),
    );
  }
}

// Logging Bottom Sheet
class LogSheet extends StatefulWidget {
  final String exercise; final String type; final Map<String, dynamic>? lastLog;
  const LogSheet({super.key, required this.exercise, required this.type, this.lastLog});
  @override State<LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<LogSheet> {
  late TextEditingController _w, _r, _s, _d, _t;

  @override void initState() {
    super.initState();
    final l = widget.lastLog;
    _w = TextEditingController(text: l != null ? '${l['weight']}' : '20');
    _r = TextEditingController(text: l != null ? '${l['reps']}' : '10');
    _s = TextEditingController(text: l != null ? '${l['sets']}' : '3');
    _d = TextEditingController(text: l != null ? '${l['distance']}' : '5');
    _t = TextEditingController(text: l != null ? '${l['duration']}' : '30');
  }

  @override Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 24, 16, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('CLEAR DUNGEON: ${widget.exercise.toUpperCase()}', style: const TextStyle(color: sysCyan, fontSize: 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        
        if (widget.type == 'weight')
          Row(children: [_in(_w, 'Weight'), const SizedBox(width: 8), _in(_r, 'Reps'), const SizedBox(width: 8), _in(_s, 'Sets')])
        else if (widget.type == 'bodyweight')
          Row(children: [_in(_r, 'Reps'), const SizedBox(width: 8), _in(_s, 'Sets')])
        else if (widget.type == 'time')
          _in(_t, 'Seconds')
        else if (widget.type == 'cardio')
          Row(children: [_in(_d, 'Distance (km)'), const SizedBox(width: 8), _in(_t, 'Mins')]),

        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: sysCyan, foregroundColor: sysBlue, minimumSize: const Size.fromHeight(50)),
          onPressed: () {
            Navigator.pop(context, {
              'weight': widget.type == 'weight' ? double.tryParse(_w.text) : null,
              'reps': (widget.type == 'weight' || widget.type == 'bodyweight') ? int.tryParse(_r.text) : null,
              'sets': (widget.type == 'weight' || widget.type == 'bodyweight') ? int.tryParse(_s.text) : null,
              'distance': widget.type == 'cardio' ? double.tryParse(_d.text) : null,
              'duration': (widget.type == 'time' || widget.type == 'cardio') ? int.tryParse(_t.text) : null,
            });
          }, 
          child: const Text('SAVE LOG', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5))
        ),
      ]),
    );
  }
  Widget _in(TextEditingController c, String l) => Expanded(child: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: sysText), decoration: InputDecoration(labelText: l, labelStyle: const TextStyle(color: sysCyan), enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: sysCyan)))));
}
