import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';
import '../models.dart';

class WatchPage extends StatefulWidget {
  const WatchPage({super.key});
  @override State<WatchPage> createState() => _WatchPageState();
}

class _WatchPageState extends State<WatchPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _filter = 'all';

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try { _items = await DB.allWatch(); } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _bump(Map<String, dynamic> item, int delta) async {
    final cur = (item['current_episode'] as int?) ?? 0;
    final tot = (item['total_episodes'] as int?) ?? 9999;
    final next = (cur + delta).clamp(0, tot);
    final updates = {'current_episode': next, 'updated_at': DateTime.now().toIso8601String()};
    if (next >= tot && item['status'] != 'completed') updates['status'] = 'completed';
    await DB.updateWatch(item['id'], updates);
    _load();
  }

  IconData _ic(String t) => t == 'movie' ? Icons.movie : t == 'anime' ? Icons.animation : Icons.tv;
  Color _col(String s) => s == 'completed' ? Colors.green : s == 'watching' ? Colors.blue : s == 'dropped' ? Colors.grey : Colors.orange;
  String _lab(String s) => s == 'upcoming' ? 'Upcoming' : s == 'watching' ? 'Watching' : s == 'completed' ? 'Completed' : 'Dropped';

  String _dateRange(Map<String, dynamic> m) {
    final start = m['start_date'] as String?;
    final end = m['end_date'] as String?;
    if (start == null || start.isEmpty) return '';
    if (end == null || end.isEmpty || start == end) {
      return DateFormat('d MMM yyyy').format(DateTime.parse(start));
    }
    return '${DateFormat('d MMM').format(DateTime.parse(start))} – ${DateFormat('d MMM').format(DateTime.parse(end))}';
  }

  @override Widget build(BuildContext context) {
    final vis = _filter == 'all' ? _items : _items.where((i) => i['status'] == _filter).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Watchlist')),
      body: Column(children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Row(children: [
          ChoiceChip(label: const Text('All'), selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Watching'), selected: _filter == 'watching', onSelected: (_) => setState(() => _filter = 'watching')),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Completed'), selected: _filter == 'completed', onSelected: (_) => setState(() => _filter = 'completed')),
        ])),
        const Divider(height: 1),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator())
          : vis.isEmpty ? const Center(child: Text('Nothing here yet.', style: TextStyle(color: Colors.grey)))
          : ListView.builder(padding: const EdgeInsets.all(12), itemCount: vis.length, itemBuilder: (_, i) {
              final m = vis[i];
              final type = m['item_type'] as String;
              final status = m['status'] as String;
              final curE = (m['current_episode'] as int?) ?? 0;
              final totE = m['total_episodes'] as int?;
              final isSeries = type != 'movie';
              final progress = (isSeries && totE != null && totE > 0) ? (curE / totE).clamp(0.0, 1.0) : 0.0;
              final dateStr = _dateRange(m);

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(_ic(type), color: _col(status)),
                      title: Text(m['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text([_lab(status), if (dateStr.isNotEmpty) dateStr].join(' · '), style: TextStyle(fontSize: 12, color: _col(status))),
                          if (isSeries && totE != null) Text('E$curE / $totE', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                      trailing: isSeries && status == 'watching' ? Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.red), onPressed: () => _bump(m, -1)),
                        Text('${curE + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        IconButton(icon: const Icon(Icons.add_circle, color: Colors.green), onPressed: () => _bump(m, 1)),
                      ]) : const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditWatchPage(item: m))).then((_) => _load()),
                    ),
                    if (isSeries && totE != null && status == 'watching')
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: LinearProgressIndicator(value: progress, minHeight: 4, borderRadius: BorderRadius.circular(2), backgroundColor: Colors.grey.withOpacity(0.2), valueColor: AlwaysStoppedAnimation(_col(status))),
                      ),
                  ],
                ),
              );
            })),
      ]),
      floatingActionButton: FloatingActionButton(heroTag: 'watch_fab', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditWatchPage())).then((_) => _load()), child: const Icon(Icons.add)),
    );
  }
}

class EditWatchPage extends StatefulWidget {
  final Map<String, dynamic>? item;
  const EditWatchPage({super.key, this.item});
  @override State<EditWatchPage> createState() => _EditWatchPageState();
}

class _EditWatchPageState extends State<EditWatchPage> {
  final _title = TextEditingController(); final _seasons = TextEditingController(); final _episodes = TextEditingController();
  String _type = 'series'; String _status = 'watching'; int _curS = 0; int _curE = 0;
  DateTime? _startDate; DateTime? _endDate;

  @override void initState() {
    super.initState();
    final e = widget.item;
    if (e != null) {
      _title.text = e['title']; _type = e['item_type']; _status = e['status'];
      _curS = e['current_season'] ?? 0; _curE = e['current_episode'] ?? 0;
      if (e['total_seasons'] != null) _seasons.text = '${e['total_seasons']}';
      if (e['total_episodes'] != null) _episodes.text = '${e['total_episodes']}';
      if (e['start_date'] != null && e['start_date'].toString().isNotEmpty) _startDate = DateTime.parse(e['start_date']);
      if (e['end_date'] != null && e['end_date'].toString().isNotEmpty) _endDate = DateTime.parse(e['end_date']);
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.item == null ? 'Add to Watchlist' : 'Edit Item')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(value: _type, decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()), items: ['movie', 'series', 'anime'].map((v) => DropdownMenuItem(value: v, child: Text(v.toUpperCase()))).toList(), onChanged: (v) => setState(() => _type = v!)),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(value: _status, decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()), items: ['upcoming', 'watching', 'completed', 'dropped'].map((v) => DropdownMenuItem(value: v, child: Text(v.toUpperCase()))).toList(), onChanged: (v) => setState(() => _status = v!)),
        const SizedBox(height: 16),
        if (_type != 'movie') Row(children: [
          Expanded(child: TextField(controller: _seasons, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Seasons', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _episodes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Episodes', border: OutlineInputBorder()))),
        ]),
        const SizedBox(height: 16),
        
        // Date Pickers
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today, size: 16),
            label: Text(_startDate == null ? 'Start Date' : DateFormat('d MMM yyyy').format(_startDate!)),
            onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _startDate = p);
            },
          )),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(
            icon: const Icon(Icons.event_available, size: 16),
            label: Text(_endDate == null ? 'End Date' : DateFormat('d MMM yyyy').format(_endDate!)),
            onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: _startDate ?? DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (p != null) setState(() => _endDate = p);
            },
          )),
        ]),
        
        const SizedBox(height: 24),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () async {
          if (_title.text.trim().isEmpty) return;
          final map = {
            'title': _title.text.trim(), 'item_type': _type, 'status': _status,
            'current_season': _curS, 'current_episode': _curE,
            'total_seasons': int.tryParse(_seasons.text), 'total_episodes': int.tryParse(_episodes.text),
            'start_date': _startDate != null ? DateFormat('yyyy-MM-dd').format(_startDate!) : null,
            'end_date': _endDate != null ? DateFormat('yyyy-MM-dd').format(_endDate!) : null,
            'updated_at': DateTime.now().toIso8601String(),
            if (widget.item == null) 'created_at': DateTime.now().toIso8601String(),
          };
          if (widget.item == null) await DB.insertWatch(map);
          else await DB.updateWatch(widget.item!['id'], map);
          if (mounted) Navigator.pop(context);
        }, child: const Text('Save')),
      ]),
    );
  }
}
