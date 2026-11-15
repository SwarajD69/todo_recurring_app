import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';

class DiaryPage extends StatefulWidget {
  const DiaryPage({super.key});
  @override State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  List<Map<String, dynamic>> _entries = [];
  List<Map<String, dynamic>> _filtered = [];
  bool _loading = true;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  final Map<String, String> _moods = {
    'happy': '😊',
    'sad': '😢',
    'angry': '😡',
    'tired': '😴',
    'excited': '🤩',
    'neutral': '😐',
    'grateful': '🙏',
    'anxious': '😰',
  };

  @override void initState() {
    super.initState();
    _load();
  }

  @override void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _entries = await DB.getDiaryEntries();
      _applyFilter();
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  void _applyFilter() {
    if (_searchQuery.isEmpty) {
      _filtered = _entries;
    } else {
      _filtered = _entries.where((e) => 
        (e['content'] as String? ?? '').toLowerCase().contains(_searchQuery.toLowerCase())
      ).toList();
    }
  }

  Future<void> _addOrEdit({Map<String, dynamic>? existing}) async {
    final ctrl = TextEditingController(text: existing?['content'] ?? '');
    String mood = existing?['mood'] ?? 'neutral';
    if (!_moods.containsKey(mood)) mood = 'neutral';

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: Row(children: [
            Text(existing == null ? 'New Entry' : 'Edit Entry'),
            const Spacer(),
            Text(DateFormat('d MMM').format(DateTime.now()), style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.normal)),
          ]),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Mood Picker
              Wrap(spacing: 6, children: _moods.entries.map((m) => GestureDetector(
                onTap: () => setS(() => mood = m.key),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: mood == m.key ? Colors.blue.withOpacity(0.2) : Colors.transparent,
                    border: Border.all(color: mood == m.key ? Colors.blue : Colors.grey.shade300, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(m.value, style: const TextStyle(fontSize: 24)),
                ),
              )).toList()),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl, autofocus: existing == null, maxLines: 10,
                decoration: const InputDecoration(
                  hintText: 'Write your thoughts here...',
                  border: OutlineInputBorder(),
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok == true && ctrl.text.trim().isNotEmpty) {
      if (existing == null) {
        await DB.addDiaryEntryWithMood(ctrl.text.trim(), mood);
      } else {
        await DB.updateDiaryEntry(existing['id'], ctrl.text.trim(), mood);
      }
      _load();
    }
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete Entry?'),
      content: const Text('This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ));
    if (ok == true) { await DB.deleteDiaryEntry(id); _load(); }
  }

  String _wordCount(String text) {
    final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    return '$words words';
  }

  String _dateHeader(DateTime d) {
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) return 'Today';
    if (d.year == now.year && d.month == now.month && d.day == now.day - 1) return 'Yesterday';
    return DateFormat('EEEE, d MMM yyyy').format(d);
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Diary'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) {
                setState(() { _searchQuery = v; _applyFilter(); });
              },
              decoration: InputDecoration(
                hintText: 'Search entries...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                fillColor: c.colorScheme.surfaceVariant.withOpacity(0.5),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                suffixIcon: _searchQuery.isNotEmpty 
                  ? IconButton(icon: const Icon(Icons.clear), onPressed: () { _searchCtrl.clear(); setState(() { _searchQuery = ''; _applyFilter(); }); })
                  : null,
              ),
            ),
          ),
        ),
      ),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _filtered.isEmpty 
          ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.book_outlined, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(_searchQuery.isEmpty ? 'Your mind is a blank page.\nTap + to write your first entry.' : 'No entries match "$_searchQuery"', 
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
            ]))
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 100),
              itemCount: _filtered.length,
              itemBuilder: (_, i) {
                final e = _filtered[i];
                final date = DateTime.parse(e['date']);
                final mood = (e['mood'] as String?) ?? 'neutral';
                final moodEmoji = _moods[mood] ?? '😐';
                
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Text(moodEmoji, style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 12),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_dateHeader(date), style: TextStyle(color: c.colorScheme.primary, fontSize: 13, fontWeight: FontWeight.bold)),
                              Text(DateFormat('h:mm a').format(date), style: const TextStyle(color: Colors.grey, fontSize: 11)),
                            ],
                          )),
                          PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'edit') _addOrEdit(existing: e);
                              if (v == 'delete') _delete(e['id']);
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 18), SizedBox(width: 8), Text('Edit')])),
                              const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, size: 18, color: Colors.red), SizedBox(width: 8), Text('Delete', style: TextStyle(color: Colors.red))])),
                            ],
                          ),
                        ]),
                        const SizedBox(height: 12),
                        Text(e['content'], style: const TextStyle(fontSize: 15, height: 1.6)),
                        const SizedBox(height: 8),
                        Row(children: [
                          const Icon(Icons.text_fields, size: 12, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(_wordCount(e['content']), style: const TextStyle(color: Colors.grey, fontSize: 11)),
                          const Spacer(),
                          Text(mood[0].toUpperCase() + mood.substring(1), style: const TextStyle(color: Colors.grey, fontSize: 11, fontStyle: FontStyle.italic)),
                        ]),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'diary_fab',
        onPressed: () => _addOrEdit(),
        child: const Icon(Icons.edit),
      ),
    );
  }
}
