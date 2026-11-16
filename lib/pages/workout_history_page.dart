import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';

const Color sysBlue = Color(0xFF0F172A);
const Color sysCyan = Color(0xFF00E5FF);
const Color sysText = Color(0xFFE2E8F0);

class WorkoutHistoryPage extends StatefulWidget {
  const WorkoutHistoryPage({super.key});
  @override State<WorkoutHistoryPage> createState() => _WorkoutHistoryPageState();
}

class _WorkoutHistoryPageState extends State<WorkoutHistoryPage> {
  Map<String, List<Map<String, dynamic>>> _groupedLogs = {};
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final logs = await DB.getWorkoutLogs();
      final Map<String, List<Map<String, dynamic>>> grouped = {};
      for (var l in logs) {
        final d = (l['date'] as String).substring(0, 10);
        grouped.putIfAbsent(d, () => []).add(l);
      }
      _groupedLogs = grouped;
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _selectedLogs => _groupedLogs[DateFormat('yyyy-MM-dd').format(_selectedDate)] ?? [];

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0,
        title: Text(DateFormat('MMMM yyyy').format(_selectedDate), style: const TextStyle(color: sysCyan, fontWeight: FontWeight.bold)),
      ),
      body: _loading ? const Center(child: CircularProgressIndicator(color: sysCyan)) : Column(
        children: [
          // Calendar Grid
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(7, (i) {
                final day = DateTime.now().subtract(Duration(days: 6 - i));
                final ds = DateFormat('yyyy-MM-dd').format(day);
                final hasLog = _groupedLogs.containsKey(ds);
                final isSelected = DateFormat('yyyy-MM-dd').format(_selectedDate) == ds;
                
                return GestureDetector(
                  onTap: () => setState(() => _selectedDate = day),
                  child: Column(children: [
                    Text(DateFormat('E').format(day), style: const TextStyle(color: sysText, fontSize: 10)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isSelected ? sysCyan : (hasLog ? Colors.green.withOpacity(0.2) : Colors.transparent),
                        shape: BoxShape.circle,
                        border: Border.all(color: isSelected ? sysCyan : (hasLog ? Colors.green : Colors.grey.withOpacity(0.3))),
                      ),
                      child: Text('${day.day}', style: TextStyle(color: isSelected ? sysBlue : sysText, fontWeight: FontWeight.bold)),
                    ),
                  ]),
                );
              }),
            ),
          ),
          const Divider(color: Colors.grey, height: 1),
          
          // Logs for Selected Day
          Expanded(
            child: _selectedLogs.isEmpty 
              ? const Center(child: Text('No logs for this day.', style: TextStyle(color: sysText)))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _selectedLogs.length,
                  itemBuilder: (_, i) {
                    final log = _selectedLogs[i];
                    return Card(
                      color: sysCyan.withOpacity(0.05),
                      shape: RoundedRectangleBorder(side: BorderSide(color: sysCyan.withOpacity(0.3)), borderRadius: BorderRadius.circular(8)),
                      child: ListTile(
                        leading: const Icon(Icons.fitness_center, color: sysCyan),
                        title: Text(log['exercise'], style: const TextStyle(color: sysText, fontWeight: FontWeight.bold)),
                        subtitle: Text('${log['sets']}x${log['reps']} @ ${log['weight']}kg', style: const TextStyle(color: sysCyan)),
                      ),
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}
