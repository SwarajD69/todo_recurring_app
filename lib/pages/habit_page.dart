import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';

class HabitPage extends StatefulWidget {
  const HabitPage({super.key});
  @override State<HabitPage> createState() => _HabitPageState();
}

class _HabitPageState extends State<HabitPage> {
  List<Map<String, dynamic>> _habits = [];
  Set<String> _logs = {};
  bool _loading = true;
  late ConfettiController _confetti;

  @override void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2));
    _load();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _habits = await DB.getHabits();
      _logs = await DB.getHabitLogs(DateFormat('yyyy-MM').format(DateTime.now()));
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _addHabit() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('New Habit'),
      content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'e.g. Drink Water')),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save'))],
    ));
    if (ok == true && ctrl.text.trim().isNotEmpty) { await DB.addHabit(ctrl.text.trim()); _load(); }
  }

  Future<void> _toggle(int habitId, String date) async {
    await DB.toggleHabit(habitId, date);
    _confetti.play(); // Fire confetti!
    _load();
  }

  int _calculateStreak(int habitId) {
    int streak = 0;
    DateTime day = DateTime.now();
    while (true) {
      final ds = fmtDate(day);
      if (_logs.contains('${habitId}_$ds')) {
        streak++;
        day = day.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  @override Widget build(BuildContext context) {
    final today = fmtDate(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Daily Habits')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _habits.isEmpty ? const Center(child: Text('No habits yet. Tap + to build a new habit.'))
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _habits.length,
            itemBuilder: (_, i) {
              final h = _habits[i];
              final id = h['id'] as int;
              final isDoneToday = _logs.contains('${id}_$today');
              final streak = _calculateStreak(id);

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: GestureDetector(
                    onTap: () => _toggle(id, today),
                    child: Container(
                      width: 40, height: 40,
                      decoration: BoxDecoration(
                        color: isDoneToday ? Theme.of(context).colorScheme.primary : Colors.transparent,
                        border: Border.all(color: isDoneToday ? Theme.of(context).colorScheme.primary : Colors.grey, width: 2),
                        shape: BoxShape.circle,
                      ),
                      child: isDoneToday ? const Icon(Icons.check, color: Colors.white) : null,
                    ),
                  ),
                  title: Text(h['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  subtitle: Row(children: [
                    const Text('🔥 ', style: TextStyle(fontSize: 14)),
                    Text('$streak day streak', style: TextStyle(color: streak > 0 ? Colors.orange : Colors.grey, fontWeight: FontWeight.bold, fontSize: 12)),
                  ]),
                  trailing: IconButton(icon: const Icon(Icons.calendar_month, color: Colors.grey), onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => HabitDetailPage(habit: h))).then((_) => _load());
                  }),
                ),
              );
            },
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'habit_fab', onPressed: _addHabit, child: const Icon(Icons.add)),
    );
  }
}

class HabitDetailPage extends StatefulWidget {
  final Map<String, dynamic> habit;
  const HabitDetailPage({super.key, required this.habit});
  @override State<HabitDetailPage> createState() => _HabitDetailPageState();
}

class _HabitDetailPageState extends State<HabitDetailPage> {
  Set<String> _logs = {};
  DateTime _month = DateTime.now();
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _logs = await DB.getHabitLogs(DateFormat('yyyy-MM').format(_month));
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  @override Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final firstDayWeekday = DateTime(_month.year, _month.month, 1).weekday; // 1 = Mon
    final habitId = widget.habit['id'];

    return Scaffold(
      appBar: AppBar(title: Text(widget.habit['name'])),
      body: _loading ? const Center(child: CircularProgressIndicator()) : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          // Grid Calendar
          Row(children: List.generate(7, (d) => Expanded(child: Center(child: Text(['M','T','W','T','F','S','S'][d], style: const TextStyle(fontSize: 10, color: Colors.grey)))))),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 8, crossAxisSpacing: 8),
            itemCount: (firstDayWeekday - 1) + daysInMonth,
            itemBuilder: (_, index) {
              if (index < firstDayWeekday - 1) return const SizedBox();
              final day = index - (firstDayWeekday - 1) + 1;
              final dateStr = DateFormat('yyyy-MM-dd').format(DateTime(_month.year, _month.month, day));
              final isDone = _logs.contains('${habitId}_$dateStr');
              final isToday = dateStr == fmtDate(DateTime.now());
              
              return Container(
                decoration: BoxDecoration(
                  color: isDone ? Colors.green : Colors.transparent,
                  border: Border.all(color: isToday ? Theme.of(context).colorScheme.primary : Colors.grey.withOpacity(0.3), width: isToday ? 2 : 1),
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: Text('$day', style: TextStyle(color: isDone ? Colors.white : null, fontSize: 12)),
              );
            },
          ),
        ]),
      ),
    );
  }
}
