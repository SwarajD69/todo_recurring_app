import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';
import 'workout_plan_editor.dart';
import 'workout_history_page.dart';

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});
  @override State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  List<Map<String, dynamic>> _todayPlan = [];
  List<Map<String, dynamic>> _todayLogs = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final today = DateTime.now().weekday;
      _todayPlan = await DB.getPlanForDay(today);
      final logs = await DB.getWorkoutLogs();
      _todayLogs = logs.where((l) => l['date'] == fmtDate(DateTime.now())).toList();
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _logExercise(String exerciseName) async {
    final lastLog = await DB.getLastLogForExercise(exerciseName);
    if (!mounted) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true,
      builder: (_) => LogWorkoutSheet(exercise: exerciseName, lastLog: lastLog),
    );
    if (result != null) {
      await DB.insertWorkoutLog(exerciseName, result['weight'], result['reps'], result['sets']);
      _load();
    }
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    final todayName = DateFormat('EEEE').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text('Today: $todayName'),
        actions: [
          IconButton(
            icon: const Icon(Icons.timer), tooltip: 'Rest Timer', 
            onPressed: () => showModalBottomSheet(context: context, builder: (_) => const RestTimerSheet())
          ),
          IconButton(
            icon: const Icon(Icons.edit_calendar), tooltip: 'Edit Weekly Plan', 
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutPlanEditor())).then((_) => _load())
          ),
          IconButton(
            icon: const Icon(Icons.history), tooltip: 'History', 
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutHistoryPage())).then((_) => _load())
          ),
        ],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _todayPlan.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.event_busy, size: 60, color: Colors.grey), const SizedBox(height: 16),
              const Text('Rest Day', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)), const SizedBox(height: 8),
              const Text('No exercises planned for today.', style: TextStyle(color: Colors.grey)), const SizedBox(height: 24),
              OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutPlanEditor())).then((_) => _load()), icon: const Icon(Icons.add), label: const Text('Plan Workout')),
            ])))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _todayPlan.length,
              itemBuilder: (_, i) {
                final plan = _todayPlan[i];
                final exerciseName = plan['exercise'] as String;
                final logged = _todayLogs.where((l) => l['exercise'] == exerciseName).toList();
                final isDone = logged.isNotEmpty;
                
                String subtitle = 'Tap to log';
                if (isDone) {
                  final log = logged.first;
                  subtitle = '${log['sets']} sets × ${log['reps']} reps @ ${log['weight']}kg';
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: isDone ? Colors.green.withOpacity(0.1) : null,
                  shape: RoundedRectangleBorder(side: BorderSide(color: isDone ? Colors.green : c.colorScheme.outlineVariant), borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: isDone ? Colors.green : c.colorScheme.primary.withOpacity(0.1), child: Icon(isDone ? Icons.check : Icons.fitness_center, color: isDone ? Colors.white : c.colorScheme.primary)),
                    title: Text(exerciseName, style: TextStyle(fontWeight: FontWeight.bold, decoration: isDone ? TextDecoration.lineThrough : null)),
                    subtitle: Text(subtitle),
                    trailing: isDone ? null : const Icon(Icons.play_arrow),
                    onTap: isDone ? null : () => _logExercise(exerciseName),
                  ),
                );
              },
            ),
    );
  }
}

class LogWorkoutSheet extends StatefulWidget {
  final String exercise; final Map<String, dynamic>? lastLog;
  const LogWorkoutSheet({super.key, required this.exercise, this.lastLog});
  @override State<LogWorkoutSheet> createState() => _LogWorkoutSheetState();
}

class _LogWorkoutSheetState extends State<LogWorkoutSheet> {
  late TextEditingController _weight, _reps, _sets;

  @override void initState() {
    super.initState();
    if (widget.lastLog != null) {
      _weight = TextEditingController(text: '${widget.lastLog!['weight']}');
      _reps = TextEditingController(text: '${widget.lastLog!['reps']}');
      _sets = TextEditingController(text: '${widget.lastLog!['sets']}');
    } else {
      _weight = TextEditingController(text: '20');
      _reps = TextEditingController(text: '10');
      _sets = TextEditingController(text: '3');
    }
  }

  @override Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.exercise, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        if (widget.lastLog != null)
          Text('🏆 Last time: ${widget.lastLog!['weight']}kg × ${widget.lastLog!['reps']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))
        else
          const Text('⭐ First time logging this!', textAlign: TextAlign.center, style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: TextField(controller: _weight, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg)', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _reps, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Reps', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sets', border: OutlineInputBorder()))),
        ]),
        const SizedBox(height: 24),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () {
          Navigator.pop(context, {'weight': double.tryParse(_weight.text) ?? 0, 'reps': int.tryParse(_reps.text) ?? 0, 'sets': int.tryParse(_sets.text) ?? 0});
        }, child: const Text('Save Log')),
      ]),
    );
  }
}

class RestTimerSheet extends StatefulWidget {
  const RestTimerSheet({super.key});
  @override State<RestTimerSheet> createState() => _RestTimerSheetState();
}

class _RestTimerSheetState extends State<RestTimerSheet> {
  int _seconds = 60; bool _isRunning = false; Timer? _timer;

  @override void dispose() { _timer?.cancel(); super.dispose(); }

  void _toggle() {
    if (_isRunning) { _timer?.cancel(); setState(() => _isRunning = false); }
    else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_seconds > 0) setState(() => _seconds--);
        else { t.cancel(); setState(() => _isRunning = false); Navigator.pop(context); }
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
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [30, 60, 90, 120].map((s) => OutlinedButton(onPressed: () { _timer?.cancel(); setState(() { _seconds = s; _isRunning = false; }); }, child: Text('${s}s'))).toList()),
        const SizedBox(height: 32),
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _isRunning ? Colors.red : Colors.green, minimumSize: const Size(200, 50)), onPressed: _toggle, icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow), label: Text(_isRunning ? 'STOP' : 'START', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      ]),
    );
  }
}
