import 'package:flutter/material.dart';
import '../models.dart';
import '../db.dart';

class WatchPage extends StatefulWidget {
  const WatchPage({super.key});
  @override State<WatchPage> createState() => _WatchPageState();
}
class _WatchPageState extends State<WatchPage> {
  List<Map<String, dynamic>> _items = []; bool _loading = true;
  String _filter = 'all';
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final i = await DB.allWatch();
    setState(() { _items = i; _loading = false; });
  }
  Future<void> _add() async {
    final created = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => const EditWatchSheet());
    if (created == true) _load();
  }
  Future<void> _edit(Map<String, dynamic> item) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => EditWatchSheet(existing: item));
    if (saved == true) _load();
  }
  Future<void> _bump(Map<String, dynamic> item, int d) async {
    final cur = (item['current_episode'] as int?) ?? 0;
    final tot = (item['total_episodes'] as int?) ?? 9999;
    final next = (cur + d).clamp(0, tot);
    await DB.updateWatch(item['id'] as int, {
      'current_episode': next,
      'updated_at': fmtDate(DateTime.now()),
      if (tot > 0 && next >= tot && item['status'] != 'completed') 'status': 'completed',
    });
    _load();
  }
  IconData _ic(String t) => t == 'movie' ? Icons.movie : t == 'anime' ? Icons.animation : Icons.tv;
  Color _col(String s) => s == 'completed' ? Colors.green : s == 'watching' ? Colors.blue : s == 'dropped' ? Colors.grey : Colors.orange;
  String _lab(String s) => s == 'upcoming' ? 'Upcoming' : s == 'watching' ? 'Watching' : s == 'completed' ? 'Completed' : 'Dropped';
  @override Widget build(BuildContext c) {
    final vis = _filter == 'all' ? _items : _items.where((i) => i['status'] == _filter).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Watchlist')),
      body: Column(children: [
        SingleChildScrollView(scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            ChoiceChip(label: const Text('All'), selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Upcoming'), selected: _filter == 'upcoming', onSelected: (_) => setState(() => _filter = 'upcoming')),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Watching'), selected: _filter == 'watching', onSelected: (_) => setState(() => _filter = 'watching')),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Completed'), selected: _filter == 'completed', onSelected: (_) => setState(() => _filter = 'completed')),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Dropped'), selected: _filter == 'dropped', onSelected: (_) => setState(() => _filter = 'dropped')),
          ])),
        const Divider(height: 1),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator())
          : vis.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(32),
                child: Text(_filter == 'all' ? 'No items yet.\nTap + to add a movie or series.' : 'No items in this filter.',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey))))
            : ListView.builder(padding: const EdgeInsets.only(bottom: 100), itemCount: vis.length,
                itemBuilder: (_, i) {
                  final m = vis[i];
                  final type = m['item_type'] as String;
                  final status = m['status'] as String;
                  final curS = (m['current_season'] as int?) ?? 0;
                  final curE = (m['current_episode'] as int?) ?? 0;
                  final totS = m['total_seasons'] as int?;
                  final totE = m['total_episodes'] as int?;
                  final rating = m['rating'] as num?;
                  final isSeries = type != 'movie';
                  return Card(margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      leading: Icon(_ic(type), color: _col(status)),
                      title: Text(m['title'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text([
                        _lab(status),
                        if (isSeries && totS != null) 'S$curS/$totS',
                        if (isSeries && totE != null) 'E$curE/$totE',
                        if (rating != null) '⭐ ${rating.toStringAsFixed(1)}',
                      ].join(' · '), style: TextStyle(fontSize: 12, color: _col(status))),
                      trailing: isSeries && status == 'watching'
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () => _bump(m, -1)),
                            IconButton(icon: const Icon(Icons.add_circle, color: Colors.green), onPressed: () => _bump(m, 1)),
                          ])
                        : const Icon(Icons.chevron_right),
                      onTap: () => _edit(m),
                      onLongPress: () => _edit(m),
                    ));
                })),
      ]),
      floatingActionButton: FloatingActionButton(
        heroTag: 'watch_page_fab',
        onPressed: _add, child: const Icon(Icons.add)),
    );
  }
}

class EditWatchSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const EditWatchSheet({super.key, this.existing});
  @override State<EditWatchSheet> createState() => _EditWatchSheetState();
}
class _EditWatchSheetState extends State<EditWatchSheet> {
  final _title = TextEditingController();
  final _seasons = TextEditingController();
  final _episodes = TextEditingController();
  final _notes = TextEditingController();
  String _type = 'series'; String _status = 'watching';
  int _curS = 0; int _curE = 0; double _rating = 0;
  @override void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _title.text = e['title'] as String; _type = e['item_type'] as String; _status = e['status'] as String;
      _curS = (e['current_season'] as int?) ?? 0; _curE = (e['current_episode'] as int?) ?? 0;
      final ts = e['total_seasons'] as int?; if (ts != null) _seasons.text = '$ts';
      final te = e['total_episodes'] as int?; if (te != null) _episodes.text = '$te';
      final r = e['rating'] as num?; if (r != null) _rating = r.toDouble();
      _notes.text = (e['notes'] as String?) ?? '';
    }
  }
  @override void dispose() { _title.dispose(); _seasons.dispose(); _episodes.dispose(); _notes.dispose(); super.dispose(); }
  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    final map = {
      'title': _title.text.trim(), 'item_type': _type, 'status': _status,
      'current_season': _curS, 'current_episode': _curE,
      'total_seasons': int.tryParse(_seasons.text.trim()),
      'total_episodes': int.tryParse(_episodes.text.trim()),
      'rating': _rating == 0 ? null : _rating,
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      'updated_at': fmtDate(DateTime.now()),
      if (widget.existing == null) 'created_at': fmtDate(DateTime.now()),
    };
    if (widget.existing == null) await DB.insertWatch(map);
    else await DB.updateWatch(widget.existing!['id'] as int, map);
    if (mounted) Navigator.of(context).pop(true);
  }
  Future<void> _delete() async {
    if (widget.existing == null) return;
    await DB.deleteWatch(widget.existing!['id'] as int);
    if (mounted) Navigator.of(context).pop(true);
  }
  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.existing == null ? 'Add to Watchlist' : 'Edit Item', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _title, autofocus: widget.existing == null,
          decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        const Text('Type', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          ChoiceChip(label: const Text('Movie'), selected: _type == 'movie', onSelected: (_) => setState(() => _type = 'movie')),
          ChoiceChip(label: const Text('Web Series'), selected: _type == 'series', onSelected: (_) => setState(() => _type = 'series')),
          ChoiceChip(label: const Text('Anime'), selected: _type == 'anime', onSelected: (_) => setState(() => _type = 'anime')),
        ]),
        const SizedBox(height: 12),
        const Text('Status', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          ChoiceChip(label: const Text('Upcoming'), selected: _status == 'upcoming', onSelected: (_) => setState(() => _status = 'upcoming')),
          ChoiceChip(label: const Text('Watching'), selected: _status == 'watching', onSelected: (_) => setState(() => _status = 'watching')),
          ChoiceChip(label: const Text('Completed'), selected: _status == 'completed', onSelected: (_) => setState(() => _status = 'completed')),
          ChoiceChip(label: const Text('Dropped'), selected: _status == 'dropped', onSelected: (_) => setState(() => _status = 'dropped')),
        ]),
        if (_type != 'movie') ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: _seasons, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Total seasons', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _episodes, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Total episodes', border: OutlineInputBorder()))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            const Text('S: '),
            IconButton(icon: const Icon(Icons.remove), onPressed: () => setState(() => _curS = (_curS - 1).clamp(0, 999))),
            Text('$_curS'),
            IconButton(icon: const Icon(Icons.add), onPressed: () => setState(() => _curS++)),
            const SizedBox(width: 12),
            const Text('E: '),
            IconButton(icon: const Icon(Icons.remove), onPressed: () => setState(() => _curE = (_curE - 1).clamp(0, 9999))),
            Text('$_curE'),
            IconButton(icon: const Icon(Icons.add), onPressed: () => setState(() => _curE++)),
          ]),
        ],
        Row(children: [
          const Text('Rating: '),
          Expanded(child: Slider(value: _rating, min: 0, max: 10, divisions: 20,
            label: _rating == 0 ? 'Not rated' : _rating.toStringAsFixed(1),
            onChanged: (v) => setState(() => _rating = v))),
          Text(_rating == 0 ? '-' : _rating.toStringAsFixed(1)),
        ]),
        TextField(controller: _notes, maxLines: 2,
          decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        FilledButton(onPressed: _save, child: Text(widget.existing == null ? 'Add' : 'Update')),
        if (widget.existing != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _delete, child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
        const SizedBox(height: 8),
      ])));
  }
}

