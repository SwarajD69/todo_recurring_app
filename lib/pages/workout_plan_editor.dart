import 'package:flutter/material.dart';
import '../db.dart';
import '../workout_helper.dart';

class WorkoutPlanEditor extends StatefulWidget {
  const WorkoutPlanEditor({super.key});
  @override State<WorkoutPlanEditor> createState() => _WorkoutPlanEditorState();
}

class _WorkoutPlanEditorState extends State<WorkoutPlanEditor> {
  List<Map<String, dynamic>> _plans = [];
  bool _loading = true;
  final _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try { _plans = await DB.getAllPlans(); } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _add(int dayIndex) async {
    final nameCtrl = TextEditingController();
    String type = 'weight';
    
    final ok = await showDialog<bool>(context: context, builder: (_) => StatefulBuilder(
      builder: (context, setS) => AlertDialog(
        title: Text('Add to ${_days[dayIndex]}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(hintText: 'e.g. Bench Press', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: type,
            decoration: const InputDecoration(labelText: 'Unit / Type', border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'weight', child: Text('Weight & Reps')),
              DropdownMenuItem(value: 'bodyweight', child: Text('Bodyweight (Reps)')),
              DropdownMenuItem(value: 'time', child: Text('Time (Seconds)')),
              DropdownMenuItem(value: 'cardio', child: Text('Cardio (Distance)')),
            ],
            onChanged: (v) => setS(() => type = v!),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
        ],
      ),
    ));

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await DB.addExerciseToPlan(dayIndex + 1, nameCtrl.text.trim(), type);
      _load();
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Weekly Plan')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : ListView.builder(padding: const EdgeInsets.all(12), itemCount: 7, itemBuilder: (_, i) {
            final dayPlans = _plans.where((p) => p['day_of_week'] == i + 1).toList();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ExpansionTile(
                title: Text(_days[i], style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${dayPlans.length} exercises'),
                children: [
                  ...dayPlans.map((p) => ListTile(
                    dense: true,
                    leading: Icon(p['type'] == 'cardio' ? Icons.directions_run : p['type'] == 'time' ? Icons.timer : Icons.fitness_center),
                    title: Text(p['exercise']),
                    subtitle: Text(p['type'].toString().toUpperCase(), style: const TextStyle(fontSize: 10)),
                    trailing: IconButton(icon: const Icon(Icons.close, size: 18, color: Colors.red), onPressed: () async {
                      await DB.removeExerciseFromPlan(p['id']);
                      _load();
                    }),
                  )),
                  TextButton.icon(onPressed: () => _add(i), icon: const Icon(Icons.add), label: const Text('Add Exercise')),
                ],
              ),
            );
          }),
    );
  }
}
