import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../db.dart';

class MocksPage extends StatefulWidget {
  const MocksPage({super.key});
  @override State<MocksPage> createState() => _MocksPageState();
}

class _MocksPageState extends State<MocksPage> {
  List<MockTest> _mocks = []; bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final m = await DB.allMocks();
    setState(() { _mocks = m; _loading = false; });
  }
  Future<void> _add() async {
    final created = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      builder: (_) => const AddMockSheet());
    if (created == true) _load();
  }
  Future<void> _delete(MockTest m) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete this mock result?'),
      content: Text('${m.testName} (${m.testDate})'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ]));
    if (ok == true) { await DB.deleteMock(m.id); _load(); }
  }
  Color _color(double pct) => pct >= 0.75 ? Colors.green : pct >= 0.5 ? Colors.orange : Colors.red;

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mock Tests'), actions: [
        IconButton(icon: const Icon(Icons.analytics_outlined), tooltip: 'Analysis',
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MockAnalysisScreen()));
            _load();
          }),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _mocks.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32),
              child: Text('No mocks yet.\nTap + to log your first mock test.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
          : ListView.builder(padding: const EdgeInsets.only(bottom: 100), itemCount: _mocks.length,
              itemBuilder: (_, i) {
                final m = _mocks[i];
                final pct = (m.percentage * 100).toStringAsFixed(1);
                return Card(margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _color(m.percentage).withOpacity(0.2),
                      child: Text('$pct%', style: TextStyle(color: _color(m.percentage), fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    title: Text(m.testName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m.typeLabel} · ${m.scopeLabel}', style: const TextStyle(fontSize: 12)),
                      Text('${m.testDate} · ${m.marksObtained.toStringAsFixed(m.marksObtained % 1 == 0 ? 0 : 1)} / ${m.totalMarks.toStringAsFixed(m.totalMarks % 1 == 0 ? 0 : 1)}'
                        '${m.timeMinutes != null ? " · ${m.timeMinutes} min" : ""}',
                        style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ]),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => _delete(m)),
                  ));
              }),
      floatingActionButton: FloatingActionButton(
        heroTag: 'mocks_page_fab',
        
        onPressed: _add, child: const Icon(Icons.add)),
    );
  }
}

class AddMockSheet extends StatefulWidget {
  const AddMockSheet({super.key});
  @override State<AddMockSheet> createState() => _AddMockSheetState();
}
class _AddMockSheetState extends State<AddMockSheet> {
  DateTime _date = DateTime.now();
  final _name = TextEditingController();
  String _type = 'full';
  final _subject = TextEditingController();
  final _topic = TextEditingController();
  final _got = TextEditingController();
  final _total = TextEditingController();
  final _time = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override void dispose() {
    _name.dispose(); _subject.dispose(); _topic.dispose();
    _got.dispose(); _total.dispose(); _time.dispose(); _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final p = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (p != null) setState(() => _date = p);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final got = double.tryParse(_got.text.trim());
    final total = double.tryParse(_total.text.trim());
    if (name.isEmpty || got == null || total == null || total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill name, marks obtained and total marks')));
      return;
    }
    if (_type != 'full' && _subject.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Subject required')));
      return;
    }
    if (_type == 'topic' && _topic.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Topic required')));
      return;
    }
    setState(() => _saving = true);
    await DB.insertMock(
      testDate: fmtDate(_date), testName: name, testType: _type,
      subject: _type == 'full' ? null : _subject.text.trim(),
      topic: _type == 'topic' ? _topic.text.trim() : null,
      marksObtained: got, totalMarks: total,
      timeMinutes: int.tryParse(_time.text.trim()),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Log Mock Test', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text('Date: ${fmtDate(_date)}')),
          TextButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: const Text('Pick')),
        ]),
        const SizedBox(height: 8),
        TextField(controller: _name,
          decoration: const InputDecoration(labelText: 'Test name (e.g. Mock 1)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        const Text('Type', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('Full Mock'), selected: _type == 'full', onSelected: (_) => setState(() => _type = 'full')),
          ChoiceChip(label: const Text('Per Subject'), selected: _type == 'subject', onSelected: (_) => setState(() => _type = 'subject')),
          ChoiceChip(label: const Text('Per Topic'), selected: _type == 'topic', onSelected: (_) => setState(() => _type = 'topic')),
        ]),
        if (_type != 'full') ...[
          const SizedBox(height: 12),
          TextField(controller: _subject,
            decoration: const InputDecoration(labelText: 'Subject (e.g. Computer)', border: OutlineInputBorder())),
        ],
        if (_type == 'topic') ...[
          const SizedBox(height: 12),
          TextField(controller: _topic,
            decoration: const InputDecoration(labelText: 'Topic (e.g. Python)', border: OutlineInputBorder())),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _got, keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Marks got', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _total, keyboardType: TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Total marks', border: OutlineInputBorder()))),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _time, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Time taken (minutes, optional)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _notes, maxLines: 2,
          decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : _save,
          child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('Save result')),
        const SizedBox(height: 8),
      ])));
  }
}

class MockAnalysisScreen extends StatefulWidget {
  const MockAnalysisScreen({super.key});
  @override State<MockAnalysisScreen> createState() => _MockAnalysisScreenState();
}
class _MockAnalysisScreenState extends State<MockAnalysisScreen> {
  List<MockTest> _all = []; bool _loading = true;
  String _filter = 'all'; // all | full | subject | topic

  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final m = await DB.allMocks();
    setState(() { _all = m; _loading = false; });
  }
  Color _color(double pct) => pct >= 0.75 ? Colors.green : pct >= 0.5 ? Colors.orange : Colors.red;

  List<MockTest> get _filtered => _filter == 'all' ? _all : _all.where((m) => m.testType == _filter).toList();

  @override Widget build(BuildContext c) {
    final mocks = _filtered;
    final total = mocks.length;
    final avg = total == 0 ? 0.0 : mocks.map((m) => m.percentage).reduce((a, b) => a + b) / total;
    final best = total == 0 ? 0.0 : mocks.map((m) => m.percentage).reduce((a, b) => a > b ? a : b);

    // chronological order for the chart
    final chart = [...mocks]..sort((a, b) => a.testDate.compareTo(b.testDate));
    final chartWindow = chart.length > 12 ? chart.sublist(chart.length - 12) : chart;

    // group by subject
    final bySubject = <String, List<MockTest>>{};
    for (final m in mocks.where((m) => m.subject != null && m.subject!.isNotEmpty)) {
      bySubject.putIfAbsent(m.subject!, () => []).add(m);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Mock Analysis')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _all.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32),
              child: Text('Log a few mocks first.\nAnalysis will appear here.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
          : ListView(padding: const EdgeInsets.all(12), children: [
              // Summary cards
              Row(children: [
                Expanded(child: _statCard('Total', '$total', Icons.event_note, Colors.blue)),
                const SizedBox(width: 8),
                Expanded(child: _statCard('Average', '${(avg * 100).toStringAsFixed(1)}%', Icons.trending_up, _color(avg))),
                const SizedBox(width: 8),
                Expanded(child: _statCard('Best', '${(best * 100).toStringAsFixed(1)}%', Icons.emoji_events, Colors.amber)),
              ]),
              const SizedBox(height: 16),

              // Filter chips
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('All'), selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
                ChoiceChip(label: const Text('Full'), selected: _filter == 'full', onSelected: (_) => setState(() => _filter = 'full')),
                ChoiceChip(label: const Text('Subject'), selected: _filter == 'subject', onSelected: (_) => setState(() => _filter = 'subject')),
                ChoiceChip(label: const Text('Topic'), selected: _filter == 'topic', onSelected: (_) => setState(() => _filter = 'topic')),
              ]),
              const SizedBox(height: 20),

              // Progression chart
              if (chartWindow.isNotEmpty) ...[
                const Text('Progression (recent)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                Card(child: Padding(padding: const EdgeInsets.all(12), child: SizedBox(
                  height: 160,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final m in chartWindow) Expanded(child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text('${(m.percentage * 100).round()}',
                          style: TextStyle(fontSize: 10, color: _color(m.percentage), fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Container(height: (m.percentage * 120).clamp(4.0, 120.0),
                          decoration: BoxDecoration(color: _color(m.percentage), borderRadius: BorderRadius.circular(4))),
                        const SizedBox(height: 4),
                        Text(m.testDate.substring(5), style: const TextStyle(fontSize: 8, color: Colors.grey), overflow: TextOverflow.clip),
                      ]),
                    )),
                  ]),
                ))),
                const SizedBox(height: 20),
              ],

              // Breakdown by subject
              if (bySubject.isNotEmpty) ...[
                const Text('By Subject', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                ...bySubject.entries.map((e) {
                  final sAvg = e.value.map((m) => m.percentage).reduce((a, b) => a + b) / e.value.length;
                  return Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                        Text('${(sAvg * 100).toStringAsFixed(1)}% · ${e.value.length} mocks',
                          style: TextStyle(fontSize: 12, color: _color(sAvg), fontWeight: FontWeight.bold)),
                      ]),
                      const SizedBox(height: 8),
                      ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(
                        value: sAvg, minHeight: 8,
                        backgroundColor: _color(sAvg).withOpacity(0.15),
                        valueColor: AlwaysStoppedAnimation(_color(sAvg)),
                      )),
                    ]),
                  ));
                }),
                const SizedBox(height: 20),
              ],

              // All mocks list
              const Text('All results', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 8),
              ...mocks.map((m) => Card(margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  leading: CircleAvatar(radius: 18,
                    backgroundColor: _color(m.percentage).withOpacity(0.2),
                    child: Text('${(m.percentage * 100).round()}%',
                      style: TextStyle(fontSize: 11, color: _color(m.percentage), fontWeight: FontWeight.bold))),
                  title: Text(m.testName, style: const TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('${m.testDate} · ${m.scopeLabel}',
                    style: const TextStyle(fontSize: 11)),
                ))),
              const SizedBox(height: 20),
            ]),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) => Card(
    child: Padding(padding: const EdgeInsets.all(12), child: Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ])));
}

