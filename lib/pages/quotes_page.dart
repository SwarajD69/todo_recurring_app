import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../db.dart';
import '../models.dart';

class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key});
  @override State<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends State<QuotesScreen> {
  List<Quote> _quotes = [];
  Quote? _today;
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _quotes = await DB.allQuotes();
      _today = await DB.todayQuote();
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addOrEdit({Quote? existing}) async {
    final tCtrl = TextEditingController(text: existing?.text ?? '');
    final aCtrl = TextEditingController(text: existing?.author ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Quote' : 'Edit Quote'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: tCtrl, autofocus: existing == null, maxLines: 3, decoration: const InputDecoration(labelText: 'Quote', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: aCtrl, decoration: const InputDecoration(labelText: 'Author (optional)', border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && tCtrl.text.trim().isNotEmpty) {
      if (existing == null) {
        await DB.addQuote(Quote(text: tCtrl.text.trim(), author: aCtrl.text.trim().isEmpty ? null : aCtrl.text.trim()));
      } else {
        await DB.updateQuote(existing.id!, tCtrl.text.trim(), aCtrl.text.trim().isEmpty ? null : aCtrl.text.trim());
      }
      _load();
    }
  }

  Future<void> _delete(Quote q) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete quote?'),
      content: Text(q.text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ));
    if (ok == true) { await DB.deleteQuote(q.id!); _load(); }
  }

  void _copy(Quote q) {
    final text = q.author != null ? '"${q.text}"\n— ${q.author}' : '"${q.text}"';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('📋 Quote copied to clipboard!')));
  }

  Future<void> _exportQuotes() async {
    if (_quotes.isEmpty) return;
    try {
      final data = {
        'app': 'StudyBuddy',
        'type': 'quotes_export',
        'version': 1,
        'exported_at': DateTime.now().toIso8601String(),
        'count': _quotes.length,
        'quotes': _quotes.map((q) => {'text': q.text, 'author': q.author}).toList(),
      };
      final str = const JsonEncoder.withIndent('  ').convert(data);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/quotes_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(str);
      await Share.shareXFiles([XFile(file.path)], text: 'My quotes (${_quotes.length})');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quotes'),
        actions: [
          IconButton(icon: const Icon(Icons.ios_share), tooltip: 'Export Quotes', onPressed: _exportQuotes),
        ],
      ),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _quotes.isEmpty ? const Center(child: Text('No quotes yet.\nTap + to add your first one.', textAlign: TextAlign.center))
        : ListView.builder(padding: const EdgeInsets.only(bottom: 80), itemCount: _quotes.length, itemBuilder: (_, i) {
            final q = _quotes[i];
            final isToday = _today?.id == q.id;
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: Icon(isToday ? Icons.star : Icons.format_quote, color: isToday ? Colors.amber : Colors.grey),
                title: Text(q.text, style: const TextStyle(fontWeight: FontWeight.w500)),
                subtitle: Text(
                  [if (q.author != null && q.author!.isNotEmpty) '— ${q.author}', if (isToday) 'Today\'s Quote'].join(' · '),
                  style: TextStyle(color: isToday ? Colors.amber[700] : Colors.grey, fontWeight: isToday ? FontWeight.bold : null),
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'copy') _copy(q);
                    if (v == 'edit') _addOrEdit(existing: q);
                    if (v == 'delete') _delete(q);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'copy', child: Row(children: [Icon(Icons.copy, size: 18), SizedBox(width: 8), Text('Copy')])),
                    const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, size: 18), SizedBox(width: 8), Text('Edit')])),
                    const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, size: 18, color: Colors.red), SizedBox(width: 8), Text('Delete', style: TextStyle(color: Colors.red))])),
                  ],
                ),
              ),
            );
          }),
      floatingActionButton: FloatingActionButton(
        heroTag: 'quotes_fab',
        onPressed: () => _addOrEdit(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
