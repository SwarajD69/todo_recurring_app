import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';

class SkillPage extends StatefulWidget {
  const SkillPage({super.key});
  @override State<SkillPage> createState() => _SkillPageState();
}

class _SkillPageState extends State<SkillPage> {
  List<Map<String, dynamic>> _skills = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _skills = await DB.getSkills();
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addOrEdit({Map<String, dynamic>? existing}) async {
    final nCtrl = TextEditingController(text: existing?['name'] ?? '');
    final tCtrl = TextEditingController(text: existing == null ? '' : '${existing['total_lessons']}');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'New Skill' : 'Edit Skill'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nCtrl, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Skill Name (e.g. Python)', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: tCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Lessons (e.g. 20)', border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && nCtrl.text.trim().isNotEmpty) {
      final total = int.tryParse(tCtrl.text) ?? 10;
      if (existing == null) {
        await DB.addSkill(nCtrl.text.trim(), total);
      } else {
        await DB.updateSkill(existing['id'], nCtrl.text.trim(), total);
      }
      _load();
    }
  }

  Future<void> _quickIncrement(Map<String, dynamic> skill) async {
    final total = skill['total_lessons'] as int;
    final completed = skill['completed_lessons'] as int;
    if (completed >= total) return;
    
    await DB.incrementSkillProgress(skill['id']);
    await DB.addSkillLog(skill['id'], 'Completed 1 lesson (Quick Log)');
    _load();
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete Skill?'),
      content: const Text('This will delete the skill and all its timeline logs.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ));
    if (ok == true) { await DB.deleteSkill(id); _load(); }
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    int totalMastered = _skills.where((s) => (s['completed_lessons'] as int) >= (s['total_lessons'] as int)).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Skill Tracker')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              // Stats Header
              Container(
                padding: const EdgeInsets.all(16),
                color: c.colorScheme.primaryContainer,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  Column(children: [
                    Text('${_skills.length}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const Text('Skills Learning', style: TextStyle(fontSize: 11)),
                  ]),
                  Container(width: 1, height: 40, color: Colors.white24),
                  Column(children: [
                    Text('$totalMastered', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const Text('Mastered', style: TextStyle(fontSize: 11)),
                  ]),
                ]),
              ),
              
              Expanded(
                child: _skills.isEmpty
                  ? const Center(child: Text('No skills tracked. Tap + to start learning!'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _skills.length,
                      itemBuilder: (_, i) {
                        final s = _skills[i];
                        final total = s['total_lessons'] as int;
                        final completed = s['completed_lessons'] as int;
                        final progress = total == 0 ? 0.0 : completed / total;
                        final isDone = completed >= total;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SkillDetailPage(skill: s))).then((_) => _load()),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Expanded(child: Text(s['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
                                    if (isDone) 
                                      Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.green, borderRadius: BorderRadius.circular(12)), child: const Text('MASTERED', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)))
                                    else
                                      PopupMenuButton<String>(
                                        onSelected: (v) {
                                          if (v == 'edit') _addOrEdit(existing: s);
                                          if (v == 'delete') _delete(s['id']);
                                        },
                                        itemBuilder: (_) => [
                                          const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                          const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                                        ],
                                      ),
                                  ]),
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                      value: progress, minHeight: 10,
                                      backgroundColor: Colors.grey.withOpacity(0.2),
                                      valueColor: AlwaysStoppedAnimation(isDone ? Colors.green : c.colorScheme.primary),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('$completed / $total lessons', style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                                      if (!isDone)
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                                            minimumSize: const Size(0, 32),
                                          ),
                                          onPressed: () => _quickIncrement(s),
                                          icon: const Icon(Icons.add, size: 16),
                                          label: const Text('+1 Lesson', style: TextStyle(fontSize: 12)),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
              ),
            ],
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'skill_fab', onPressed: () => _addOrEdit(), child: const Icon(Icons.add)),
    );
  }
}

// ==========================================
// SKILL DETAIL PAGE (TIMELINE CRUD)
// ==========================================
class SkillDetailPage extends StatefulWidget {
  final Map<String, dynamic> skill;
  const SkillDetailPage({super.key, required this.skill});
  @override State<SkillDetailPage> createState() => _SkillDetailPageState();
}

class _SkillDetailPageState extends State<SkillDetailPage> {
  List<Map<String, dynamic>> _logs = [];
  int _completed = 0;
  int _total = 0;
  bool _loading = true;

  @override void initState() {
    super.initState();
    _completed = widget.skill['completed_lessons'];
    _total = widget.skill['total_lessons'];
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    try {
      _logs = await DB.getSkillLogs(widget.skill['id']);
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _completeLesson() async {
    if (_completed >= _total) return;
    await DB.incrementSkillProgress(widget.skill['id']);
    setState(() => _completed++);
  }

  Future<void> _addOrEditLog({Map<String, dynamic>? existing}) async {
    final ctrl = TextEditingController(text: existing?['note'] ?? '');
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text(existing == null ? 'Add Timeline Note' : 'Edit Note'),
      content: TextField(controller: ctrl, autofocus: true, maxLines: 3, decoration: const InputDecoration(hintText: 'What did you learn today?', border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
      ],
    ));
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      if (existing == null) {
        await DB.addSkillLog(widget.skill['id'], ctrl.text.trim());
      } else {
        await DB.updateSkillLog(existing['id'], ctrl.text.trim());
      }
      _loadLogs();
    }
  }

  Future<void> _deleteLog(int id) async {
    await DB.deleteSkillLog(id);
    _loadLogs();
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    final progress = _total == 0 ? 0.0 : _completed / _total;
    final isDone = _completed >= _total;

    return Scaffold(
      appBar: AppBar(title: Text(widget.skill['name'])),
      body: Column(
        children: [
          // Progress Header
          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            color: c.colorScheme.primaryContainer,
            child: Column(children: [
              Text('$_completed / $_total Lessons', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              LinearProgressIndicator(value: progress, minHeight: 10, borderRadius: BorderRadius.circular(5), valueColor: AlwaysStoppedAnimation(isDone ? Colors.green : c.colorScheme.primary)),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: isDone ? null : _completeLesson,
                icon: Icon(isDone ? Icons.check : Icons.play_arrow),
                label: Text(isDone ? 'Mastered!' : 'Complete Next Lesson'),
              ),
            ]),
          ),
          
          // Timeline Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Learning Timeline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              TextButton.icon(onPressed: () => _addOrEditLog(), icon: const Icon(Icons.add), label: const Text('Add Note')),
            ]),
          ),
          
          // Timeline List
          Expanded(
            child: _loading ? const Center(child: CircularProgressIndicator())
              : _logs.isEmpty ? const Center(child: Text('No timeline notes yet. Log your first update!', style: TextStyle(color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _logs.length,
                  itemBuilder: (_, i) {
                    final l = _logs[i];
                    final date = DateTime.parse(l['date']);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(l['note']),
                        subtitle: Text(DateFormat('d MMM, h:mm a').format(date), style: const TextStyle(fontSize: 11)),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'edit') _addOrEditLog(existing: l);
                            if (v == 'delete') _deleteLog(l['id']);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'edit', child: Text('Edit')),
                            const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                          ],
                        ),
                      ),
                    );
                  },
                ),
          )
        ],
      ),
    );
  }
}
