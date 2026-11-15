import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../db.dart';
import '../workout_helper.dart';

class ExerciseProgressPage extends StatefulWidget {
  final String exercise;
  const ExerciseProgressPage({super.key, required this.exercise});
  @override State<ExerciseProgressPage> createState() => _ExerciseProgressPageState();
}

class _ExerciseProgressPageState extends State<ExerciseProgressPage> {
  List<FlSpot> _spots = [];
  double _pr = 0;
  String _type = 'weight';
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final typeEnum = WorkoutHelper.getType(widget.exercise);
      _type = typeEnum.toString().split('.').last;
      
      final history = await DB.getExerciseHistory(widget.exercise);
      _pr = await DB.getPersonalRecord(widget.exercise, _type);

      final spots = <FlSpot>[];
      for (var i = 0; i < history.length; i++) {
        final log = history[i];
        double val = 0;
        if (_type == 'weight') {
          val = (log['weight'] as num? ?? 0).toDouble();
          // If weight not entered, fall back to reps so the chart still shows progress
          if (val == 0) val = (log['reps'] as num? ?? 0).toDouble();
        }
        else if (_type == 'bodyweight') val = (log['reps'] as num? ?? 0).toDouble();
        else if (_type == 'time') val = (log['duration'] as num? ?? 0).toDouble();
        else if (_type == 'cardio') val = (log['distance'] as num? ?? 0).toDouble();
        
        if (val > 0) spots.add(FlSpot(i.toDouble(), val));
      }
      _spots = spots;
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    final title = _type == 'weight' ? 'Weight (kg)' : _type == 'bodyweight' ? 'Reps' : _type == 'time' ? 'Time (Secs)' : 'Distance (km)';

    return Scaffold(
      appBar: AppBar(title: Text(widget.exercise)),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _spots.isEmpty ? const Center(child: Text('No data yet. Complete a workout!'))
        : Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Card(
                color: c.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Personal Record', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('$_pr', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ),
              const SizedBox(height: 24),
              Text('History ($title)', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Expanded(
                child: LineChart(
                  LineChartData(
                    gridData: FlGridData(show: true, drawVerticalLine: false),
                    titlesData: FlTitlesData(
                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    borderData: FlBorderData(show: true, border: Border.all(color: Colors.grey.shade300)),
                    lineBarsData: [
                      LineChartBarData(
                        spots: _spots,
                        isCurved: true,
                        color: c.colorScheme.primary,
                        barWidth: 4,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(show: true, color: c.colorScheme.primary.withOpacity(0.1)),
                      ),
                    ],
                  ),
                ),
              ),
            ]),
          ),
    );
  }
}
