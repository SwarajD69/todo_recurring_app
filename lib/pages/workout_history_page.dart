import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';

class WorkoutHistoryPage extends StatefulWidget {
  const WorkoutHistoryPage({super.key});
  @override State<WorkoutHistoryPage> createState() => _WorkoutHistoryPageState();
}

class _WorkoutHistoryPageState extends State<WorkoutHistoryPage> {
  Map<String, List<Map<String, dynamic>>> _grouped = {};
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final logs = await DB.getWorkoutLogs();
      final Map<String, List<Map<String, dynamic>>> g = {};
      for (var l in logs) g.putIfAbsent(l['date'] as String, () => []).add(l);
      _grouped = g;
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete Log?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ));
    if (ok == true) { await DB.deleteWorkoutLog(id); _load(); }
  }

  Future<void> _edit(Map<String, dynamic> log) async {
    final w = TextEditingController(text: '${log['weight']}');
    final r = TextEditingController(text: '${log['reps']}');
    final s = TextEditingController(text: '${log['sets']}');
    final d = TextEditingController(text: '${log['distance']}');
    final t = TextEditingController(text: '${log['duration']}');

    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text('Edit ${log['exercise']}'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: w, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg)')),
        TextField(controller: r, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Reps')),
        TextField(controller: s, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sets')),
        TextField(controller: d, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Distance (km)')),
        TextField(controller: t, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (mins)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
      ],
    ));

    if (ok == true) {
      await DB.updateWorkoutLog(log['id'], 
        double.tryParse(w.text), int.tryParse(r.text), int.tryParse(s.text),
        distance: double.tryParse(d.text), duration: int.tryParse(t.text));
      _load();
    }
  }

  String _header(String ds) {
    if (ds == fmtDate(DateTime.now())) return 'Today';
    if (ds == fmtDate(DateTime.now().subtract(const Duration(days: 1)))) return 'Yesterday';
    return DateFormat('EEEE, d MMM').format(DateTime.parse(ds));
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Workout History')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _grouped.isEmpty ? const Center(child: Text('No workouts logged yet.', style: TextStyle(color: Colors.grey)))
        : ListView(padding: const EdgeInsets.all(12), children: _grouped.entries.map((e) {
            double vol = 0;
            for (var l in e.value) vol += ((l['weight'] as num? ?? 0) * (l['reps'] as int? ?? 0) * (l['sets'] as int? ?? 0)).toDouble();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ExpansionTile(
                title: Text(_header(e.key), style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${e.value.length} exercises · ${vol.toStringAsFixed(0)} kg volume'),
                children: e.value.map((log) {
                  final w = (log['weight'] as num? ?? 0).toDouble();
                  final r = log['reps'] as int? ?? 0;
                  final s = log['sets'] as int? ?? 0;
                  final d = (log['distance'] as num? ?? 0).toDouble();
                  final t = log['duration'] as int? ?? 0;
                  String detail = '';
                  if (d > 0 && t > 0) detail = '${d}km in ${t}mins';
                  else if (t > 0 && w == 0) detail = '${t}s';
                  else if (w > 0) detail = '$s sets × $r reps @ ${w}kg';
                  else if (r > 0) detail = '$s sets × $r reps';
                  else detail = 'Logged';

                  return ListTile(
                    dense: true, leading: const Icon(Icons.fitness_center, size: 18),
                    title: Text(log['exercise']), subtitle: Text(detail, style: const TextStyle(fontSize: 12)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _edit(log)),
                      IconButton(icon: const Icon(Icons.delete, size: 18, color: Colors.red), onPressed: () => _delete(log['id'])),
                    ]),
                  );
                }).toList(),
              ),
            );
          }).toList()),
    );
  }
}
