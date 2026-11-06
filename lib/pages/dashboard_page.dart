import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';
import 'search_page.dart';
import 'weekly_report_page.dart';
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
  String _balanceText = '₹0';
  String _topSkill = 'None';
  Quote? _quote;
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final today = DateTime.now();
      
      // Tasks
      final tasks = await DB.forDate(today);
      _tasksTotal = tasks.length;
      _tasksDone = tasks.where((t) => t.done).length;
      
      // Math
      _mathDone = (await DB.todayCompletedTopics()).length;
      
      // Quote
      _quote = await DB.todayQuote();
      
      // Habits
      final habits = await DB.getHabits();
      _habitsTotal = habits.length;
      final logs = await DB.getHabitLogs(DateFormat('yyyy-MM').format(today));
      final todayStr = fmtDate(today);
      _habitsDone = habits.where((h) => logs.contains('${h['id']}_$todayStr')).length;
      
      // Expenses (This Month)
      final txs = await DB.getTransactions();
      double balance = 0;
      for (var t in txs) {
        final d = DateTime.parse(t['date']);
        if (d.year == today.year && d.month == today.month) {
          final amt = (t['amount'] as num).toDouble();
          balance += (t['type'] == 'income') ? amt : -amt;
        }
      }
      _balanceText = '₹${balance.toStringAsFixed(0)}';
      
      // Skills
      final skills = await DB.getSkills();
      if (skills.isNotEmpty) {
        final top = skills.first;
        _topSkill = '${top['name']} (${top['completed_lessons']}/${top['total_lessons']})';
      }
      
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
        child: const Icon(Icons.add),
        onPressed: () {
          showModalBottomSheet(
            context: context,
            builder: (_) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(leading: const Icon(Icons.checklist), title: const Text('Add Task'), onTap: () { Navigator.pop(context); widget.onNavigateTab(1); }),
                  ListTile(leading: const Icon(Icons.wallet), title: const Text('Add Expense'), onTap: () { Navigator.pop(context); widget.onNavigateTab(6); }),
                  ListTile(leading: const Icon(Icons.shopping_cart), title: const Text('Add Grocery'), onTap: () { Navigator.pop(context); widget.onNavigateTab(13); }),
                ],
              ),
            ),
          );
        },
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Good ${_timeOfDay()}', style: c.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                Text(DateFormat('EEEE, d MMMM').format(DateTime.now()), style: TextStyle(color: Colors.grey[600])),
              ]),
              Row(children: [
                IconButton(icon: Icon(widget.mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode), onPressed: widget.onToggleMode),
                IconButton.filledTonal(icon: const Icon(Icons.search), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SearchPage(onNavigateTab: widget.onNavigateTab)))),
              ]),
            ],
          ),
          const SizedBox(height: 24),

          // Quote Card
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuotesScreen()));
              _load();
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(gradient: LinearGradient(colors: [c.colorScheme.primary.withOpacity(0.15), c.colorScheme.surface]), borderRadius: BorderRadius.circular(16), border: Border.all(color: c.colorScheme.primary.withOpacity(0.3))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Icon(Icons.format_quote, color: c.colorScheme.primary, size: 28),
                  Text('Tap to manage', style: TextStyle(fontSize: 10, color: c.colorScheme.primary)),
                ]),
                const SizedBox(height: 8),
                if (_quote != null) ...[
                  Text(_quote!.text, style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic, height: 1.4)),
                  if (_quote!.author != null && _quote!.author!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(alignment: Alignment.centerRight, child: Text('— ${_quote!.author}', style: TextStyle(color: c.colorScheme.primary, fontWeight: FontWeight.bold))),
                  ]
                ] else ...[
                  const Text('No quotes yet.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  Text('Tap here to add your first quote!', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                ]
              ]),
            ),
          ),
          const SizedBox(height: 12),

          // Weekly Wrapped Button
          InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WeeklyReportPage())),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1A237E), Color(0xFF4A148C)]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.auto_awesome, color: Colors.yellowAccent, size: 28),
                  SizedBox(width: 12),
                  Expanded(child: Text('View Weekly Wrapped', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))),
                  Icon(Icons.chevron_right, color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Grid of Stats (Clickable)
          Row(children: [
            Expanded(child: _statCard('Tasks', '$_tasksDone/$_tasksTotal', Icons.checklist, Colors.blue, () => widget.onNavigateTab(1))),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Habits', '$_habitsDone/$_habitsTotal', Icons.check_circle, Colors.orange, () => widget.onNavigateTab(7))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _statCard('Math', '$_mathDone/15', Icons.calculate, Colors.green, () => widget.onNavigateTab(4))),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Balance', _balanceText, Icons.wallet, Colors.red, () => widget.onNavigateTab(6))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _statCard('Top Skill', _topSkill, Icons.auto_stories, Colors.purple, () => widget.onNavigateTab(9))),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Workout', 'Log Now', Icons.fitness_center, Colors.teal, () => widget.onNavigateTab(5))),
          ]),
        ],
      ),
      ),
    );
  }

  String _timeOfDay() => DateTime.now().hour < 12 ? 'Morning' : (DateTime.now().hour < 17 ? 'Afternoon' : 'Evening');

  Widget _statCard(String title, String value, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.3))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }
}
