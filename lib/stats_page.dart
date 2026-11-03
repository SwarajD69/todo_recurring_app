import 'package:flutter/material.dart';
import 'db.dart';
import 'models.dart';
import 'usage_helper.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  int _dayCount = 1;
  int _streak = 1;
  int _totalDone = 0;
  int _totalActive = 0;
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final dayCount = await UsageHelper.dayCount();
    final streak = await UsageHelper.streak();
    final db = await DB.db;
    final logs =
        await db.query('daily_log', orderBy: 'date DESC', limit: 90);
    final doneRes =
        await db.rawQuery('SELECT COUNT(*) as c FROM completions');
    final activeRes =
        await db.rawQuery('SELECT COUNT(*) as c FROM todos');
    setState(() {
      _dayCount = dayCount;
      _streak = streak;
      _logs = logs;
      _totalDone = (doneRes.first['c'] as int?) ?? 0;
      _totalActive = (activeRes.first['c'] as int?) ?? 0;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext c) {
    final last14 = List.generate(14, (i) {
      final d = DateTime.now().subtract(Duration(days: 13 - i));
      final ds = fmtDate(d);
      final match = _logs.where((l) => l['date'] == ds).toList();
      return {
        'date': d,
        'shown': match.isEmpty ? 0 : match.first['tasks_shown'] as int,
        'done': match.isEmpty ? 0 : match.first['tasks_done'] as int,
      };
    });
    final maxShown = last14
        .map((e) => e['shown'] as int)
        .fold(1, (a, b) => a > b ? a : b);

    return Scaffold(
      appBar: AppBar(title: const Text('My Progress')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(12), children: [
              Card(
                color: Theme.of(c).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    Text('Day $_dayCount',
                        style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(c)
                                .colorScheme
                                .onPrimaryContainer)),
                    Text('of using this app',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(c)
                                .colorScheme
                                .onPrimaryContainer)),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _miniStat(c, '🔥', 'Streak', '$_streak days'),
                        _miniStat(c, '✅', 'Done', '$_totalDone'),
                        _miniStat(c, '📋', 'Tasks', '$_totalActive'),
                      ],
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Last 14 days',
                  style:
                      TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    height: 200,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: last14.map((d) {
                        final shown = d['shown'] as int;
                        final done = d['done'] as int;
                        final barH = maxShown == 0
                            ? 0.0
                            : (shown / maxShown) * 150;
                        final doneH = shown == 0
                            ? 0.0
                            : (done / shown) * barH;
                        final dt = d['date'] as DateTime;
                        return Expanded(
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 2),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (shown > 0)
                                  Text('$done/$shown',
                                      style: const TextStyle(fontSize: 9)),
                                Container(
                                  height: barH,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      height: doneH,
                                      decoration: BoxDecoration(
                                        color: Colors.green,
                                        borderRadius:
                                            BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text('${dt.day}',
                                    style: const TextStyle(
                                        fontSize: 9,
                                        color: Colors.grey)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Daily log',
                  style:
                      TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 8),
              if (_logs.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                      'Open the Tasks tab on different days to build up history.',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                )
              else
                ..._logs.take(30).map((l) {
                  final shown = l['tasks_shown'] as int;
                  final done = l['tasks_done'] as int;
                  final pct = shown == 0
                      ? null
                      : (done * 100 / shown).toStringAsFixed(0);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 4),
                    child: ListTile(
                      dense: true,
                      leading: Text(l['date'] as String,
                          style: const TextStyle(
                              fontSize: 11, fontFamily: 'monospace')),
                      title: Text('$done / $shown done'),
                      trailing: Text(
                        pct == null ? '-' : '$pct%',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                }),
            ]),
    );
  }

  Widget _miniStat(BuildContext c, String icon, String label, String value) =>
      Column(children: [
        Text(icon, style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 10)),
      ]);
}
