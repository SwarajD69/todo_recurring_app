import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models.dart';
import '../db.dart';
import '../notification_helper.dart';

// ============================================================
// TOPIC DEFINITIONS
// ============================================================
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
  final String answer;   // canonical form to compare
  MathQuestion(this.prompt, this.answer);
}

class MathGen {
  final Random _r = Random();

  MathQuestion generate(String id) {
    switch (id) {
      case 'table':
        final a = 2 + _r.nextInt(29);
        final b = 2 + _r.nextInt(19);
        return MathQuestion('$a × $b', '${a * b}');
      case 'square':
        final n = 21 + _r.nextInt(130);
        return MathQuestion('$n²', '${n * n}');
      case 'sqrt':
        final n = 21 + _r.nextInt(130);
        return MathQuestion('√${n * n}', '$n');
      case 'cube':
        final n = 11 + _r.nextInt(15);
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
        // IBPS style: fractions that yield specific decimal percentages (like 14.28%, 42.86%, 62.5%, 83.33%)
        final fractions = <List<dynamic>>[
          [1, 7, '14.28'], [2, 7, '28.57'], [3, 7, '42.86'], [4, 7, '57.14'], [5, 7, '71.42'], [6, 7, '85.71'],
          [1, 8, '12.5'], [3, 8, '37.5'], [5, 8, '62.5'], [7, 8, '87.5'],
          [1, 6, '16.66'], [5, 6, '83.33'],
          [1, 3, '33.33'], [2, 3, '66.66'],
          [1, 9, '11.11'], [4, 9, '44.44'], [5, 9, '55.55'], [8, 9, '88.88']
        ];
        final f = fractions[_r.nextInt(fractions.length)];
        final multiplier = 10 + _r.nextInt(91); // 10 to 100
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
        if (type == 0) {
          // Format: a + b × c - d
          return MathQuestion('$a + $b × $c − $d', '${a + b * c - d}');
        } else if (type == 1) {
          // Format: a × b + c × d
          return MathQuestion('$a × $b + $c × $d', '${a * b + c * d}');
        } else {
          // Format: (a + b) × c − d
          return MathQuestion('($a + $b) × $c − $d', '${(a + b) * c - d}');
        }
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

// compare: trim, case-insensitive, allow "3 / 4", "3/4", "0.75"
bool _checkAnswer(String user, String correct) {
  String n(String s) => s.replaceAll(' ', '').toLowerCase();
  final u = n(user);
  final c = n(correct);
  if (u == c) return true;
  final ud = double.tryParse(u);
  if (ud == null) {
    // try evaluating "a/b"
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

// ============================================================
// MATH HOME — topic list with progress
// ============================================================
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
    final s = await DB.mathSummary();
    final done = await DB.todayCompletedTopics();
    setState(() { _summary = s; _doneToday = done; _loading = false; });
  }

  Future<void> _start(MathTopic t) async {
    if (_doneToday.contains(t.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Already done today. Come back tomorrow!')));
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
        IconButton(icon: const Icon(Icons.analytics_outlined),
          tooltip: 'Report', onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const MathReportPage()))),
      ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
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
                final acc = (sessions != null && totalQ != null && totalQ > 0)
                    ? '${(totalC! * 100 ~/ totalQ)}%'
                    : null;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: doneToday
                          ? Colors.green
                          : Theme.of(c).colorScheme.primaryContainer,
                      child: doneToday
                          ? const Icon(Icons.check, color: Colors.white, size: 20)
                          : Text('${i + 1}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    ),
                    title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      doneToday
                          ? 'Done today — come back tomorrow'
                          : sessions == null || sessions == 0
                              ? t.hint
                              : '$sessions× · acc $acc · best ${bestAvg}ms/q',
                      style: TextStyle(fontSize: 12,
                          color: doneToday ? Colors.green[700] : null),
                    ),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (sessions != null && sessions > 0)
                        IconButton(
                          icon: const Icon(Icons.show_chart, size: 20),
                          tooltip: 'Progress chart',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => MathProgressPage(topic: t)))),
                      Icon(doneToday ? Icons.lock_outline : Icons.play_arrow,
                          color: doneToday ? Colors.grey : null),
                    ]),
                    onTap: () => _start(t),
                  ),
                );
              }),
    );
  }
}

// ============================================================
// SESSION — 10 questions, immediate check
// ============================================================
class MathSessionPage extends StatefulWidget {
  final MathTopic topic;
  const MathSessionPage({super.key, required this.topic});
  @override State<MathSessionPage> createState() => _MathSessionPageState();
}

class _MathSessionPageState extends State<MathSessionPage> {
  final _gen = MathGen();
  int _secondsLeft = 300; // 5 minutes
  Timer? _timer;
  final _answerCtrl = TextEditingController();
  final _focus = FocusNode();
  late List<MathQuestion> _qs;
  final List<int> _times = [];
  int _idx = 0;
  int _correct = 0;
  DateTime _qStart = DateTime.now();
  DateTime _sessionStart = DateTime.now();
  bool _finished = false;
  String? _flash; // 'correct' | 'wrong' | null
  String? _lastWrong;
  bool _saving = false;

  @override void initState() {
    super.initState();
    _qs = List.generate(10, (_) => _gen.generate(widget.topic.id));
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
        _finish(); // Time's up!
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
    if (ok) _correct++;
    setState(() {
      _flash = ok ? 'correct' : 'wrong';
      _lastWrong = ok ? null : q.answer;
    });
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    _answerCtrl.clear();
    if (_idx + 1 >= _qs.length) {
      _finish();
    } else {
      setState(() {
        _idx++;
        _flash = null;
        _lastWrong = null;
        _qStart = DateTime.now();
      });
      _focus.requestFocus();
    }
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() { _finished = true; _saving = true; });
    final total = _times.fold(0, (a, b) => a + b);
    final avg = _times.isEmpty ? 0 : total ~/ _times.length;
    await DB.insertMathSession(
      topic: widget.topic.id,
      totalQuestions: _qs.length,
      correct: _correct,
      totalTimeMs: total,
      avgTimeMs: avg,
      startedAt: _sessionStart,
    );
    await NotificationHelper.syncAll(force: true);
    setState(() => _saving = false);
  }

  @override Widget build(BuildContext c) {
    if (_finished) return _summaryView(c);
    final q = _qs[_idx];
    final borderColor = _flash == 'correct' ? Colors.green
        : _flash == 'wrong' ? Colors.red : Colors.grey;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.topic.name} · ${_idx + 1}/10'),
            Text('Time: ${_secondsLeft ~/ 60}:${(_secondsLeft % 60).toString().padLeft(2, '0')}', style: TextStyle(color: _secondsLeft < 60 ? Colors.red : Colors.green, fontSize: 12)),
          ],
        ),
        actions: [
          Padding(padding: const EdgeInsets.only(right: 12),
            child: Center(child: Text('✓ $_correct', style: const TextStyle(fontSize: 14)))),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LinearProgressIndicator(value: _idx / 10, minHeight: 4),
            const SizedBox(height: 40),
            Text(q.prompt, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold)),
            const SizedBox(height: 40),
            TextField(
              controller: _answerCtrl,
              focusNode: _focus,
              keyboardType: TextInputType.text,
              autocorrect: false,
              enableSuggestions: false,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28),
              decoration: InputDecoration(
                hintText: 'answer',
                border: OutlineInputBorder(borderSide: BorderSide(color: borderColor, width: 2)),
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: borderColor, width: 2)),
                focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: borderColor, width: 3)),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            if (_flash != null)
              Text(
                _flash == 'correct' ? '✓ Correct' : '✗ Wrong — answer: $_lastWrong',
                style: TextStyle(
                  color: _flash == 'correct' ? Colors.green : Colors.red,
                  fontSize: 16, fontWeight: FontWeight.bold,
                ),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _flash == null ? _submit : null,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Submit (Enter)'),
            ),
            const SizedBox(height: 12),
            Text('Question time: ${(DateTime.now().difference(_qStart).inSeconds)}s',
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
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
      body: _saving
          ? const Center(child: CircularProgressIndicator())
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
                      _row('Total time', '${(total / 1000).toStringAsFixed(1)}s'),
                      _row('Avg per question', '${avg}ms'),
                      _row('Fastest', '${_times.reduce(min)}ms'),
                      _row('Slowest', '${_times.reduce(max)}ms'),
                    ]))),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(true),
                      icon: const Icon(Icons.check),
                      label: const Text('Done'),
                    ),
                    const SizedBox(height: 16),
                    const Text('✅ Session recorded. Come back tomorrow for a new attempt.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _row(String a, String b) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(a), Text(b, style: const TextStyle(fontWeight: FontWeight.bold)),
    ]),
  );
}


// ============================================================
// MATH PROGRESS — line chart of avg time & accuracy per session
// ============================================================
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
    final all = await DB.allMathSessions();
    final filtered = all.where((s) => s['topic'] == widget.topic.id).toList();
    filtered.sort((a, b) =>
        (a['started_at'] as String).compareTo(b['started_at'] as String));
    setState(() { _sessions = filtered; _loading = false; });
  }

  @override Widget build(BuildContext c) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.topic.name)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_sessions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.topic.name)),
        body: const Center(child: Padding(padding: EdgeInsets.all(32),
          child: Text('No sessions yet.\nStart a session first.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)))),
      );
    }

    final times = _sessions.map((s) => (s['avg_time_ms'] as int).toDouble()).toList();
    final accs = _sessions.map((s) {
      final t = s['total_questions'] as int;
      final ok = s['correct'] as int;
      return t == 0 ? 0.0 : ok * 100.0 / t;
    }).toList();
    final labels = _sessions.map((s) {
      final d = s['session_date'] as String;
      return d.length >= 10 ? d.substring(5) : d;
    }).toList();

    final bestTime = times.reduce((a, b) => a < b ? a : b).toInt();
    final worstTime = times.reduce((a, b) => a > b ? a : b).toInt();
    final bestAcc = accs.reduce((a, b) => a > b ? a : b);
    final latestAcc = accs.last;

    return Scaffold(
      appBar: AppBar(title: Text(widget.topic.name)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Avg time per question (ms)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            SizedBox(height: 200, child: CustomPaint(
              painter: _LineChartPainter(values: times, labels: labels, color: Colors.blue),
              size: Size.infinite,
            )),
          ],
        ))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Accuracy (%)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            SizedBox(height: 200, child: CustomPaint(
              painter: _LineChartPainter(values: accs, labels: labels,
                color: Colors.green, fixedMax: 100.0),
              size: Size.infinite,
            )),
          ],
        ))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Stats',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            _statRow('Sessions', '${_sessions.length}'),
            _statRow('Best avg time', '${bestTime}ms'),
            _statRow('Worst avg time', '${worstTime}ms'),
            _statRow('Best accuracy', '${bestAcc.toStringAsFixed(0)}%'),
            _statRow('Latest accuracy', '${latestAcc.toStringAsFixed(0)}%'),
            if (accs.length >= 2) _statRow('Trend', _trend(accs)),
          ],
        ))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Recent sessions',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            ..._sessions.reversed.take(20).map((s) {
              final t = s['total_questions'] as int;
              final ok = s['correct'] as int;
              final avg = s['avg_time_ms'] as int;
              final dt = s['session_date'] as String;
              final pct = t == 0 ? 0 : ok * 100 ~/ t;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(dt,
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'))),
                  Text('$ok/$t',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold,
                      color: pct >= 70 ? Colors.green : Colors.orange)),
                  const SizedBox(width: 12),
                  Text('${avg}ms',
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ]),
              );
            }),
          ],
        ))),
      ]),
    );
  }

  String _trend(List<double> accs) {
    if (accs.length < 4) return '—';
    final half = accs.length ~/ 2;
    final older = accs.sublist(0, half);
    final recent = accs.sublist(half);
    final avgOlder = older.reduce((a, b) => a + b) / older.length;
    final avgRecent = recent.reduce((a, b) => a + b) / recent.length;
    final diff = avgRecent - avgOlder;
    if (diff > 5) return '📈 Improving (+${diff.toStringAsFixed(0)}%)';
    if (diff < -5) return '📉 Declining (${diff.toStringAsFixed(0)}%)';
    return '➡️ Stable';
  }

  Widget _statRow(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(k), Text(v, style: const TextStyle(fontWeight: FontWeight.bold)),
    ]),
  );
}

class _LineChartPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final Color color;
  final double? fixedMax;

  _LineChartPainter({
    required this.values,
    required this.labels,
    required this.color,
    this.fixedMax,
  });

  @override
  void paint(Canvas canvas, Size size) {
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

    final axisPaint = Paint()
      ..color = Colors.grey.withOpacity(0.25)
      ..strokeWidth = 1;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dotPaint = Paint()..color = color..style = PaintingStyle.fill;
    final fillPaint = Paint()
      ..color = color.withOpacity(0.08)
      ..style = PaintingStyle.fill;

    for (var i = 0; i <= 4; i++) {
      final y = padT + chartH * i / 4;
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), axisPaint);
      final val = maxV - (range * i / 4);
      final tp = TextPainter(
        text: TextSpan(text: val.toInt().toString(),
          style: const TextStyle(color: Colors.grey, fontSize: 9)),
        textDirection: TextDirection.ltr,
      )..layout();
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
      for (var i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].dx, points[i].dy);
      }
      canvas.drawPath(linePath, linePaint);
    }

    for (final p in points) {
      canvas.drawCircle(p, 3.5, dotPaint);
    }

    final step = labels.length <= 5 ? 1 : (labels.length / 5).ceil();
    for (var i = 0; i < labels.length; i += step) {
      final x = padL + (chartW * i / denom);
      final tp = TextPainter(
        text: TextSpan(text: labels[i],
          style: const TextStyle(color: Colors.grey, fontSize: 8)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - padB + 4));
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) =>
    old.values != values || old.color != color || old.fixedMax != fixedMax;
}



// ============================================================
// MATH REPORT — daily / weekly / monthly comparison + bar chart
// ============================================================
class MathReportPage extends StatefulWidget {
  const MathReportPage({super.key});
  @override State<MathReportPage> createState() => _MathReportPageState();
}

class _MathReportPageState extends State<MathReportPage> {
  Map<String, dynamic> _today = {};
  Map<String, dynamic> _yesterday = {};
  Map<String, dynamic> _last7 = {};
  Map<String, dynamic> _prev7 = {};
  Map<String, dynamic> _last30 = {};
  Map<String, dynamic> _prev30 = {};
  List<Map<String, dynamic>> _daily = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final sevenAgo = today.subtract(const Duration(days: 6));
    final fourteenAgo = today.subtract(const Duration(days: 13));
    final thirtyAgo = today.subtract(const Duration(days: 29));
    final sixtyAgo = today.subtract(const Duration(days: 59));
    final t = await DB.mathAggregateRange(today, today);
    final y = await DB.mathAggregateRange(yesterday, yesterday);
    final l7 = await DB.mathAggregateRange(sevenAgo, today);
    final p7 = await DB.mathAggregateRange(fourteenAgo, sevenAgo.subtract(const Duration(days: 1)));
    final l30 = await DB.mathAggregateRange(thirtyAgo, today);
    final p30 = await DB.mathAggregateRange(sixtyAgo, thirtyAgo.subtract(const Duration(days: 1)));
    final daily = await DB.mathDailyStats(14);
    setState(() {
      _today = t; _yesterday = y; _last7 = l7; _prev7 = p7;
      _last30 = l30; _prev30 = p30; _daily = daily; _loading = false;
    });
  }

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Math Report')),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: const EdgeInsets.all(12), children: [
              _comparisonCard('Today vs Yesterday', _today, _yesterday),
              const SizedBox(height: 12),
              _comparisonCard('Last 7 days vs Previous 7', _last7, _prev7),
              const SizedBox(height: 12),
              _comparisonCard('Last 30 days vs Previous 30', _last30, _prev30),
              const SizedBox(height: 12),
              _chartCard(c),
            ]),
          ),
    );
  }

  Widget _comparisonCard(String title, Map<String, dynamic> cur, Map<String, dynamic> prev) {
    final curQ = (cur['questions'] as int?) ?? 0;
    final curAcc = (cur['accuracy'] as num? ?? 0).toDouble();
    final curAvg = (cur['avg_time_ms'] as int?) ?? 0;
    final prevQ = (prev['questions'] as int?) ?? 0;
    final prevAcc = (prev['accuracy'] as num? ?? 0).toDouble();
    final prevAvg = (prev['avg_time_ms'] as int?) ?? 0;
    final hasData = curQ > 0 || prevQ > 0;
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 8),
        if (!hasData)
          const Padding(padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No sessions in this period',
              style: TextStyle(color: Colors.grey, fontSize: 12)))
        else ...[
          _row('Questions', '$curQ',
            prevQ == 0 ? null : (curQ - prevQ), higherIsBetter: true),
          _row('Accuracy', '${curAcc.toStringAsFixed(0)}%',
            prevQ == 0 ? null : (curAcc - prevAcc),
            higherIsBetter: true, suffix: '%'),
          _row('Avg time', '${curAvg}ms',
            prevQ == 0 ? null : (curAvg - prevAvg),
            higherIsBetter: false, suffix: 'ms'),
        ],
      ],
    )));
  }

  Widget _row(String label, String value, num? delta,
      {required bool higherIsBetter, String suffix = ''}) {
    Color? deltaColor;
    String deltaStr = '—';
    if (delta != null && delta != 0) {
      final isImprovement = higherIsBetter ? delta > 0 : delta < 0;
      deltaColor = isImprovement ? Colors.green : Colors.red;
      final arrow = delta > 0 ? '▲' : '▼';
      final d = delta.abs() >= 10
          ? delta.abs().toStringAsFixed(0)
          : delta.abs().toStringAsFixed(1);
      deltaStr = '$arrow $d$suffix';
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(width: 12),
        SizedBox(width: 72,
          child: Text(deltaStr, textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12, color: deltaColor, fontWeight: FontWeight.bold))),
      ]),
    );
  }

  Widget _chartCard(BuildContext c) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final map = {for (var d in _daily) d['session_date'] as String: d};
    final days = List.generate(14, (i) {
      final d = today.subtract(Duration(days: 13 - i));
      final ds = fmtDate(d);
      final stat = map[ds];
      return {
        'day': d.day,
        'questions': (stat?['q'] as int?) ?? 0,
        'correct': (stat?['c'] as int?) ?? 0,
      };
    });
    final maxQ = days.map((d) => d['questions'] as int).fold(1, (a, b) => a > b ? a : b);

    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Daily questions — last 14 days',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 12),
        SizedBox(height: 170, child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: days.map((d) {
            final q = d['questions'] as int;
            final cor = d['correct'] as int;
            final h = maxQ == 0 ? 0.0 : (q / maxQ) * 110.0;
            final acc = q == 0 ? 0.0 : cor / q;
            final col = q == 0 ? Colors.grey.withOpacity(0.15)
              : acc >= 0.8 ? Colors.green
              : acc >= 0.5 ? Colors.orange
              : Colors.red;
            return Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (q > 0)
                    Text('$q', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Container(
                    height: h < 4 && q > 0 ? 4 : h,
                    decoration: BoxDecoration(
                      color: col,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${d['day']}', style: const TextStyle(fontSize: 9, color: Colors.grey)),
                ],
              ),
            ));
          }).toList(),
        )),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _legend(Colors.green, '≥80%'),
          const SizedBox(width: 12),
          _legend(Colors.orange, '50–79%'),
          const SizedBox(width: 12),
          _legend(Colors.red, '<50%'),
        ]),
      ],
    )));
  }

  Widget _legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 10, height: 10,
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(fontSize: 10)),
  ]);
}
