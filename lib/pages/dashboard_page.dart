import 'dart:async';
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
  String _balanceText = '₹0';
  Map<String, dynamic>? _profile;
  
  List<Map<String, dynamic>> _activeCourses = [];
  int _courseIndex = 0;
  Timer? _courseTimer;

  List<Map<String, dynamic>> _activeExams = [];
  int _examIndex = 0;
  Timer? _examTimer;

  Quote? _quote;
  bool _loading = true;

  @override void initState() { 
    super.initState(); 
    _load(); 
    
    // 5-second timer for Courses
    _courseTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_activeCourses.length > 1) {
        setState(() => _courseIndex = (_courseIndex + 1) % _activeCourses.length);
      }
    });

    // 5-second timer for Exams
    _examTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_activeExams.length > 1) {
        setState(() => _examIndex = (_examIndex + 1) % _activeExams.length);
      }
    });
  }

  @override void dispose() {
    _courseTimer?.cancel();
    _examTimer?.cancel();
    super.dispose();
  }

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
      
      _profile = await DB.getProfile();

      // Load Courses
      final courses = await DB.allCourses();
      final activeC = courses.where((c) => c['status'] != 'Completed' && c['status'] != 'Dropped').toList();
      activeC.sort((a, b) {
        final aDate = a['end_date'] as String? ?? '9999-12-31';
        final bDate = b['end_date'] as String? ?? '9999-12-31';
        return aDate.compareTo(bDate);
      });
      _activeCourses = activeC;

      // Load Exams
      final exams = await DB.upcomingExams(365);
      final activeE = exams.where((e) {
        final d = DateTime.parse(e['exam_date']);
        return d.isAfter(DateTime.now().subtract(const Duration(days: 1)));
      }).toList();
      _activeExams = activeE;

    } catch (e) {
      print('Dashboard error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _getDaysLeft(String? endDate) {
    if (endDate == null || endDate.isEmpty) return 'No end date';
    final diff = DateTime.parse(endDate).difference(DateTime.now()).inDays;
    if (diff < 0) return 'Overdue by ${diff.abs()} days';
    if (diff == 0) return 'Ends TODAY';
    return '$diff days left';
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
      body: ListView(
        padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 16),

          // Quote Card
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
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1A237E), Color(0xFF311B92)]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.1), width: 1.5),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 6))],
              ),
              child: Column(children: [
                Icon(Icons.format_quote, color: Colors.white.withOpacity(0.5), size: 36),
                const SizedBox(height: 8),
                Text(_quote?.text ?? 'Tap here to add your first quote!', textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 22, fontStyle: FontStyle.italic, height: 1.3, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                if (_quote?.author != null) Text('— ${_quote!.author}', style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold)),
              ]),
            ),
          ),
          
          const SizedBox(height: 16),

          // Profile Snippet
          if (_profile != null)
            InkWell(
              onTap: () => widget.onNavigateTab(5),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.colorScheme.surfaceVariant, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.colorScheme.outlineVariant)),
                child: Row(children: [
                  const Icon(Icons.person, color: Colors.grey),
                  const SizedBox(width: 12),
                  Text('${_profile!['weight']} kg · ${_profile!['body_fat']}% BF', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const Spacer(),
                  Text('Rank ${_profile!['rank']}', style: TextStyle(color: c.colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 13)),
                ]),
              ),
            ),
          
          const SizedBox(height: 16),

          // Tasks
          _statCard('Today\'s Tasks', '$_tasksDone of $_tasksTotal completed', Icons.checklist, Colors.blue, () => widget.onNavigateTab(1), progress: _tasksTotal == 0 ? 0 : _tasksDone / _tasksTotal),
          
          // Auto-Scrolling Courses Carousel
          if (_activeCourses.isNotEmpty) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => widget.onNavigateTab(13),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
                child: Container(
                  key: ValueKey('course_$_courseIndex'),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.purple.withOpacity(0.3))),
                  child: Row(children: [
                    Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.purple.withOpacity(0.2), shape: BoxShape.circle), child: const Icon(Icons.school, color: Colors.purple, size: 24)),
                    const SizedBox(width: 16),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('ACTIVE COURSE', style: TextStyle(color: Colors.purple, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                      Text(_activeCourses[_courseIndex]['name'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(_getDaysLeft(_activeCourses[_courseIndex]['end_date']), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _getDaysLeft(_activeCourses[_courseIndex]['end_date']).contains('Overdue') ? Colors.red : Colors.orange)),
                    ])),
                  ]),
                ),
              ),
            ),
          ],

          // Auto-Scrolling Exams Carousel
          if (_activeExams.isNotEmpty) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => widget.onNavigateTab(11),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
                child: Container(
                  key: ValueKey('exam_$_examIndex'),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.red.withOpacity(0.3))),
                  child: Row(children: [
                    Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.red.withOpacity(0.2), shape: BoxShape.circle), child: const Icon(Icons.school, color: Colors.red, size: 24)),
                    const SizedBox(width: 16),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('UPCOMING EXAM', style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
                      Text(_activeExams[_examIndex]['name'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(_getDaysLeft(_activeExams[_examIndex]['exam_date']), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _getDaysLeft(_activeExams[_examIndex]['exam_date']).contains('Overdue') ? Colors.red : Colors.orange)),
                    ])),
                  ]),
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Bottom Stats Grid (Habits, Math, Balance, Workout)
          Row(children: [
            Expanded(child: _miniCard('Habits', '$_habitsDone/$_habitsTotal', Icons.check_circle, Colors.orange, () => widget.onNavigateTab(7))),
            const SizedBox(width: 10),
            Expanded(child: _miniCard('Math', '$_mathDone/15', Icons.calculate, Colors.green, () => widget.onNavigateTab(4))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _miniCard('Balance', _balanceText, Icons.wallet, Colors.pink, () => widget.onNavigateTab(6))),
            const SizedBox(width: 10),
            Expanded(child: _miniCard('Workout', 'Rank ${_profile?['rank'] ?? 'E'}', Icons.fitness_center, Colors.teal, () => widget.onNavigateTab(5))),
          ]),
        ],
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color, VoidCallback onTap, {double? progress}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceVariant, borderRadius: BorderRadius.circular(16), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
        child: Row(children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(0.2), shape: BoxShape.circle), child: Icon(icon, color: color, size: 24)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text(value, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ])),
          if (progress != null)
            Stack(alignment: Alignment.center, children: [
              SizedBox(width: 44, height: 44, child: CircularProgressIndicator(value: progress, backgroundColor: color.withOpacity(0.2), valueColor: AlwaysStoppedAnimation(color), strokeWidth: 5)),
              Text('${(progress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
            ])
          else
            const Icon(Icons.chevron_right, color: Colors.grey),
        ]),
      ),
    );
  }

  Widget _miniCard(String title, String value, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.3))),
        child: Row(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14)),
            Text(title, style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold)),
          ])),
        ]),
      ),
    );
  }
}
