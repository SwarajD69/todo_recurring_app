import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';

class CoursesPage extends StatefulWidget {
  const CoursesPage({super.key});
  @override State<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends State<CoursesPage> {
  List<Map<String, dynamic>> _courses = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try { _courses = await DB.allCourses(); } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete Course?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ));
    if (ok == true) { await DB.deleteCourse(id); _load(); }
  }

  Color _statusColor(String s) {
    if (s == 'Completed') return Colors.green;
    if (s == 'In Progress') return Colors.blue;
    if (s == 'Upcoming') return Colors.orange;
    return Colors.grey;
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('My Courses')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _courses.isEmpty ? const Center(child: Text('No courses added.\nTap + to start tracking.', textAlign: TextAlign.center))
        : ListView.builder(padding: const EdgeInsets.all(12), itemCount: _courses.length, itemBuilder: (_, i) {
            final course = _courses[i];
            final status = course['status'] as String;
            final start = course['start_date'] as String?;
            final end = course['end_date'] as String?;
            final total = (course['total_lessons'] as int?) ?? 0;
            final done = (course['completed_lessons'] as int?) ?? 0;
            final progress = total == 0 ? 0.0 : done / total;
            
            // Days Remaining logic
            String daysLeft = '';
            if (end != null && status != 'Completed') {
              final diff = DateTime.parse(end).difference(DateTime.now()).inDays;
              if (diff < 0) daysLeft = 'Overdue by ${diff.abs()} days';
              else if (diff == 0) daysLeft = 'Ends TODAY';
              else daysLeft = '$diff days left';
            } else if (status == 'Completed') {
              daysLeft = 'Finished';
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditCoursePage(course: course))).then((_) => _load()),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(course['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: _statusColor(status).withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                            child: Text(status, style: TextStyle(color: _statusColor(status), fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (v) { if (v == 'delete') _delete(course['id']); },
                            itemBuilder: (_) => [const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red)))],
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (start != null || end != null)
                        Text('${start ?? '?'}  →  ${end ?? '?'}', style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
                      if (daysLeft.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(daysLeft, style: TextStyle(fontSize: 12, color: daysLeft.contains('Overdue') || daysLeft.contains('TODAY') ? Colors.red : Colors.orange, fontWeight: FontWeight.bold)),
                        ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('$done / $total lessons', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                          Text('${(progress * 100).toStringAsFixed(0)}%', style: TextStyle(fontSize: 12, color: c.colorScheme.primary, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: Colors.grey.withOpacity(0.2), valueColor: AlwaysStoppedAnimation(c.colorScheme.primary)),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      floatingActionButton: FloatingActionButton(heroTag: 'courses_fab', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditCoursePage())).then((_) => _load()), child: const Icon(Icons.add)),
    );
  }
}

class EditCoursePage extends StatefulWidget {
  final Map<String, dynamic>? course;
  const EditCoursePage({super.key, this.course});
  @override State<EditCoursePage> createState() => _EditCoursePageState();
}

class _EditCoursePageState extends State<EditCoursePage> {
  final _name = TextEditingController(); final _total = TextEditingController(); final _done = TextEditingController(); final _link = TextEditingController();
  String _status = 'In Progress'; DateTime? _startDate; DateTime? _endDate;

  @override void initState() {
    super.initState();
    final e = widget.course;
    if (e != null) {
      _name.text = e['name']; _total.text = '${e['total_lessons']}'; _done.text = '${e['completed_lessons']}';
      _link.text = e['link'] ?? ''; _status = e['status'];
      if (e['start_date'] != null) _startDate = DateTime.parse(e['start_date']);
      if (e['end_date'] != null) _endDate = DateTime.parse(e['end_date']);
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.course == null ? 'Add Course' : 'Edit Course')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Course Name', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(value: _status, decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()), items: ['Upcoming', 'In Progress', 'Completed', 'Dropped'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => _status = v!)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today, size: 16),
            label: Text(_startDate == null ? 'Start Date' : DateFormat('d MMM').format(_startDate!)),
            onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _startDate = p);
            },
          )),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(
            icon: const Icon(Icons.event_available, size: 16),
            label: Text(_endDate == null ? 'End Date' : DateFormat('d MMM').format(_endDate!)),
            onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: _startDate ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _endDate = p);
            },
          )),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _done, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Lessons Done', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _total, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Lessons', border: OutlineInputBorder()))),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _link, decoration: const InputDecoration(labelText: 'Course Link (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 24),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () async {
          if (_name.text.trim().isEmpty) return;
          final map = {
            'name': _name.text.trim(), 'status': _status,
            'start_date': _startDate != null ? DateFormat('yyyy-MM-dd').format(_startDate!) : null,
            'end_date': _endDate != null ? DateFormat('yyyy-MM-dd').format(_endDate!) : null,
            'total_lessons': int.tryParse(_total.text) ?? 0,
            'completed_lessons': int.tryParse(_done.text) ?? 0,
            'link': _link.text.trim().isEmpty ? null : _link.text.trim(),
            'created_at': DateTime.now().toIso8601String(),
          };
          if (widget.course == null) await DB.insertCourse(map);
          else await DB.updateCourse(widget.course!['id'], map);
          if (mounted) Navigator.pop(context);
        }, child: const Text('Save Course')),
      ]),
    );
  }
}
