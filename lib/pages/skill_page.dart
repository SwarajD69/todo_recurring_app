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
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _addSkill() async {
    final nameCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context, 
      builder: (_) => AlertDialog(
        title: const Text('Learn New Skill'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Skill Name (e.g. Python)')),
          const SizedBox(height: 8),
          TextField(controller: totalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Lessons (e.g. 20)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Start Learning')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.isNotEmpty && totalCtrl.text.isNotEmpty) {
      await DB.addSkill(nameCtrl.text.trim(), int.tryParse(totalCtrl.text) ?? 10);
      _load();
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Skill Tracker')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _skills.isEmpty ? const Center(child: Text('No skills tracked. Tap + to start learning!'))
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
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SkillDetailPage(skill: s))).then((_) => _load()),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(s['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                            if (isDone) const Icon(Icons.verified, color: Colors.green),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                          backgroundColor: Colors.grey.withOpacity(0.2),
                          valueColor: AlwaysStoppedAnimation(isDone ? Colors.green : Theme.of(context).colorScheme.primary),
                        ),
                        const SizedBox(height: 8),
                        Text('$completed / $total lessons completed', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'skill_fab', onPressed: _addSkill, child: const Icon(Icons.add)),
    );
  }
}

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

  Future<void> _addLog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context, 
      builder: (_) => AlertDialog(
        title: const Text('Add Timeline Note'),
        content: TextField(controller: ctrl, autofocus: true, maxLines: 3, decoration: const InputDecoration(hintText: 'What did you learn today?', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await DB.addSkillLog(widget.skill['id'], ctrl.text.trim());
      _loadLogs();
    }
  }

  Future<void> _delete() async {
    await DB.deleteSkill(widget.skill['id']);
    if (mounted) Navigator.pop(context);
  }

  @override Widget build(BuildContext context) {
    final progress = _total == 0 ? 0.0 : _completed / _total;
    final isDone = _completed >= _total;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.skill['name']),
        actions: [IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: _delete)],
      ),
      body: Column(
        children: [
          // Progress Header
          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Column(
              children: [
                Text('$_completed / $_total Lessons', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: progress, minHeight: 10, borderRadius: BorderRadius.circular(5), valueColor: AlwaysStoppedAnimation(isDone ? Colors.green : Theme.of(context).colorScheme.primary)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: isDone ? null : _completeLesson,
                  icon: Icon(isDone ? Icons.check : Icons.play_arrow),
                  label: Text(isDone ? 'Mastered!' : 'Complete Next Lesson'),
                ),
              ],
            ),
          ),
          
          // Timeline Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Learning Timeline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                TextButton.icon(onPressed: _addLog, icon: const Icon(Icons.add), label: const Text('Add Note')),
              ],
            ),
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
