import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';

class WeeklyReportPage extends StatefulWidget {
  const WeeklyReportPage({super.key});
  @override State<WeeklyReportPage> createState() => _WeeklyReportPageState();
}

class _WeeklyReportPageState extends State<WeeklyReportPage> {
  bool _loading = true;
  
  int _tasksDone = 0;
  int _mathQuestions = 0;
  double _workoutVolume = 0;
  int _habitCheckins = 0;
  double _totalSpent = 0;
  String _topCategory = 'None';

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final db = await DB.db;
      final sevenDaysAgo = fmtDate(DateTime.now().subtract(const Duration(days: 7)));
      final today = fmtDate(DateTime.now());

      // 1. Tasks Done
      final tRes = await db.rawQuery("SELECT COUNT(*) as c FROM completions WHERE date >= ?", [sevenDaysAgo]);
      _tasksDone = (tRes.first['c'] as int?) ?? 0;

      // 2. Math Questions
      final mRes = await db.rawQuery("SELECT SUM(total_questions) as q FROM math_sessions WHERE session_date >= ?", [sevenDaysAgo]);
      _mathQuestions = (mRes.first['q'] as int?) ?? 0;

      // 3. Workout Volume
      final wRes = await db.rawQuery("SELECT SUM(weight * reps * sets) as v FROM workout_logs WHERE date >= ?", [sevenDaysAgo]);
      _workoutVolume = (wRes.first['v'] as num?)?.toDouble() ?? 0;

      // 4. Habit Check-ins
      final hRes = await db.rawQuery("SELECT COUNT(*) as c FROM habit_logs WHERE date >= ?", [sevenDaysAgo]);
      _habitCheckins = (hRes.first['c'] as int?) ?? 0;

      // 5. Expenses
      final eRes = await db.rawQuery("SELECT SUM(amount) as a FROM transactions WHERE type = 'expense' AND date >= ?", [sevenDaysAgo]);
      _totalSpent = (eRes.first['a'] as num?)?.toDouble() ?? 0;

      final catRes = await db.rawQuery("SELECT category, SUM(amount) as a FROM transactions WHERE type = 'expense' AND date >= ? GROUP BY category ORDER BY a DESC LIMIT 1", [sevenDaysAgo]);
      if (catRes.isNotEmpty) _topCategory = catRes.first['category'] as String;

    } catch (e) {
      print('Report error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF1A237E), Color(0xFF4A148C), Color(0xFF880E4F)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              AppBar(
                backgroundColor: Colors.transparent, elevation: 0,
                title: const Text('Weekly Wrapped', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                leading: IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(context)),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const Text('Your Last 7 Days', style: TextStyle(color: Colors.white70, fontSize: 18)),
                    const SizedBox(height: 24),
                    
                    _buildStatCard(Icons.check_circle, '$_tasksDone', 'Tasks Completed', Colors.greenAccent),
                    _buildStatCard(Icons.calculate, '$_mathQuestions', 'Math Questions Solved', Colors.cyanAccent),
                    _buildStatCard(Icons.fitness_center, '${_workoutVolume.toInt()}', 'kg Total Volume Lifted', Colors.orangeAccent),
                    _buildStatCard(Icons.local_fire_department, '$_habitCheckins', 'Habit Check-ins', Colors.redAccent),
                    _buildStatCard(Icons.wallet, '₹${_totalSpent.toStringAsFixed(0)}', 'Total Spent (Top: $_topCategory)', Colors.purpleAccent),
                    
                    const SizedBox(height: 32),
                    const Text('Keep pushing, Hunter.', style: TextStyle(color: Colors.white, fontSize: 20, fontStyle: FontStyle.italic), textAlign: TextAlign.center),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(IconData icon, String value, String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 40),
          const SizedBox(width: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(color: color, fontSize: 32, fontWeight: FontWeight.bold)),
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 14)),
            ],
          )
        ],
      ),
    );
  }
}
