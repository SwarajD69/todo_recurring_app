import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';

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
      final Map<String, List<Map<String, dynamic>>> grouped = {};
      for (var log in logs) grouped.putIfAbsent(log['date'] as String, () => []).add(log);
      setState(() { _grouped = grouped; _loading = false; });
    } catch (e) { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _deleteLog(int id) async {
    await DB.deleteWorkoutLog(id);
    _load();
  }

  Future<void> _editLog(Map<String, dynamic> log) async {
    final saved = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true,
      builder: (_) => EditWorkoutSheet(log: log),
    );
    if (saved == true) _load();
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Workout History')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _grouped.isEmpty ? const Center(child: Text('No workout logs found.', style: TextStyle(color: Colors.grey)))
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _grouped.length,
            itemBuilder: (context, i) {
              final date = _grouped.keys.elementAt(i);
              final logs = _grouped[date]!;
              
              // Day Analysis
              double totalVolume = 0;
              int totalSets = 0;
              for (var l in logs) {
                totalSets += (l['sets'] as int);
                totalVolume += (l['weight'] as num) * (l['reps'] as int) * (l['sets'] as int);
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  title: Text(date, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('$totalSets Sets · ${totalVolume.toStringAsFixed(0)} kg Volume', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  children: logs.map((log) {
                    return ListTile(
                      dense: true,
                      title: Text(log['exercise'], style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${log['sets']}x${log['reps']} @ ${log['weight']}kg'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _editLog(log)),
                        IconButton(icon: const Icon(Icons.delete, size: 18, color: Colors.red), onPressed: () => _deleteLog(log['id'])),
                      ]),
                    );
                  }).toList(),
                ),
              );
            },
          ),
    );
  }
}

class EditWorkoutSheet extends StatefulWidget {
  final Map<String, dynamic> log;
  const EditWorkoutSheet({super.key, required this.log});
  @override State<EditWorkoutSheet> createState() => _EditWorkoutSheetState();
}

class _EditWorkoutSheetState extends State<EditWorkoutSheet> {
  late TextEditingController _weight, _reps, _sets;

  @override void initState() {
    super.initState();
    _weight = TextEditingController(text: '${widget.log['weight']}');
    _reps = TextEditingController(text: '${widget.log['reps']}');
    _sets = TextEditingController(text: '${widget.log['sets']}');
  }

  Future<void> _save() async {
    await DB.updateWorkoutLog(
      widget.log['id'],
      double.tryParse(_weight.text) ?? 0,
      int.tryParse(_reps.text) ?? 0,
      int.tryParse(_sets.text) ?? 0,
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Edit ${widget.log['exercise']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: TextField(controller: _weight, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg)', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _reps, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Reps', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sets', border: OutlineInputBorder()))),
        ]),
        const SizedBox(height: 24),
        FilledButton(onPressed: _save, child: const Text('Update Log')),
      ]),
    );
  }
}
