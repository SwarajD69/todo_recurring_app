import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../db.dart';
import '../notification_helper.dart';

String formatDuration(int ms) {
  if (ms < 1000) return '${ms}ms';
  final seconds = ms / 1000;
  if (seconds < 60) return '${seconds.toStringAsFixed(1)}s';
  final mins = (seconds / 60).floor();
  final remSec = (seconds % 60).round();
  if (mins < 60) return '${mins}m ${remSec}s';
  final hours = (mins / 60).floor();
  final remMin = mins % 60;
  return '${hours}h ${remMin}m';
}

class MathTopic {
  final String id;
  final String name;
  final String hint;
  const MathTopic(this.id, this.name, this.hint);
}

const _topics = <MathTopic>[
  MathTopic('table',   'Tables (1–30)',        'e.g. 7 × 8  → 56'),
  MathTopic('square',  'Squares (21–150)',     'e.g. 47²  → 2209'),
  MathTopic('sqrt',    'Square roots (21–150)','e.g. √529 → 23'),
  MathTopic('cube',    'Cubes (11–25)',        'e.g. 17³  → 4913'),
  MathTopic('cbrt',    'Cube roots (11–25)',   'e.g. ∛4913 → 17'),
  MathTopic('frac_add','Fraction +',           'e.g. 1/2 + 1/3 = 5/6'),
  MathTopic('frac_sub','Fraction −',           'e.g. 3/4 − 1/2 = 1/4'),
  MathTopic('frac_mul','Fraction ×',           'e.g. 2/3 × 3/5 = 2/5'),
  MathTopic('frac_div','Fraction ÷',           'e.g. 1/2 ÷ 1/4 = 2'),
  MathTopic('percent', 'Percentage',           'e.g. 15% of 240 = 36'),
  MathTopic('add',     'Addition (3+ digit)',  'e.g. 452 + 389 = 841'),
  MathTopic('sub',     'Subtraction (3+ digit)','e.g. 921 − 457 = 464'),
  MathTopic('simp',    'Simplification',       'e.g. 12 + 8 × 3 − 4 = 32'),
  MathTopic('mul',     'Multiplication',       'e.g. 234 × 17 = 3978'),
  MathTopic('div',     'Division',             'e.g. 741 ÷ 19 = 39'),
];

class MathQuestion {
  final String prompt;
  final String answer;
  MathQuestion(this.prompt, this.answer);
}

class MathGen {
  final Random _r = Random();
  
  // Generate a list of 10 UNIQUE questions for the session
  List<MathQuestion> generateSession(String id) {
    Set<String> seen = {};
    List<MathQuestion> result = [];
    
    while (result.length < 10) {
      MathQuestion q = _generateSingle(id);
      if (!seen.contains(q.prompt)) {
        seen.add(q.prompt);
        result.add(q);
      }
    }
    return result;
  }

  MathQuestion _generateSingle(String id) {
    switch (id) {
      case 'table':
        final a = 2 + _r.nextInt(29);
        final b = 2 + _r.nextInt(19);
        return MathQuestion('$a × $b', '${a * b}');
      case 'square':
        final n = 21 + _r.nextInt(130); // 21..150
        return MathQuestion('$n²', '${n * n}');
      case 'sqrt':
        final n = 21 + _r.nextInt(130);
        return MathQuestion('√${n * n}', '$n');
      case 'cube':
        final n = 11 + _r.nextInt(15);  // 11..25
        return MathQuestion('$n³', '${n * n * n}');
      case 'cbrt':
        final n = 11 + _r.nextInt(15);
        return MathQuestion('∛${n * n * n}', '$n');
      case 'frac_add':
        final b = 2 + _r.nextInt(8), d = 2 + _r.nextInt(8);
        final a = 1 + _r.nextInt(b * 2), e = 1 + _r.nextInt(d * 2);
        return MathQuestion('$a/$b + $e/$d', _simpFrac(a * d + e * b, b * d));
      case 'frac_sub':
        var b = 2 + _r.nextInt(8), d = 2 + _r.nextInt(8);
        var a = 1 + _r.nextInt(b * 3), e = 1 + _r.nextInt(d * 2);
        if (a * d < e * b) { final t = a; a = e; e = t; final t2 = b; b = d; d = t2; }
        return MathQuestion('$a/$b − $e/$d', _simpFrac(a * d - e * b, b * d));
      case 'frac_mul':
        final b = 2 + _r.nextInt(8), d = 2 + _r.nextInt(8);
        final a = 1 + _r.nextInt(b), e = 1 + _r.nextInt(d);
        return MathQuestion('$a/$b × $e/$d', _simpFrac(a * e, b * d));
      case 'frac_div':
        final b = 2 + _r.nextInt(8), d = 2 + _r.nextInt(8);
        final a = 1 + _r.nextInt(b), e = 1 + _r.nextInt(d);
        return MathQuestion('$a/$b ÷ $e/$d', _simpFrac(a * d, b * e));
      case 'percent':
        final fractions = <List<dynamic>>[
          [1, 7, '14.28'], [2, 7, '28.57'], [3, 7, '42.86'], [4, 7, '57.14'], [5, 7, '71.42'], [6, 7, '85.71'],
          [1, 8, '12.5'], [3, 8, '37.5'], [5, 8, '62.5'], [7, 8, '87.5'],
          [1, 6, '16.66'], [5, 6, '83.33'],
          [1, 3, '33.33'], [2, 3, '66.66'],
          [1, 9, '11.11'], [4, 9, '44.44'], [5, 9, '55.55'], [8, 9, '88.88']
        ];
        final f = fractions[_r.nextInt(fractions.length)];
        final multiplier = 10 + _r.nextInt(91);
        final total = (f[1] as int) * multiplier;
        final ans = (f[0] as int) * multiplier;
        return MathQuestion('${f[2]}% of $total', '$ans');
      case 'add':
        final a = 100 + _r.nextInt(900), b = 100 + _r.nextInt(900);
        return MathQuestion('$a + $b', '${a + b}');
      case 'sub':
        var a = 100 + _r.nextInt(900), b = 100 + _r.nextInt(900);
        if (a < b) { final t = a; a = b; b = t; }
        return MathQuestion('$a − $b', '${a - b}');
      case 'simp':
        final type = _r.nextInt(3);
        final a = 5 + _r.nextInt(15);
        final b = 2 + _r.nextInt(12);
        final c = 2 + _r.nextInt(9);
        final d = 2 + _r.nextInt(10);
        if (type == 0) return MathQuestion('$a + $b × $c − $d', '${a + b * c - d}');
        if (type == 1) return MathQuestion('$a × $b + $c × $d', '${a * b + c * d}');
        return MathQuestion('($a + $b) × $c − $d', '${(a + b) * c - d}');
      case 'mul':
        final a = 100 + _r.nextInt(900), b = 11 + _r.nextInt(89);
        return MathQuestion('$a × $b', '${a * b}');
      case 'div':
        final q = 10 + _r.nextInt(90), r = 11 + _r.nextInt(89);
        return MathQuestion('${q * r} ÷ $r', '$q');
      default:
        return MathQuestion('1 + 1', '2');
    }
  }

  String _simpFrac(int n, int d) {
    if (d == 0) return '0';
    if (n == 0) return '0';
    final g = _gcd(n.abs(), d.abs());
    final nn = n ~/ g, dd = d ~/ g;
    return dd == 1 ? '$nn' : '$nn/$dd';
  }

  int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);
}

bool _checkAnswer(String user, String correct) {
  String n(String s) => s.replaceAll(' ', '').toLowerCase();
  final u = n(user);
  final c = n(correct);
  if (u == c) return true;
  final ud = double.tryParse(u);
  if (ud == null) {
    final parts = u.split('/');
    if (parts.length == 2) {
      final a = double.tryParse(parts[0]), b = double.tryParse(parts[1]);
      if (a != null && b != null && b != 0) {
        final cd = double.tryParse(c);
        if (cd != null) return (a / b - cd).abs() < 0.001;
      }
    }
  } else {
    final cd = double.tryParse(c);
    if (cd != null && (ud - cd).abs() < 0.001) return true;
    final parts = c.split('/');
    if (parts.length == 2) {
      final a = double.tryParse(parts[0]), b = double.tryParse(parts[1]);
      if (a != null && b != null && b != 0) return (ud - a / b).abs() < 0.001;
    }
  }
  return false;
}

// ============================================
// MATH HOME
// ============================================
class MathPage extends StatefulWidget {
  const MathPage({super.key});
  @override State<MathPage> createState() => _MathPageState();
}

class _MathPageState extends State<MathPage> {
  Map<String, Map<String, dynamic>> _summary = {};
  Set<String> _doneToday = {};
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await DB.pruneOldMathData(); // Auto-delete data older than 7 days
      _summary = await DB.mathSummary();
      _doneToday = await DB.todayCompletedTopics();
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _startSmartPractice() async {
    final rawBreakdown = await DB.getMathTopicBreakdown();
    final breakdown = List<Map<String, dynamic>>.from(rawBreakdown);
    if (breakdown.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Play a few topics first to find your weakness!')));
      return;
    }
    
    // Sort by accuracy ascending (lowest first)
    breakdown.sort((a, b) {
      final accA = (a['q'] as int) == 0 ? 0 : (a['c'] as int) / (a['q'] as int);
      final accB = (b['q'] as int) == 0 ? 0 : (b['c'] as int) / (b['q'] as int);
      return accA.compareTo(accB);
    });

    final weakestId = breakdown.first['topic'] as String;
    final topic = _topics.firstWhere((t) => t.id == weakestId, orElse: () => _topics.first);
    
    if (_doneToday.contains(topic.id)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You already practiced your weakest topic today!')));
      return;
    }
    
    await _start(topic);
  }

  Future<void> _start(MathTopic t) async {
    if (_doneToday.contains(t.id)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Already done today. Come back tomorrow!')));
      return;
    }
    final finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MathSessionPage(topic: t)),
    );
    if (finished == true) _load();
  }

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Speed Math'), actions: [
        IconButton(icon: const Icon(Icons.analytics_outlined), tooltip: 'Report', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MathReportPage()))),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              // Smart Practice Button
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.purple.withOpacity(0.15),
                      foregroundColor: Colors.purple,
                      minimumSize: const Size.fromHeight(50)
                    ),
                    onPressed: _startSmartPractice,
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Smart Practice (Weakest Topic)', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: _topics.length,
                  itemBuilder: (_, i) {
              final t = _topics[i];
              final sum = _summary[t.id];
              final sessions = sum?['sessions'] as int?;
              final totalQ = sum?['total_q'] as int?;
              final totalC = sum?['total_correct'] as int?;
              final bestAvg = sum?['best_avg_ms'] as int?;
              final doneToday = _doneToday.contains(t.id);
              final acc = (sessions != null && totalQ != null && totalQ > 0) ? '${(totalC! * 100 ~/ totalQ)}%' : null;
              
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: doneToday ? Colors.green : Theme.of(c).colorScheme.primaryContainer,
                    child: doneToday ? const Icon(Icons.check, color: Colors.white, size: 20) : Text('${i + 1}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  ),
                  title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    doneToday ? 'Done today — come back tomorrow'
                    : sessions == null || sessions == 0 ? t.hint
                    : '$sessions× · acc $acc · best ${formatDuration(bestAvg ?? 0)}/q',
                    style: TextStyle(fontSize: 12, color: doneToday ? Colors.green[700] : null),
                  ),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (sessions != null && sessions > 0)
                      IconButton(icon: const Icon(Icons.show_chart, size: 20), tooltip: 'Progress chart', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MathProgressPage(topic: t)))),
                    Icon(doneToday ? Icons.lock_outline : Icons.play_arrow, color: doneToday ? Colors.grey : null),
                  ]),
                  onTap: () => _start(t),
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

// ============================================
// MATH SESSION (The Test)
// ============================================
class MathSessionPage extends StatefulWidget {
  final MathTopic topic;
  const MathSessionPage({super.key, required this.topic});
  @override State<MathSessionPage> createState() => _MathSessionPageState();
}

class _MathSessionPageState extends State<MathSessionPage> {
  final _gen = MathGen();
  final _answerCtrl = TextEditingController();
  final _focus = FocusNode();
  late List<MathQuestion> _qs;
  final List<int> _times = [];
  final List<Map<String, dynamic>> _questionLog = [];
  int _idx = 0;
  int _correct = 0;
  DateTime _qStart = DateTime.now();
  DateTime _sessionStart = DateTime.now();
  bool _finished = false;
  String? _flash;
  String? _lastWrong;
  bool _saving = false;

  int _secondsLeft = 300; // 5 minutes
  Timer? _timer;

  @override void initState() {
    super.initState();
    _qs = _gen.generateSession(widget.topic.id); // Unique questions
    _qStart = DateTime.now();
    _sessionStart = DateTime.now();
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      } else {
        _timer?.cancel();
        _finish();
      }
    });
  }

  @override void dispose() {
    _timer?.cancel();
    _answerCtrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_finished) return;
    final user = _answerCtrl.text.trim();
    if (user.isEmpty) return;
    final q = _qs[_idx];
    final elapsed = DateTime.now().difference(_qStart).inMilliseconds;
    _times.add(elapsed);
    final ok = _checkAnswer(user, q.answer);
    if (ok) {
      _correct++;
      HapticFeedback.lightImpact(); // Success vibration
    } else {
      HapticFeedback.heavyImpact(); // Error vibration
    }
    _questionLog.add({'question': q.prompt, 'correct': q.answer, 'user': user, 'isCorrect': ok, 'timeMs': elapsed});
    
    setState(() { _flash = ok ? 'correct' : 'wrong'; _lastWrong = ok ? null : q.answer; });
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    _answerCtrl.clear();
    
    if (_idx + 1 >= _qs.length) {
      _finish();
    } else {
      setState(() { _idx++; _flash = null; _lastWrong = null; _qStart = DateTime.now(); });
      _focus.requestFocus();
    }
  }

  Future<void> _finish() async {
    if (_finished) return;
    _timer?.cancel();
    setState(() { _finished = true; _saving = true; });
    final total = _times.fold(0, (a, b) => a + b);
    final avg = _times.isEmpty ? 0 : total ~/ _times.length;
    
    try {
      await DB.insertMathSession(
        topic: widget.topic.id, totalQuestions: _qs.length, correct: _correct,
        totalTimeMs: total, avgTimeMs: avg, startedAt: _sessionStart, questionLogs: _questionLog,
      );
      await NotificationHelper.syncAll(force: true);
    } catch (e) {
      print('Math save error: $e');
    }
    if (mounted) setState(() => _saving = false);
  }

  @override Widget build(BuildContext c) {
    if (_finished) return _summaryView(c);
    final q = _qs[_idx];
    final borderColor = _flash == 'correct' ? Colors.green : _flash == 'wrong' ? Colors.red : Colors.grey;
    
    return Scaffold(
      appBar: AppBar(title: Text('${widget.topic.name} · ${_idx + 1}/10')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Big Timer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: _secondsLeft < 60 ? Colors.red.withOpacity(0.1) : Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: _secondsLeft < 60 ? Colors.red : Colors.blue),
              ),
              child: Text(
                '${_secondsLeft ~/ 60}:${(_secondsLeft % 60).toString().padLeft(2, '0')}',
                style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: _secondsLeft < 60 ? Colors.red : Colors.blue),
              ),
            ),
            const SizedBox(height: 40),
            Text(q.prompt, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold)),
            const SizedBox(height: 40),
            TextField(
              controller: _answerCtrl, focusNode: _focus,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 28),
              decoration: InputDecoration(
                hintText: 'answer',
                border: OutlineInputBorder(borderSide: BorderSide(color: borderColor, width: 2)),
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: borderColor, width: 2)),
                focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: borderColor, width: 3)),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            if (_flash != null) Text(_flash == 'correct' ? '✓ Correct' : '✗ Wrong — answer: $_lastWrong', style: TextStyle(color: _flash == 'correct' ? Colors.green : Colors.red, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: _flash == null ? _submit : null, icon: const Icon(Icons.arrow_forward), label: const Text('Submit (Enter)')),
          ],
        ),
      ),
    );
  }

  Widget _summaryView(BuildContext c) {
    final total = _times.fold(0, (a, b) => a + b);
    final avg = _times.isEmpty ? 0 : total ~/ _times.length;
    final pct = (_correct * 100 / _qs.length).round();
    final color = pct >= 80 ? Colors.green : pct >= 50 ? Colors.orange : Colors.red;
    
    return Scaffold(
      appBar: AppBar(title: Text('${widget.topic.name} — Result')),
      body: _saving ? const Center(child: CircularProgressIndicator())
        : Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$pct%', style: TextStyle(fontSize: 72, fontWeight: FontWeight.bold, color: color)),
                  Text('$_correct / ${_qs.length} correct', style: const TextStyle(fontSize: 18)),
                  const SizedBox(height: 24),
                  Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
                    _row('Total time', formatDuration(total)),
                    _row('Avg per question', formatDuration(avg)),
                    _row('Fastest', formatDuration(_times.reduce(min))),
                    _row('Slowest', formatDuration(_times.reduce(max))),
                  ]))),
                  const SizedBox(height: 24),
                  if (_correct < _qs.length)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                      onPressed: () => _showMistakes(c),
                      icon: const Icon(Icons.error_outline, color: Colors.red),
                      label: const Text('Review Mistakes', style: TextStyle(color: Colors.red)),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    onPressed: () => Navigator.of(context).pop(true), 
                    icon: const Icon(Icons.check), 
                    label: const Text('Done')
                  ),
                  const SizedBox(height: 16),
                  const Text('✅ Session recorded. Come back tomorrow for a new attempt.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          ),
    );
  }

  void _showMistakes(BuildContext context) {
    final mistakes = _questionLog.where((l) => l['isCorrect'] == false).toList();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mistakes Review', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: mistakes.length,
                itemBuilder: (c, i) => Card(
                  color: Colors.red.withOpacity(0.05),
                  child: ListTile(
                    leading: const Icon(Icons.cancel, color: Colors.red),
                    title: Text(mistakes[i]['question'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your answer: ${mistakes[i]['user']}', style: const TextStyle(color: Colors.red)),
                        Text('Correct answer: ${mistakes[i]['correct']}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
        ),
      ),
    );
  }

  Widget _row(String a, String b) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(a), Text(b, style: const TextStyle(fontWeight: FontWeight.bold))]));
}

// ============================================
// MATH PROGRESS (Per Topic Chart)
// ============================================
class MathProgressPage extends StatefulWidget {
  final MathTopic topic;
  const MathProgressPage({super.key, required this.topic});
  @override State<MathProgressPage> createState() => _MathProgressPageState();
}

class _MathProgressPageState extends State<MathProgressPage> {
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final all = await DB.allMathSessions();
      final filtered = all.where((s) => s['topic'] == widget.topic.id).toList();
      filtered.sort((a, b) => (a['started_at'] as String).compareTo(b['started_at'] as String));
      _sessions = filtered;
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  @override Widget build(BuildContext c) {
    if (_loading) return Scaffold(appBar: AppBar(title: Text(widget.topic.name)), body: const Center(child: CircularProgressIndicator()));
    if (_sessions.isEmpty) return Scaffold(appBar: AppBar(title: Text(widget.topic.name)), body: const Center(child: Text('No sessions yet. Play once to see stats!')));

    // Calculate Stats
    int totalQ = 0;
    int totalC = 0;
    int fastest = 999999;
    for (var s in _sessions) {
      totalQ += (s['total_questions'] as int);
      totalC += (s['correct'] as int);
      final avg = s['avg_time_ms'] as int;
      if (avg < fastest) fastest = avg;
    }
    final overallAcc = totalQ == 0 ? 0.0 : totalC * 100.0 / totalQ;

    return Scaffold(
      appBar: AppBar(title: Text(widget.topic.name)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        
        // Header Stats Card
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(children: [Text('${_sessions.length}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)), const Text('Sessions', style: TextStyle(fontSize: 11))]),
                Container(width: 1, height: 40, color: Colors.white24),
                Column(children: [Text('${overallAcc.toStringAsFixed(0)}%', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)), const Text('Overall Acc', style: TextStyle(fontSize: 11))]),
                Container(width: 1, height: 40, color: Colors.white24),
                Column(children: [Text(formatDuration(fastest), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), const Text('Fastest', style: TextStyle(fontSize: 11))]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Recent Sessions List
        const Text('Recent Sessions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        ..._sessions.reversed.take(15).map((s) {
          final isPass = (s['correct'] as int) >= (s['total_questions'] as int) * 0.5;
          final totalTime = formatDuration(s['total_time_ms'] as int);
          
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: isPass ? Colors.green : Colors.red,
                child: Text('${s['correct']}/${s['total_questions']}', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              title: Text(DateFormat('EEEE, d MMM · h:mm a').format(DateTime.parse(s['started_at'])), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text('Total Time: $totalTime', style: const TextStyle(color: Colors.grey, fontSize: 12)),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MathSessionDetailPage(sessionId: s['id'], topicName: widget.topic.name))),
            ),
          );
        }),
      ]),
    );
  }
}

class MathReportPage extends StatefulWidget {
  const MathReportPage({super.key});
  @override State<MathReportPage> createState() => _MathReportPageState();
}

class _MathReportPageState extends State<MathReportPage> {
  Map<String, dynamic> _allTime = {};
  List<Map<String, dynamic>> _topicBreakdown = [];
  Map<String, dynamic> _today = {}, _yesterday = {}, _last7 = {}, _prev7 = {};
  List<Map<String, dynamic>> _daily = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sevenAgo = today.subtract(const Duration(days: 6));
    final fourteenAgo = today.subtract(const Duration(days: 13));
    try {
      _today = await DB.mathAggregateRange(today, today);
      _yesterday = await DB.mathAggregateRange(today.subtract(const Duration(days: 1)), today.subtract(const Duration(days: 1)));
      _allTime = await DB.getMathAllTimeStats();
      _topicBreakdown = await DB.getMathTopicBreakdown();
      _last7 = await DB.mathAggregateRange(sevenAgo, today);
      _prev7 = await DB.mathAggregateRange(fourteenAgo, sevenAgo.subtract(const Duration(days: 1)));
      _daily = await DB.mathDailyStats(14);
    } catch (e) {}
    setState(() => _loading = false);
  }

  @override Widget build(BuildContext c) {
    final q = _allTime['questions'] as int? ?? 0;
    final cAns = _allTime['correct'] as int? ?? 0;
    final acc = _allTime['accuracy'] as double? ?? 0.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Math Report')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(12), children: [
            // Big Stats Card
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Column(children: [Text('$q', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)), const Text('Questions', style: TextStyle(fontSize: 12))]),
                    Container(width: 1, height: 40, color: Colors.white24),
                    Column(children: [Text('$cAns', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)), const Text('Correct', style: TextStyle(fontSize: 12))]),
                    Container(width: 1, height: 40, color: Colors.white24),
                    Column(children: [Text('${acc.toStringAsFixed(0)}%', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)), const Text('Accuracy', style: TextStyle(fontSize: 12))]),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            
            // Today vs Yesterday
            _comparisonCard('Today vs Yesterday', _today, _yesterday),
            const SizedBox(height: 12),

            // 7-Day Comparison
            _comparisonCard('Last 7 days vs Previous 7', _last7, _prev7),
            const SizedBox(height: 12),
            
            // 14-Day Chart
            _chartCard(c),
            const SizedBox(height: 12),

            // Topic Breakdown
            const Text('All-Time Topic Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            ..._topicBreakdown.map((t) {
              final name = _topics.firstWhere((topic) => topic.id == t['topic'], orElse: () => const MathTopic('', 'Unknown', '')).name;
              final tq = t['q'] as int;
              final tc = t['c'] as int;
              final tAcc = tq == 0 ? 0.0 : tc * 100.0 / tq;
              final color = tAcc >= 80 ? Colors.green : tAcc >= 50 ? Colors.orange : Colors.red;
              
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: tAcc / 100, backgroundColor: color.withOpacity(0.2), valueColor: AlwaysStoppedAnimation(color), minHeight: 6),
                  ]),
                  trailing: Text('${tAcc.toStringAsFixed(0)}%', style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 16)),
                ),
              );
            }),
          ])),
    );
  }

  Widget _comparisonCard(String title, Map<String, dynamic> cur, Map<String, dynamic> prev) {
    final curQ = (cur['questions'] as int?) ?? 0;
    final curAcc = (cur['accuracy'] as num? ?? 0).toDouble();
    final curAvg = (cur['avg_time_ms'] as int?) ?? 0;
    final curTime = (cur['time_ms'] as int?) ?? 0;
    final prevQ = (prev['questions'] as int?) ?? 0;
    final prevAcc = (prev['accuracy'] as num? ?? 0).toDouble();
    final prevAvg = (prev['avg_time_ms'] as int?) ?? 0;
    final prevTime = (prev['time_ms'] as int?) ?? 0;
    final hasData = curQ > 0 || prevQ > 0;
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      const SizedBox(height: 8),
      if (!hasData) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No sessions in this period', style: TextStyle(color: Colors.grey, fontSize: 12)))
      else ...[
        _row('Questions', '$curQ', prevQ == 0 ? null : (curQ - prevQ), higherIsBetter: true),
        _row('Accuracy', '${curAcc.toStringAsFixed(0)}%', prevQ == 0 ? null : (curAcc - prevAcc), higherIsBetter: true, suffix: '%'),
        _row('Total time', formatDuration(curTime), prevQ == 0 ? null : (curTime - prevTime), higherIsBetter: false),
        _row('Avg time', formatDuration(curAvg), prevQ == 0 ? null : (curAvg - prevAvg), higherIsBetter: false),
      ],
    ])));
  }

  Widget _row(String label, String value, num? delta, {required bool higherIsBetter, String suffix = ''}) {
    Color? deltaColor;
    String deltaStr = '—';
    if (delta != null && delta != 0) {
      final isImprovement = higherIsBetter ? delta > 0 : delta < 0;
      deltaColor = isImprovement ? Colors.green : Colors.red;
      final arrow = delta > 0 ? '▲' : '▼';
      final d = delta.abs() >= 10 ? delta.abs().toStringAsFixed(0) : delta.abs().toStringAsFixed(1);
      deltaStr = '$arrow $d$suffix';
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      const SizedBox(width: 12),
      SizedBox(width: 72, child: Text(deltaStr, textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: deltaColor, fontWeight: FontWeight.bold))),
    ]));
  }

  Widget _chartCard(BuildContext c) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final map = {for (var d in _daily) d['session_date'] as String: d};
    final days = List.generate(14, (i) {
      final d = today.subtract(Duration(days: 13 - i));
      final ds = DateFormat('yyyy-MM-dd').format(d);
      final stat = map[ds];
      return {'day': d.day, 'questions': (stat?['q'] as int?) ?? 0, 'correct': (stat?['c'] as int?) ?? 0};
    });
    final maxQ = days.map((d) => d['questions'] as int).fold(1, (a, b) => a > b ? a : b);

    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Daily questions — last 14 days', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      const SizedBox(height: 12),
      SizedBox(height: 170, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: days.map((d) {
        final q = d['questions'] as int;
        final cor = d['correct'] as int;
        final h = maxQ == 0 ? 0.0 : (q / maxQ) * 110.0;
        final acc = q == 0 ? 0.0 : cor / q;
        final col = q == 0 ? Colors.grey.withOpacity(0.15) : acc >= 0.8 ? Colors.green : acc >= 0.5 ? Colors.orange : Colors.red;
        return Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (q > 0) Text('$q', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Container(height: h < 4 && q > 0 ? 4 : h, decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(3))),
          const SizedBox(height: 4),
          Text('${d['day']}', style: const TextStyle(fontSize: 9, color: Colors.grey)),
        ])));
      }).toList())),
    ])));
  }
}

// ============================================
// MATH HISTORY (Last 7 Days, Grouped by Date)
// ============================================
class MathHistoryPage extends StatefulWidget {
  const MathHistoryPage({super.key});
  @override State<MathHistoryPage> createState() => _MathHistoryPageState();
}

class _MathHistoryPageState extends State<MathHistoryPage> {
  Map<String, List<Map<String, dynamic>>> _grouped = {};
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final db = await DB.db;
      final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
      final sessions = await db.query('math_sessions', where: 'session_date >= ?', whereArgs: [DateFormat('yyyy-MM-dd').format(sevenDaysAgo)], orderBy: 'started_at DESC');
      
      final Map<String, List<Map<String, dynamic>>> grouped = {};
      for (var s in sessions) {
        final date = (s['session_date'] as String);
        grouped.putIfAbsent(date, () => []).add(s);
      }
      setState(() { _grouped = grouped; _loading = false; });
    } catch (e) { if (mounted) setState(() => _loading = false); }
  }

  String _topicName(String id) => _topics.firstWhere((t) => t.id == id, orElse: () => const MathTopic('', 'Unknown', '')).name;

  @override Widget build(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(title: const Text('History')), body: const Center(child: CircularProgressIndicator()));
    
    return Scaffold(
      appBar: AppBar(title: const Text('Session History (7 Days)')),
      body: _grouped.isEmpty ? const Center(child: Text('No sessions in the last 7 days.'))
        : ListView(
            padding: const EdgeInsets.all(12),
            children: _grouped.entries.map((entry) {
              final date = DateTime.parse(entry.key);
              final title = DateFormat('EEEE, d MMM').format(date);
              
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${entry.value.length} sessions'),
                  children: entry.value.map((s) {
                    final isPass = (s['correct'] as int) >= (s['total_questions'] as int) * 0.5;
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        backgroundColor: isPass ? Colors.green : Colors.red,
                        child: Text('${s['correct']}/${s['total_questions']}', style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                      title: Text(_topicName(s['topic'])),
                      subtitle: Text(formatDuration(s['total_time_ms'])),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MathSessionDetailPage(sessionId: s['id'], topicName: _topicName(s['topic'])))),
                    );
                  }).toList(),
                ),
              );
            }).toList(),
          ),
    );
  }
}

// ============================================
// MATH SESSION DETAIL
// ============================================
class MathSessionDetailPage extends StatefulWidget {
  final int sessionId;
  final String topicName;
  const MathSessionDetailPage({super.key, required this.sessionId, required this.topicName});
  @override State<MathSessionDetailPage> createState() => _MathSessionDetailPageState();
}

class _MathSessionDetailPageState extends State<MathSessionDetailPage> {
  List<Map<String, dynamic>> _details = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try { _details = await DB.getMathSessionDetails(widget.sessionId); } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.topicName)),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _details.isEmpty ? const Center(child: Text('No details found.'))
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _details.length,
            itemBuilder: (_, i) {
              final d = _details[i];
              final isCorrect = d['is_correct'] == 1;
              final qText = d['question']?.toString() ?? 'Unknown';
              final uAns = d['user_answer']?.toString() ?? '-';
              final cAns = d['correct_answer']?.toString() ?? '-';
              final tMs = (d['time_ms'] as num?)?.toInt() ?? 0;
              
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: isCorrect ? Colors.green.withOpacity(0.05) : Colors.red.withOpacity(0.05),
                child: ListTile(
                  leading: Icon(isCorrect ? Icons.check_circle : Icons.cancel, color: isCorrect ? Colors.green : Colors.red),
                  title: Text(qText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const SizedBox(height: 4),
                    Text('Your answer: $uAns', style: TextStyle(color: isCorrect ? Colors.green : Colors.red)),
                    if (!isCorrect) Text('Correct answer: $cAns', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                    Text('Time: ${formatDuration(tMs)}', style: const TextStyle(color: Colors.grey, fontSize: 11)),
                  ]),
                ),
              );
            },
          ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final Color color;
  final double? fixedMax;
  _LineChartPainter({required this.values, required this.labels, required this.color, this.fixedMax});

  @override void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const padL = 36.0, padR = 8.0, padT = 8.0, padB = 24.0;
    final chartW = size.width - padL - padR;
    final chartH = size.height - padT - padB;
    if (chartW <= 0 || chartH <= 0) return;

    final maxRaw = values.reduce((a, b) => a > b ? a : b);
    final minRaw = values.reduce((a, b) => a < b ? a : b);
    final maxV = fixedMax ?? (maxRaw * 1.15);
    final minV = fixedMax != null ? 0.0 : (minRaw * 0.85);
    final range = (maxV - minV).abs() < 0.001 ? 1.0 : (maxV - minV);

    final axisPaint = Paint()..color = Colors.grey.withOpacity(0.25)..strokeWidth = 1;
    final linePaint = Paint()..color = color..strokeWidth = 2.5..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final dotPaint = Paint()..color = color..style = PaintingStyle.fill;
    final fillPaint = Paint()..color = color.withOpacity(0.08)..style = PaintingStyle.fill;

    for (var i = 0; i <= 4; i++) {
      final y = padT + chartH * i / 4;
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), axisPaint);
      final val = maxV - (range * i / 4);
      final tp = TextPainter(text: TextSpan(text: val.toInt().toString(), style: const TextStyle(color: Colors.grey, fontSize: 9)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(padL - tp.width - 4, y - 6));
    }

    final denom = values.length > 1 ? (values.length - 1) : 1;
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = padL + (chartW * i / denom);
      final y = padT + chartH - ((values[i] - minV) / range) * chartH;
      points.add(Offset(x, y));
    }

    if (points.length > 1) {
      final fillPath = Path()..moveTo(points[0].dx, padT + chartH);
      for (final p in points) fillPath.lineTo(p.dx, p.dy);
      fillPath.lineTo(points.last.dx, padT + chartH);
      fillPath.close();
      canvas.drawPath(fillPath, fillPaint);

      final linePath = Path()..moveTo(points[0].dx, points[0].dy);
      for (var i = 1; i < points.length; i++) linePath.lineTo(points[i].dx, points[i].dy);
      canvas.drawPath(linePath, linePaint);
    }

    for (final p in points) canvas.drawCircle(p, 3.5, dotPaint);

    final step = labels.length <= 5 ? 1 : (labels.length / 5).ceil();
    for (var i = 0; i < labels.length; i += step) {
      final x = padL + (chartW * i / denom);
      final tp = TextPainter(text: TextSpan(text: labels[i], style: const TextStyle(color: Colors.grey, fontSize: 8)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - padB + 4));
    }
  }

  @override bool shouldRepaint(covariant _LineChartPainter old) => old.values != values || old.color != color || old.fixedMax != fixedMax;
}
