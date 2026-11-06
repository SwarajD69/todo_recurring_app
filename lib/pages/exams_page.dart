import 'package:flutter/material.dart';
import '../models.dart';
import '../db.dart';

class ExamsPage extends StatefulWidget {
  const ExamsPage({super.key});
  @override State<ExamsPage> createState() => _ExamsPageState();
}
class _ExamsPageState extends State<ExamsPage> {
  List<Map<String, dynamic>> _exams = []; bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final e = await DB.allExams();
    setState(() { _exams = e; _loading = false; });
  }
  Future<void> _add() async {
    final created = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      builder: (_) => const AddExamSheet());
    if (created == true) _load();
  }
  Future<void> _open(Map<String, dynamic> exam) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamDetailPage(exam: exam)));
    _load();
  }
  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upcoming Exams')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _exams.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32),
              child: Text('No exams yet.\nTap + to track your first exam.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
          : ListView.builder(padding: const EdgeInsets.only(bottom: 100), itemCount: _exams.length,
              itemBuilder: (_, i) {
                final e = _exams[i];
                final examDate = e['exam_date'] as String?;
                final notes = e['notes'] as String?;
                return Card(margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ListTile(
                    leading: const Icon(Icons.school, color: Colors.indigo),
                    title: Text(e['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Builder(builder: (_) {
                      String? daysLeft;
                      if (examDate != null) {
                        final d = DateTime.parse(examDate);
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        final diff = DateTime(d.year, d.month, d.day)
                            .difference(today).inDays;
                        if (diff >= 0) {
                          daysLeft = diff == 0
                              ? '🎯 TODAY'
                              : '⏳ $diff day${diff == 1 ? "" : "s"} left';
                        }
                      }
                      return Text([
                        if (daysLeft != null) daysLeft,
                        if (examDate != null) 'Exam: $examDate',
                        if (notes != null && notes.isNotEmpty) notes,
                      ].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: daysLeft != null
                            ? Colors.deepOrange : null, fontSize: 12));
                    }),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(e),
                  ));
              }),
      floatingActionButton: FloatingActionButton(
        heroTag: 'exams_page_fab',
        
        onPressed: _add, child: const Icon(Icons.add)),
    );
  }
}

class AddExamSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const AddExamSheet({super.key, this.existing});
  @override State<AddExamSheet> createState() => _AddExamSheetState();
}
class _AddExamSheetState extends State<AddExamSheet> {
  final _name = TextEditingController();
  final _notes = TextEditingController();
  DateTime? _date;
  bool _saving = false;
  @override void initState() {
    super.initState();
    if (widget.existing != null) {
      _name.text = widget.existing!['name'] as String;
      _notes.text = (widget.existing!['notes'] as String?) ?? '';
      final d = widget.existing!['exam_date'] as String?;
      if (d != null) _date = DateTime.parse(d);
    }
  }
  @override void dispose() { _name.dispose(); _notes.dispose(); super.dispose(); }
  Future<void> _pickDate() async {
    final p = await showDatePicker(context: context, initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (p != null) setState(() => _date = p);
  }
  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    if (widget.existing == null) {
      await DB.insertExam(_name.text.trim(), _date != null ? fmtDate(_date!) : null,
        _notes.text.trim().isEmpty ? null : _notes.text.trim());
    } else {
      await DB.updateExam(widget.existing!['id'] as int, _name.text.trim(),
        _date != null ? fmtDate(_date!) : null, _notes.text.trim().isEmpty ? null : _notes.text.trim());
    }
    if (mounted) Navigator.of(context).pop(true);
  }
  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.existing == null ? 'New Exam' : 'Edit Exam', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _name, autofocus: widget.existing == null,
          decoration: const InputDecoration(labelText: 'Exam name', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(_date == null ? 'Exam date: not set' : 'Exam date: ${fmtDate(_date!)}')),
          TextButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: const Text('Pick')),
          if (_date != null) IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _date = null)),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _notes, maxLines: 2,
          decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        FilledButton(onPressed: _saving ? null : _save,
          child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('Save exam')),
        const SizedBox(height: 8),
      ])));
  }
}

class ExamDetailPage extends StatefulWidget {
  final Map<String, dynamic> exam;
  const ExamDetailPage({super.key, required this.exam});
  @override State<ExamDetailPage> createState() => _ExamDetailPageState();
}
class _ExamDetailPageState extends State<ExamDetailPage> {
  List<Map<String, dynamic>> _stages = []; bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await DB.examStages(widget.exam['id'] as int);
    setState(() { _stages = s; _loading = false; });
  }
  String _label(String s) => {'not_started':'Not Started','in_progress':'In Progress','applied':'Applied','selected':'Selected','not_selected':'Not Selected','waitlisted':'Waitlisted','cancelled':'Cancelled'}[s] ?? s;
  Color _color(String s) => {'not_started':Colors.grey,'in_progress':Colors.blue,'applied':Colors.indigo,'selected':Colors.green,'not_selected':Colors.red,'waitlisted':Colors.orange,'cancelled':Colors.grey}[s] ?? Colors.grey;
  Future<void> _editExam() async {
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      builder: (_) => AddExamSheet(existing: widget.exam));
    if (ok == true && mounted) Navigator.of(context).pop();
  }
  Future<void> _deleteExam() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete this exam?'),
      content: Text(widget.exam['name'] as String),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ]));
    if (ok == true) {
      await DB.deleteExam(widget.exam['id'] as int);
      if (mounted) Navigator.of(context).pop();
    }
  }
  Future<void> _addStage() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Add stage'),
      content: TextField(controller: ctrl, autofocus: true,
        decoration: const InputDecoration(labelText: 'Stage name', border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
      ]));
    if (ok == true && ctrl.text.trim().isNotEmpty) { await DB.addStage(widget.exam['id'] as int, ctrl.text.trim()); _load(); }
  }
  Future<void> _editStage(Map<String, dynamic> stage) async {
    final r = await showModalBottomSheet<Map<String, dynamic>?>(context: context, isScrollControlled: true,
      builder: (_) => EditStageSheet(stage: stage));
    if (r == null) return;
    if (r['delete'] == true) await DB.deleteStage(stage['id'] as int);
    else await DB.updateStage(stage['id'] as int, name: r['name'] as String?, status: r['status'] as String?, date: r['date'] as String?, fee: r['fee'] as double?);
    _load();
  }
  @override Widget build(BuildContext c) {
    final examDate = widget.exam['exam_date'] as String?;
    final notes = widget.exam['notes'] as String?;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.exam['name'] as String),
        actions: [
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _editExam),
          IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: _deleteExam),
        ],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : ListView(padding: const EdgeInsets.all(12), children: [
            if (examDate != null || notes != null)
              Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (examDate != null) Text('📅 Exam date: $examDate'),
                if (notes != null && notes.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(notes, style: const TextStyle(color: Colors.grey)),
                ],
              ]))),
            const SizedBox(height: 12),
            Row(children: [
              const Text('Stages', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const Spacer(),
              TextButton.icon(onPressed: _addStage, icon: const Icon(Icons.add), label: const Text('Add stage')),
            ]),
            const SizedBox(height: 4),
            ..._stages.map((s) {
              final status = s['status'] as String;
              final fee = s['fee'] as num?;
              final sd = s['stage_date'] as String?;
              return Card(margin: const EdgeInsets.only(bottom: 6), child: ListTile(
                leading: CircleAvatar(backgroundColor: _color(status).withOpacity(0.2),
                  child: Icon(Icons.checklist, color: _color(status), size: 18)),
                title: Text(s['name'] as String),
                subtitle: Text([
                  _label(status),
                  if (sd != null) 'on $sd',
                  if (fee != null) 'fee ₹${fee.toStringAsFixed(0)}',
                ].join(' · '), style: TextStyle(color: _color(status), fontSize: 12)),
                trailing: const Icon(Icons.edit_outlined, size: 18),
                onTap: () => _editStage(s),
              ));
            }),
          ]),
      floatingActionButton: FloatingActionButton(onPressed: _addStage, child: const Icon(Icons.add)),
    );
  }
}

class EditStageSheet extends StatefulWidget {
  final Map<String, dynamic> stage;
  const EditStageSheet({super.key, required this.stage});
  @override State<EditStageSheet> createState() => _EditStageSheetState();
}
class _EditStageSheetState extends State<EditStageSheet> {
  late TextEditingController _name;
  late TextEditingController _fee;
  late String _status;
  DateTime? _date;
  @override void initState() {
    super.initState();
    _name = TextEditingController(text: widget.stage['name'] as String);
    final f = widget.stage['fee'] as num?;
    _fee = TextEditingController(text: f == null ? '' : f.toString());
    _status = widget.stage['status'] as String;
    final d = widget.stage['stage_date'] as String?;
    if (d != null) _date = DateTime.parse(d);
  }
  @override void dispose() { _name.dispose(); _fee.dispose(); super.dispose(); }
  Future<void> _pickDate() async {
    final p = await showDatePicker(context: context, initialDate: _date ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (p != null) setState(() => _date = p);
  }
  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    final statuses = [
      ('not_started','Not Started'), ('in_progress','In Progress'), ('applied','Applied'),
      ('selected','Selected'), ('not_selected','Not Selected'), ('waitlisted','Waitlisted'), ('cancelled','Cancelled'),
    ];
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Edit Stage', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Stage name', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        const Text('Status', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: statuses.map((s) => ChoiceChip(
          label: Text(s.$2), selected: _status == s.$1, onSelected: (_) => setState(() => _status = s.$1))).toList()),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(_date == null ? 'Date: not set' : 'Date: ${fmtDate(_date!)}')),
          TextButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event), label: const Text('Pick')),
          if (_date != null) IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _date = null)),
        ]),
        const SizedBox(height: 8),
        TextField(controller: _fee, keyboardType: TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Fee (₹, optional)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.of(c).pop({
          'name': _name.text.trim().isEmpty ? null : _name.text.trim(),
          'status': _status, 'date': _date != null ? fmtDate(_date!) : null,
          'fee': double.tryParse(_fee.text.trim()),
        }), child: const Text('Save')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: () => Navigator.of(c).pop({'delete': true}),
          child: const Text('Delete stage', style: TextStyle(color: Colors.red))),
        const SizedBox(height: 8),
      ])));
  }
}

