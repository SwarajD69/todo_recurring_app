import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models.dart';
import '../db.dart';

class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key});
  @override State<QuotesScreen> createState() => _QuotesScreenState();
}
class _QuotesScreenState extends State<QuotesScreen> {
  List<Quote> _quotes = []; Quote? _today; bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final q = await DB.allQuotes(); final t = await DB.todayQuote();
    setState(() { _quotes = q; _today = t; _loading = false; });
  }
  Future<void> _add() async {
    final ctrl = TextEditingController(); final ac = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Add quote'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: ctrl, autofocus: true, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Quote', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: ac,
          decoration: const InputDecoration(labelText: 'Author (optional)', border: OutlineInputBorder())),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
      ]));
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await DB.addQuote(Quote(text: ctrl.text.trim(), author: ac.text.trim().isEmpty ? null : ac.text.trim()));
      _load();
    }
  }
  Future<void> _del(Quote q) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete quote?'),
      content: Text(q.text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ]));
    if (ok == true) { await DB.deleteQuote(q.id!); _load(); }
  }

  Future<void> _exportQuotes() async {
    final quotes = await DB.allQuotes();
    if (quotes.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No quotes to export')));
      return;
    }
    try {
      final data = {
        'app': 'StudyBuddy',
        'type': 'quotes_export',
        'version': 1,
        'exported_at': DateTime.now().toIso8601String(),
        'count': quotes.length,
        'quotes': quotes.map((q) => {'text': q.text, 'author': q.author}).toList(),
      };
      final str = const JsonEncoder.withIndent('  ').convert(data);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/quotes_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(str);
      await Share.shareXFiles([XFile(file.path)], text: 'My quotes (${quotes.length})');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')));
    }
  }

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quotes'), actions: [
        IconButton(icon: const Icon(Icons.ios_share),
          tooltip: 'Export quotes', onPressed: _exportQuotes),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _quotes.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(32),
              child: Text('No quotes yet.\nTap + to add your first one.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))))
          : ListView.builder(padding: const EdgeInsets.only(bottom: 80), itemCount: _quotes.length,
              itemBuilder: (_, i) {
                final q = _quotes[i]; final isToday = _today?.id == q.id;
                return Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    leading: Icon(isToday ? Icons.star : Icons.format_quote,
                      color: isToday ? Theme.of(c).colorScheme.primary : Colors.grey),
                    title: Text(q.text),
                    subtitle: Text([
                      if (q.author != null && q.author!.isNotEmpty) '— ${q.author}',
                      if (isToday) 'Today\'s quote',
                    ].join(' · '), style: TextStyle(color: isToday ? Theme.of(c).colorScheme.primary : Colors.grey)),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _del(q)),
                  ));
              }),
      floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)),
    );
  }
}

