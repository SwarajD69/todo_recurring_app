import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:confetti/confetti.dart';
import '../db.dart';
import '../models.dart';

class HabitPage extends StatefulWidget {
  const HabitPage({super.key});
  @override State<HabitPage> createState() => _HabitPageState();
}

class _HabitPageState extends State<HabitPage> {
  List<Map<String, dynamic>> _habits = [];
  Set<String> _logs = {};
  int _totalCheckins = 0;
  bool _loading = true;
  late ConfettiController _confetti;

  @override void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 1));
    _load();
  }

  @override void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _habits = await DB.getHabits();
      _logs = await DB.getHabitLogs(DateFormat('yyyy-MM').format(DateTime.now()));
      _totalCheckins = await DB.getTotalHabitCheckins();
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addOrEditHabit({Map<String, dynamic>? existing}) async {
    final ctrl = TextEditingController(text: existing?['name'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'New Habit' : 'Edit Habit'),
        content: TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(hintText: 'e.g. Drink Water', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      if (existing == null) { await DB.addHabit(ctrl.text.trim()); } 
      else { await DB.updateHabit(existing['id'], ctrl.text.trim()); }
      _load();
    }
  }

  Future<void> _deleteHabit(int id) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete Habit?'),
      content: const Text('This will also delete all its history.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ));
    if (ok == true) { await DB.deleteHabit(id); _load(); }
  }

  Future<void> _toggle(int habitId, String date) async {
    await DB.toggleHabit(habitId, date);
    _confetti.play();
    _load();
  }

  int _streak(int habitId) {
    int streak = 0;
    DateTime day = DateTime.now();
    while (true) {
      final ds = fmtDate(day);
      if (_logs.contains('${habitId}_$ds')) {
        streak++;
        day = day.subtract(const Duration(days: 1));
      } else {
        if (streak == 0 && ds == fmtDate(DateTime.now())) {
          day = day.subtract(const Duration(days: 1));
          if (_logs.contains('${habitId}_${fmtDate(day)}')) { streak++; day = day.subtract(const Duration(days: 1)); } else break;
        } else break;
      }
    }
    return streak;
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    final today = fmtDate(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Daily Habits')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : Stack(
            alignment: Alignment.topCenter,
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Header Stats
                  Card(
                    color: c.colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        Column(children: [
                          Text('${_habits.length}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                          const Text('Active Habits', style: TextStyle(fontSize: 11)),
                        ]),
                        Container(width: 1, height: 40, color: Colors.white24),
                        Column(children: [
                          Text('$_totalCheckins', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                          const Text('Total Check-ins', style: TextStyle(fontSize: 11)),
                        ]),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 24),

                  const Text('Today\'s Check-in', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),

                  if (_habits.isEmpty)
                    const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('No habits yet. Tap + to start.')))
                  else
                    ..._habits.map((h) {
                      final id = h['id'] as int;
                      final isDone = _logs.contains('${id}_$today');
                      final streak = _streak(id);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                            builder: (_) => HabitDetailPage(habit: h)
                          )).then((_) => _load()),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () => _toggle(id, today),
                                  child: Container(
                                    width: 44, height: 44,
                                    decoration: BoxDecoration(
                                      color: isDone ? Colors.green : Colors.transparent,
                                      border: Border.all(color: isDone ? Colors.green : Colors.grey, width: 2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: isDone ? const Icon(Icons.check, color: Colors.white) : null,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(h['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    const SizedBox(height: 4),
                                    Row(children: [
                                      const Text('🔥 ', style: TextStyle(fontSize: 12)),
                                      Text('$streak day streak', style: TextStyle(fontSize: 12, color: streak > 0 ? Colors.orange : Colors.grey, fontWeight: FontWeight.bold)),
                                    ]),
                                  ]),
                                ),
                                const Icon(Icons.chevron_right, color: Colors.grey),
                                PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'edit') _addOrEditHabit(existing: h);
                                    if (v == 'delete') _deleteHabit(id);
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                    const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
              ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [Colors.green, Colors.blue, Colors.orange, Colors.purple],
              ),
            ],
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'habit_fab', onPressed: () => _addOrEditHabit(), child: const Icon(Icons.add)),
    );
  }
}

// ==========================================
// HABIT DETAIL PAGE (CALENDAR + GAPS)
// ==========================================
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
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  void _changeMonth(int offset) {
    setState(() => _month = DateTime(_month.year, _month.month + offset, 1));
    _load();
  }

  @override Widget build(BuildContext context) {
    final habitId = widget.habit['id'];
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final firstDayWeekday = DateTime(_month.year, _month.month, 1).weekday;
    final today = DateTime.now();
    final isCurrentMonth = _month.year == today.year && _month.month == today.month;
    final daysPassed = isCurrentMonth ? today.day : daysInMonth;

    // Calculate Stats
    int completed = 0;
    for (int i = 1; i <= daysInMonth; i++) {
      final d = DateTime(_month.year, _month.month, i);
      if (_logs.contains('${habitId}_${fmtDate(d)}')) completed++;
    }
    final missed = daysPassed - completed;

    return Scaffold(
      appBar: AppBar(title: Text(widget.habit['name'])),
      body: _loading ? const Center(child: CircularProgressIndicator()) : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Stats
          Row(children: [
            Expanded(child: _stat('✅ $completed', 'Days Done', Colors.green)),
            const SizedBox(width: 8),
            Expanded(child: _stat('❌ $missed', 'Days Missed', Colors.red)),
            const SizedBox(width: 8),
            Expanded(child: _stat('${(completed / (daysPassed == 0 ? 1 : daysPassed) * 100).toStringAsFixed(0)}%', 'Success Rate', Colors.blue)),
          ]),
          const SizedBox(height: 24),

          // Month Selector
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _changeMonth(-1)),
            Text(DateFormat('MMMM yyyy').format(_month), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _changeMonth(1)),
          ]),
          const SizedBox(height: 8),

          // Weekday Headers
          Row(children: List.generate(7, (d) => Expanded(child: Center(child: Text(['M','T','W','T','F','S','S'][d], style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)))))),
          const SizedBox(height: 8),

          // Calendar Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 6, crossAxisSpacing: 6),
            itemCount: (firstDayWeekday - 1) + daysInMonth,
            itemBuilder: (_, index) {
              if (index < firstDayWeekday - 1) return const SizedBox();
              final day = index - (firstDayWeekday - 1) + 1;
              final dateStr = DateFormat('yyyy-MM-dd').format(DateTime(_month.year, _month.month, day));
              final isDone = _logs.contains('${habitId}_$dateStr');
              final isToday = dateStr == fmtDate(DateTime.now());
              final isFuture = DateTime(_month.year, _month.month, day).isAfter(DateTime.now());

              Color bgColor = Colors.transparent;
              Color borderColor = Colors.grey.withOpacity(0.3);
              
              if (isDone) {
                bgColor = Colors.green;
                borderColor = Colors.green;
              } else if (!isFuture && !isToday) {
                // Missed day (gap)
                bgColor = Colors.red.withOpacity(0.1);
                borderColor = Colors.red.withOpacity(0.3);
              }

              return Container(
                decoration: BoxDecoration(
                  color: bgColor,
                  border: Border.all(color: isToday ? Theme.of(context).colorScheme.primary : borderColor, width: isToday ? 2 : 1),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$day',
                  style: TextStyle(
                    color: isDone ? Colors.white : (isFuture ? Colors.grey : null),
                    fontSize: 13,
                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          const Center(child: Text('Tap on any past day in the calendar to toggle it.', style: TextStyle(color: Colors.grey, fontSize: 12))),
        ],
      ),
    );
  }

  Widget _stat(String v, String l, Color c) => Card(
    color: c.withOpacity(0.1),
    child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Text(v, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: c)),
      Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: Colors.grey)),
    ])),
  );
}
