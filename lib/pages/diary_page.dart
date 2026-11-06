import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';

class DiaryPage extends StatefulWidget {
  const DiaryPage({super.key});
  @override State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  List<Map<String, dynamic>> _entries = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _entries = await DB.getDiaryEntries();
    } catch (e) {} finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _addEntry() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context, 
      builder: (_) => AlertDialog(
        title: const Text('New Diary Entry', style: TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: ctrl, 
            autofocus: true, 
            maxLines: 10,
            decoration: const InputDecoration(hintText: 'Write your thoughts here...', border: OutlineInputBorder()),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await DB.addDiaryEntry(ctrl.text.trim());
      _load();
    }
  }

  Future<void> _delete(int id) async {
    await DB.deleteDiaryEntry(id);
    _load();
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Diary')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _entries.isEmpty ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Your mind is a blank page. Tap + to write your first entry.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _entries.length,
            itemBuilder: (_, i) {
              final e = _entries[i];
              final date = DateTime.parse(e['date']);
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(DateFormat('EEEE, d MMM yyyy · h:mm a').format(date), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.bold)),
                          IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey), onPressed: () => _delete(e['id'])),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(e['content'], style: const TextStyle(fontSize: 15, height: 1.5)),
                    ],
                  ),
                ),
              );
            },
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'diary_fab', onPressed: _addEntry, child: const Icon(Icons.edit)),
    );
  }
}
