import 'package:flutter/material.dart';
import '../db.dart';

class SearchPage extends StatefulWidget {
  final Function(int) onNavigateTab;
  const SearchPage({super.key, required this.onNavigateTab});
  @override State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _ctrl = TextEditingController();
  String _q = '';
  String _filter = 'all';
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;

  Future<void> _run() async {
    if (_q.length < 2) {
      if (mounted) setState(() => _results = []);
      return;
    }
    if (mounted) setState(() => _loading = true);
    
    try {
      final db = await DB.db;
      final like = '%$_q%';
      final out = <Map<String, dynamic>>[];

      Future<void> add(String type, String title, String subtitle) async {
        if (_filter != 'all' && _filter != type) return;
        out.add({'type': type, 'title': title, 'subtitle': subtitle});
      }

      final todos = await db.query('todos', where: 'title LIKE ?', whereArgs: [like]);
      for (final r in todos) await add('task', r['title'] as String, 'Task');

      final txs = await db.query('transactions', where: 'category LIKE ? OR note LIKE ?', whereArgs: [like, like]);
      for (final r in txs) await add('expense', r['category'] as String, '₹${r['amount']} · ${r['date']}');

      final habits = await db.query('habits', where: 'name LIKE ?', whereArgs: [like]);
      for (final r in habits) await add('habit', r['name'] as String, 'Habit');

      final diary = await db.query('diary', where: 'content LIKE ?', whereArgs: [like]);
      for (final r in diary) await add('diary', r['content'] as String, '${r['date']}');

      final skills = await db.query('skills', where: 'name LIKE ?', whereArgs: [like]);
      for (final r in skills) await add('skill', r['name'] as String, '${r['completed_lessons']}/${r['total_lessons']} lessons');

      if (mounted) setState(() { _results = out; _loading = false; });
    } catch (e) {
      print('Search error: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  IconData _icon(String t) {
    switch (t) {
      case 'task': return Icons.checklist;
      case 'expense': return Icons.wallet;
      case 'habit': return Icons.check_circle;
      case 'diary': return Icons.book;
      case 'skill': return Icons.auto_stories;
      default: return Icons.search;
    }
  }

  @override Widget build(BuildContext context) {
    final filters = [('all', 'All'), ('task', 'Tasks'), ('expense', 'Expenses'), ('habit', 'Habits'), ('diary', 'Diary'), ('skill', 'Skills')];
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl, 
          autofocus: true,
          onChanged: (val) {
            setState(() => _q = val.trim());
            _run();
          },
          decoration: const InputDecoration(hintText: 'Search everything...', border: InputBorder.none),
        ),
      ),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal, 
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), 
          child: Row(children: filters.map((f) => Padding(
            padding: const EdgeInsets.only(right: 6), 
            child: ChoiceChip(
              label: Text(f.$2), 
              selected: _filter == f.$1, 
              onSelected: (_) { 
                setState(() => _filter = f.$1); 
                _run(); 
              }
            )
          )).toList())
        ),
        const Divider(height: 1),
        Expanded(
          child: _loading 
            ? const Center(child: CircularProgressIndicator()) 
            : _q.length < 2 
              ? const Center(child: Text('Type at least 2 characters', style: TextStyle(color: Colors.grey))) 
              : _results.isEmpty 
                ? const Center(child: Text('No matches', style: TextStyle(color: Colors.grey))) 
                : ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final r = _results[i];
                      return ListTile(
                        onTap: () {
                          int tab = 1; // Default to Tasks
                          if (r['type'] == 'expense') tab = 6;
                          if (r['type'] == 'habit') tab = 7;
                          if (r['type'] == 'diary') tab = 8;
                          if (r['type'] == 'skill') tab = 9;
                          if (r['type'] == 'workout') tab = 5;
                          widget.onNavigateTab(tab);
                          Navigator.pop(context);
                        },
                        leading: Icon(_icon(r['type'] as String)),
                        title: Text(r['title'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(r['subtitle'] as String? ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Text(r['type'] as String, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                      );
                    },
                  ),
        ),
      ]),
    );
  }
}
