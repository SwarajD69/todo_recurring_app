import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';
import 'search_page.dart';
import 'quotes_page.dart';

class DashboardPage extends StatefulWidget {
  final Function(int) onNavigateTab;
  final ThemeMode mode;
  final VoidCallback onToggleMode;
  const DashboardPage({
    super.key,
    required this.onNavigateTab,
    required this.mode,
    required this.onToggleMode,
  });
  @override State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _tasksDone = 0; int _tasksTotal = 0;
  int _mathDone = 0;
  int _habitsDone = 0; int _habitsTotal = 0;
  int _focusMins = 0;
  String _balanceText = '₹0';
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _nextExam;
  Map<String, dynamic>? _nextWatch;
  Quote? _quote;
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final today = DateTime.now();
      
      final tasks = await DB.forDate(today);
      _tasksTotal = tasks.length;
      _tasksDone = tasks.where((t) => t.done).length;
      _mathDone = (await DB.todayCompletedTopics()).length;
      _quote = await DB.todayQuote();
      
      final habits = await DB.getHabits();
      _habitsTotal = habits.length;
      final logs = await DB.getHabitLogs(DateFormat('yyyy-MM').format(today));
      final todayStr = fmtDate(today);
      _habitsDone = habits.where((h) => logs.contains('${h['id']}_$todayStr')).length;
      
      final txs = await DB.getTransactions();
      double balance = 0;
      for (var t in txs) {
        final d = DateTime.parse(t['date']);
        if (d.year == today.year && d.month == today.month) {
          balance += (t['type'] == 'income') ? (t['amount'] as num).toDouble() : -(t['amount'] as num).toDouble();
        }
      }
      _balanceText = '₹${balance.toStringAsFixed(0)}';
      
      final focusSessions = await DB.getTodayFocusSessions();
      _focusMins = focusSessions.fold(0, (sum, item) => sum + (item['minutes'] as int));
      
      _profile = await DB.getProfile();
      
      final exams = await DB.upcomingExams(365);
      if (exams.isNotEmpty) _nextExam = exams.first;
      
      final watch = await DB.allWatch();
      final watching = watch.where((w) => w['status'] == 'watching').toList();
      if (watching.isNotEmpty) _nextWatch = watching.first;

    } catch (e) {
      print('Dashboard error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        heroTag: 'dash_fab',
        child: const Icon(Icons.bolt),
        onPressed: () {
          showModalBottomSheet(
            context: context,
            builder: (_) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(leading: const Icon(Icons.checklist, color: Colors.blue), title: const Text('Add Task'), onTap: () { Navigator.pop(context); widget.onNavigateTab(1); }),
                ListTile(leading: const Icon(Icons.wallet, color: Colors.green), title: const Text('Add Expense'), onTap: () { Navigator.pop(context); widget.onNavigateTab(6); }),
                ListTile(leading: const Icon(Icons.timer, color: Colors.purple), title: const Text('Start Focus'), onTap: () { Navigator.pop(context); widget.onNavigateTab(10); }),
                ListTile(leading: const Icon(Icons.fitness_center, color: Colors.orange), title: const Text('Log Workout'), onTap: () { Navigator.pop(context); widget.onNavigateTab(5); }),
              ]),
            ),
          );
        },
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(), // No scrolling
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Header
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Hello, Hunter', style: c.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                          Text(DateFormat('EEEE, d MMMM').format(DateTime.now()), style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                        ]),
                        Row(children: [
                          IconButton(icon: Icon(widget.mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode), onPressed: widget.onToggleMode),
                          IconButton.filledTonal(icon: const Icon(Icons.search), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SearchPage(onNavigateTab: widget.onNavigateTab)))),
                        ]),
                      ]),

                      // Beautiful Quote Card
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuotesScreen()));
                          _load();
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft, end: Alignment.bottomRight,
                              colors: [Color(0xFF1A237E), Color(0xFF311B92)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.1), width: 1.5),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 6))],
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.format_quote, color: Colors.white.withOpacity(0.5), size: 36),
                              const SizedBox(height: 8),
                              Text(
                                _quote?.text ?? 'Tap here to add your first quote!',
                                textAlign: TextAlign.center,
                                maxLines: 4, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 22, fontStyle: FontStyle.italic, height: 1.3, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 12),
                              if (_quote?.author != null)
                                Text('— ${_quote!.author}', style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),

                      // Hero Tasks Card
                      GestureDetector(
                        onTap: () => widget.onNavigateTab(1),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: c.colorScheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.colorScheme.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: Colors.blue.withOpacity(0.2), shape: BoxShape.circle),
                                child: const Icon(Icons.checklist, color: Colors.blue, size: 24),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Today\'s Tasks', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    Text('$_tasksDone of $_tasksTotal completed', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                  ],
                                ),
                              ),
                              Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox(
                                    width: 44, height: 44,
                                    child: CircularProgressIndicator(
                                      value: _tasksTotal == 0 ? 0 : _tasksDone / _tasksTotal,
                                      backgroundColor: Colors.blue.withOpacity(0.2),
                                      valueColor: const AlwaysStoppedAnimation(Colors.blue),
                                      strokeWidth: 5,
                                    ),
                                  ),
                                  Text('${_tasksTotal == 0 ? 0 : (_tasksDone / _tasksTotal * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 2x2 Grid
                      Row(children: [
                        Expanded(child: _statCard('Habits', '$_habitsDone/$_habitsTotal', Icons.check_circle, Colors.orange, () => widget.onNavigateTab(8))),
                        const SizedBox(width: 10),
                        Expanded(child: _statCard('Math', '$_mathDone/15', Icons.calculate, Colors.green, () => widget.onNavigateTab(4))),
                      ]),
                      Row(children: [
                        Expanded(child: _statCard('Balance', _balanceText, Icons.wallet, Colors.pink, () => widget.onNavigateTab(6))),
                        const SizedBox(width: 10),
                        Expanded(child: _statCard('Focus', '${_focusMins}m', Icons.timer, Colors.purple, () => widget.onNavigateTab(10))),
                      ]),

                      // Next Up
                      Row(children: [
                        Expanded(
                          child: _nextCard(
                            'Next Exam', 
                            _nextExam != null ? _nextExam!['name'] : 'None', 
                            Icons.school, Colors.red, 
                            () => widget.onNavigateTab(11)
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _nextCard(
                            'Up Next', 
                            _nextWatch != null ? _nextWatch!['title'] : 'None', 
                            Icons.movie, Colors.indigo, 
                            () => widget.onNavigateTab(12)
                          ),
                        ),
                      ]),

                      // Profile Snippet
                      if (_profile != null)
                        InkWell(
                          onTap: () => widget.onNavigateTab(5),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: c.colorScheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.colorScheme.outlineVariant)),
                            child: Row(children: [
                              const Icon(Icons.person, color: Colors.grey),
                              const SizedBox(width: 12),
                              Text('${_profile!['weight']} kg · ${_profile!['body_fat']}% BF', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              const Spacer(),
                              Text('Rank ${_profile!['rank']}', style: TextStyle(color: c.colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 13)),
                            ]),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.3))),
        child: Row(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
              Text(title, style: const TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.bold)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _nextCard(String label, String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 4),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        ]),
      ),
    );
  }
}
