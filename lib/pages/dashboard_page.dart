import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';
import 'search_page.dart';
import 'quotes_page.dart';

class DashboardPage extends StatefulWidget {
  final VoidCallback onNavigateToTasks;
  const DashboardPage({super.key, required this.onNavigateToTasks});
  @override State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _tasksDone = 0;
  int _tasksTotal = 0;
  int _mathDone = 0;
  Map<String, dynamic>? _nextExam;
  int _examDays = 0;
  Map<String, dynamic>? _nextWatch;
  Quote? _quote;
  bool _loading = true;

  @override void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final today = DateTime.now();
    
    final tasks = await DB.forDate(today);
    _tasksTotal = tasks.length;
    _tasksDone = tasks.where((t) => t.done).length;

    _mathDone = (await DB.todayCompletedTopics()).length;
    _quote = await DB.todayQuote();

    final exams = await DB.upcomingExams(365);
    if (exams.isNotEmpty) {
      _nextExam = exams.first;
      final d = DateTime.parse(_nextExam!['exam_date'] as String);
      final todayOnly = DateTime(today.year, today.month, today.day);
      _examDays = DateTime(d.year, d.month, d.day).difference(todayOnly).inDays;
    }

    final watch = await DB.allWatch();
    final watching = watch.where((w) => w['status'] == 'watching').toList();
    if (watching.isNotEmpty) _nextWatch = watching.first;

    setState(() => _loading = false);
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Good ${_timeOfDay()}', style: c.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  Text(DateFormat('EEEE, d MMMM').format(DateTime.now()), style: TextStyle(color: Colors.grey[600])),
                ],
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.search),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchPage())),
              )
            ],
          ),
          const SizedBox(height: 24),

          // Quote Card (Always visible)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuotesScreen()));
              _load(); // Refresh to get new quote if added
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c.colorScheme.primary.withOpacity(0.15), c.colorScheme.surface],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.colorScheme.primary.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(Icons.format_quote, color: c.colorScheme.primary, size: 28),
                      Text('Tap to manage', style: TextStyle(fontSize: 10, color: c.colorScheme.primary)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_quote != null) ...[
                    Text(_quote!.text, style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic, height: 1.4)),
                    if (_quote!.author != null && _quote!.author!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text('— ${_quote!.author}', style: TextStyle(color: c.colorScheme.primary, fontWeight: FontWeight.bold)),
                      )
                    ]
                  ] else ...[
                    const Text('No quotes yet.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('Tap here to add your first quote!', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                  ]
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Stats Grid
          Row(
            children: [
              Expanded(child: _statCard('Tasks', '$_tasksDone/$_tasksTotal', Icons.checklist, Colors.blue, widget.onNavigateToTasks)),
              const SizedBox(width: 12),
              Expanded(child: _statCard('Math', '$_mathDone/15', Icons.calculate, Colors.green, () {})),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _statCard(
                'Next Exam',
                _nextExam != null ? '$_examDays Days' : 'None',
                Icons.school, Colors.deepOrange, () {},
              )),
              const SizedBox(width: 12),
              Expanded(child: _statCard(
                'Watching',
                _nextWatch != null ? _nextWatch!['title'] : 'None',
                Icons.movie, Colors.purple, () {},
              )),
            ],
          ),
        ],
      ),
    );
  }

  String _timeOfDay() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Morning';
    if (h < 17) return 'Afternoon';
    return 'Evening';
  }

  Widget _statCard(String title, String value, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
