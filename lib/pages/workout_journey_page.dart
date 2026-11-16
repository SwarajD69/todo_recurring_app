import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../db.dart';

const Color sysBlue = Color(0xFF0F172A);
const Color sysCyan = Color(0xFF00E5FF);
const Color sysText = Color(0xFFE2E8F0);

class WorkoutJourneyPage extends StatefulWidget {
  const WorkoutJourneyPage({super.key});
  @override State<WorkoutJourneyPage> createState() => _WorkoutJourneyPageState();
}

class _WorkoutJourneyPageState extends State<WorkoutJourneyPage> {
  List<Map<String, dynamic>> _journey = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final j = await DB.getXpJourney();
      if (mounted) setState(() => _journey = j);
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  String _formatNumber(int value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
    return value.toString();
  }

  @override Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: sysBlue, body: Center(child: CircularProgressIndicator(color: sysCyan)));

    if (_journey.isEmpty) {
      return Scaffold(
        backgroundColor: sysBlue,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: const Text('RANK JOURNEY', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, letterSpacing: 2))),
        body: const Center(child: Text('Log workouts to see your journey.', style: TextStyle(color: sysText))),
      );
    }

    // --- DYNAMIC SCALING LOGIC ---
    // 1. X-Axis: Always add a buffer so the line doesn't hit the very edge
    final double maxX = _journey.length <= 1 ? 2.0 : (_journey.length - 1).toDouble();
    
    // 2. Y-Axis: Find the max XP, then add 20% padding to the top so the line isn't cut off
    final maxXp = _journey.map((e) => e['xp'] as int).reduce((a, b) => a > b ? a : b);
    final double maxY = maxXp == 0 ? 10.0 : (maxXp * 1.2).ceilToDouble();
    
    // 3. Intervals: Ensure we don't draw too many grid lines
    final double leftInterval = maxY / 4;
    final double bottomInterval = _journey.length <= 4 ? 1.0 : (_journey.length / 4).ceilToDouble();

    // 4. Spots: If there's only 1 point, add a second point at (1.0, sameY) so the line actually draws
    final spots = List.generate(_journey.length, (i) => FlSpot(i.toDouble(), (_journey[i]['xp'] as int).toDouble()));
    if (spots.length == 1) {
      spots.add(FlSpot(1.0, spots[0].y));
    }

    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0,
        title: const Text('RANK JOURNEY', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, letterSpacing: 2)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('XP OVER TIME', style: TextStyle(color: sysText, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const SizedBox(height: 24),
            Expanded(
              child: LineChart(
                LineChartData(
                  minX: 0, maxX: maxX,
                  minY: 0, maxY: maxY,
                  gridData: FlGridData(
                    show: true, drawVerticalLine: true, 
                    horizontalInterval: leftInterval, verticalInterval: bottomInterval,
                    getDrawingHorizontalLine: (value) => FlLine(color: sysCyan.withOpacity(0.1), strokeWidth: 1),
                    getDrawingVerticalLine: (value) => FlLine(color: sysCyan.withOpacity(0.1), strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true, reservedSize: 30, interval: bottomInterval,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= _journey.length) return const SizedBox();
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('D${_journey[i]['day']}', style: const TextStyle(color: sysText, fontSize: 10)),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true, reservedSize: 40, interval: leftInterval,
                        getTitlesWidget: (value, meta) => Text(_formatNumber(value.toInt()), style: const TextStyle(color: sysText, fontSize: 10)),
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: true, border: Border.all(color: sysCyan.withOpacity(0.3))),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      curveSmoothness: 0.3,
                      color: sysCyan,
                      barWidth: 4,
                      isStrokeCapRound: true,
                      dotData: FlDotData(show: _journey.length < 20),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [sysCyan.withOpacity(0.3), sysCyan.withOpacity(0.0)],
                          begin: Alignment.topCenter, end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ],
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (spot) => Colors.black,
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final idx = spot.x.toInt().clamp(0, _journey.length - 1);
                          final data = _journey[idx];
                          return LineTooltipItem(
                            'Day ${data['day']}\n${_formatNumber(data['xp'] as int)} XP\n(+${data['earned']} earned)',
                            const TextStyle(color: sysCyan, fontWeight: FontWeight.bold, fontSize: 12),
                          );
                        }).toList();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
