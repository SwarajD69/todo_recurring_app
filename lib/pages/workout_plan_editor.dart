import 'package:flutter/material.dart';
import '../db.dart';

class WorkoutPlanEditor extends StatefulWidget {
  const WorkoutPlanEditor({super.key});
  @override State<WorkoutPlanEditor> createState() => _WorkoutPlanEditorState();
}

class _WorkoutPlanEditorState extends State<WorkoutPlanEditor> {
  List<Map<String, dynamic>> _allPlans = [];
  bool _loading = true;
  final List<String> _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try { _allPlans = await DB.getAllPlans(); } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _addExercise(int dayIndex) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Add Exercise to ${_days[dayIndex]}'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'e.g. Bench Press', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await DB.addExerciseToPlan(dayIndex + 1, ctrl.text.trim());
      _load();
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Weekly Plan')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: 7,
            itemBuilder: (_, i) {
              final dayNum = i + 1;
              final dayPlans = _allPlans.where((p) => p['day_of_week'] == dayNum).toList();
              
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  title: Text(_days[i], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${dayPlans.length} exercises'),
                  children: [
                    ...dayPlans.map((p) => ListTile(
                      dense: true,
                      title: Text(p['exercise']),
                      trailing: IconButton(icon: const Icon(Icons.close, size: 18, color: Colors.red), onPressed: () async {
                        await DB.removeExerciseFromPlan(p['id']);
                        _load();
                      }),
                    )),
                    TextButton.icon(onPressed: () => _addExercise(i), icon: const Icon(Icons.add), label: const Text('Add Exercise')),
                  ],
                ),
              );
            },
          ),
    );
  }
}
