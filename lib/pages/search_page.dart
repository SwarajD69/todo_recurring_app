import 'package:flutter/material.dart';
import '../db.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _ctrl = TextEditingController();
  String _q = '';
  String _filter = 'all';
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;

  @override void initState() { super.initState(); _ctrl.addListener(_onText); }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }

  void _onText() {
    final q = _ctrl.text.trim();
    if (q == _q) return;
    _q = q;
    _run();
  }

  Future<void> _run() async {
    if (_q.length < 2) { setState(() => _results = []); return; }
    setState(() => _loading = true);
    final db = await DB.db;
    final like = '%$_q%';
    final out = <Map<String, dynamic>>[];

    Future<void> add(String type, String title, String? subtitle, Map<String, dynamic> data) async {
      if (_filter != 'all' && _filter != type) return;
      out.add({'type': type, 'title': title, 'subtitle': subtitle, 'data': data});
    }

    final todos = await db.query('todos', where: 'title LIKE ? OR description LIKE ?', whereArgs: [like, like]);
    for (final r in todos) {
      await add('task', r['title'] as String,
        '${r['recurrence']} · ${r['date']}', Map<String, dynamic>.from(r));
    }

    final quotes = await db.query('quotes', where: 'text LIKE ? OR author LIKE ?', whereArgs: [like, like]);
    for (final r in quotes) {
      await add('quote', r['text'] as String,
        r['author'] == null ? 'Quote' : '— ${r['author']}', Map<String, dynamic>.from(r));
    }

    final files = await db.query('files', where: 'file_name LIKE ?', whereArgs: [like]);
    for (final r in files) {
      await add('note', r['file_name'] as String,
        'Note file · ${r['created_at']}', Map<String, dynamic>.from(r));
    }

    final folders = await db.query('folders', where: 'name LIKE ?', whereArgs: [like]);
    for (final r in folders) {
      await add('folder', r['name'] as String,
        'Folder', Map<String, dynamic>.from(r));
    }

    final mocks = await db.query('mocks',
      where: 'test_name LIKE ? OR subject LIKE ? OR topic LIKE ?',
      whereArgs: [like, like, like]);
    for (final r in mocks) {
      final got = r['marks_obtained'] as num;
      final total = r['total_marks'] as num;
      await add('mock', r['test_name'] as String,
        '${r['test_date']} · $got/$total', Map<String, dynamic>.from(r));
    }

    final exams = await db.query('exams', where: 'name LIKE ? OR notes LIKE ?', whereArgs: [like, like]);
    for (final r in exams) {
      await add('exam', r['name'] as String,
        r['exam_date'] == null ? 'Exam' : 'Exam · ${r['exam_date']}',
        Map<String, dynamic>.from(r));
    }

    final watch = await db.query('watch_items', where: 'title LIKE ? OR notes LIKE ?', whereArgs: [like, like]);
    for (final r in watch) {
      await add('watch', r['title'] as String,
        '${r['item_type']} · ${r['status']}', Map<String, dynamic>.from(r));
    }

    // credentials: NEVER search password column
    final creds = await db.query('credentials',
      where: 'media LIKE ? OR account_name LIKE ? OR username LIKE ? OR phone LIKE ? OR link LIKE ?',
      whereArgs: [like, like, like, like, like]);
    for (final r in creds) {
      await add('cred', r['media'] as String,
        r['username'] == null ? 'Credential' : '${r['username']}',
        Map<String, dynamic>.from(r));
    }

    if (!mounted) return;
    setState(() { _results = out; _loading = false; });
  }

  IconData _icon(String t) {
    switch (t) {
      case 'task': return Icons.checklist;
      case 'quote': return Icons.format_quote;
      case 'note': return Icons.insert_drive_file;
      case 'folder': return Icons.folder;
      case 'mock': return Icons.quiz;
      case 'exam': return Icons.school;
      case 'watch': return Icons.movie;
      case 'cred': return Icons.key;
      default: return Icons.search;
    }
  }

  void _open(Map<String, dynamic> r) {
    final d = r['data'] as Map<String, dynamic>;
    showModalBottomSheet(context: context, builder: (_) => SafeArea(
      child: Padding(padding: const EdgeInsets.all(20), child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r['title'] as String,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(r['subtitle'] as String? ?? '',
            style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 16),
          ...d.entries.where((e) =>
              !['id', 'password', 'created_at', 'sort_order'].contains(e.key)
              && e.value != null && e.value.toString().isNotEmpty
          ).map((e) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 110, child: Text(e.key,
                style: const TextStyle(fontSize: 12, color: Colors.grey))),
              Expanded(child: Text(e.value.toString(),
                style: const TextStyle(fontSize: 13))),
            ]),
          )),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
        ],
      )),
    ));
  }

  @override Widget build(BuildContext c) {
    final filters = [
      ('all', 'All'), ('task', 'Tasks'), ('quote', 'Quotes'),
      ('note', 'Notes'), ('folder', 'Folders'), ('mock', 'Mocks'),
      ('exam', 'Exams'), ('watch', 'Watch'), ('cred', 'Creds'),
    ];
    return Scaffold(
      appBar: AppBar(title: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'Search tasks, notes, quotes, mocks, exams, creds…',
          border: InputBorder.none),
      )),
      body: Column(children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: filters.map((f) => Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(f.$2),
              selected: _filter == f.$1,
              onSelected: (_) { setState(() => _filter = f.$1); _run(); },
            ),
          )).toList()),
        ),
        const Divider(height: 1),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _q.length < 2
            ? const Center(child: Text('Type at least 2 characters',
                style: TextStyle(color: Colors.grey)))
            : _results.isEmpty
              ? const Center(child: Text('No matches',
                  style: TextStyle(color: Colors.grey)))
              : ListView.separated(
                  itemCount: _results.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final r = _results[i];
                    return ListTile(
                      leading: Icon(_icon(r['type'] as String)),
                      title: Text(r['title'] as String, maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                      subtitle: Text(r['subtitle'] as String? ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Text(r['type'] as String,
                        style: const TextStyle(fontSize: 10, color: Colors.grey)),
                      onTap: () => _open(r),
                    );
                  }),
        ),
      ]),
    );
  }
}
