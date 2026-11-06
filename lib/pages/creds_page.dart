import 'package:flutter/material.dart';
import '../models.dart';
import '../db.dart';

class CredsPage extends StatefulWidget {
  const CredsPage({super.key});
  @override State<CredsPage> createState() => _CredsPageState();
}
class _CredsPageState extends State<CredsPage> {
  List<Map<String, dynamic>> _creds = []; bool _loading = true;
  final Set<int> _visible = {};
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await DB.allCreds();
    setState(() { _creds = r; _loading = false; });
  }
  Future<void> _add() async {
    final created = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => const EditCredSheet());
    if (created == true) _load();
  }
  Future<void> _edit(Map<String, dynamic> c) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => EditCredSheet(existing: c));
    if (saved == true) _load();
  }
  IconData _mediaIcon(String m) {
    final s = m.toLowerCase();
    if (s.contains('gmail') || s.contains('mail')) return Icons.email;
    if (s.contains('insta')) return Icons.camera_alt;
    if (s.contains('face')) return Icons.facebook;
    if (s.contains('whats')) return Icons.chat;
    if (s.contains('tele')) return Icons.send;
    if (s.contains('twit')) return Icons.alternate_email;
    if (s.contains('bank')) return Icons.account_balance;
    if (s.contains('git')) return Icons.code;
    return Icons.key;
  }
  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Credentials')),
      body: Column(children: [
        Container(width: double.infinity, padding: const EdgeInsets.all(10),
          color: Colors.amber.withOpacity(0.2),
          child: const Row(children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 18),
            SizedBox(width: 8),
            Expanded(child: Text('Stored locally on this device only. Not encrypted — keep phone locked.',
              style: TextStyle(fontSize: 12))),
          ])),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator())
          : _creds.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(32),
                child: Text('No credentials saved.\nTap + to add one.',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey))))
            : ListView.builder(padding: const EdgeInsets.only(bottom: 100), itemCount: _creds.length,
                itemBuilder: (_, i) {
                  final cr = _creds[i];
                  final id = cr['id'] as int;
                  final media = cr['media'] as String;
                  final account = cr['account_name'] as String?;
                  final username = cr['username'] as String?;
                  final password = cr['password'] as String?;
                  final phone = cr['phone'] as String?;
                  final link = cr['link'] as String?;
                  final vis = _visible.contains(id);
                  return Card(margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      leading: Icon(_mediaIcon(media)),
                      title: Text('$media${account != null && account.isNotEmpty ? " · $account" : ""}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (username != null && username.isNotEmpty) Text('👤 $username', style: const TextStyle(fontSize: 12)),
                        if (phone != null && phone.isNotEmpty) Text('📞 $phone', style: const TextStyle(fontSize: 12)),
                        if (password != null && password.isNotEmpty)
                          Row(children: [
                            Text('🔑 ${vis ? password : "•" * password.length}',
                              style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                            IconButton(iconSize: 16, padding: EdgeInsets.zero, constraints: const BoxConstraints(),
                              icon: Icon(vis ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => vis ? _visible.remove(id) : _visible.add(id))),
                          ]),
                        if (link != null && link.isNotEmpty)
                          Text('🔗 $link', style: const TextStyle(fontSize: 12, color: Colors.blue)),
                      ]),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () => _edit(cr),
                    ));
                })),
      ]),
      floatingActionButton: FloatingActionButton(
        heroTag: 'creds_page_fab',
        onPressed: _add, child: const Icon(Icons.add)),
    );
  }
}

class EditCredSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const EditCredSheet({super.key, this.existing});
  @override State<EditCredSheet> createState() => _EditCredSheetState();
}
class _EditCredSheetState extends State<EditCredSheet> {
  final _media = TextEditingController();
  final _account = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _link = TextEditingController();
  final _notes = TextEditingController();
  bool _showPw = false;
  @override void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _media.text = e['media'] as String;
      _account.text = (e['account_name'] as String?) ?? '';
      _username.text = (e['username'] as String?) ?? '';
      _password.text = (e['password'] as String?) ?? '';
      _phone.text = (e['phone'] as String?) ?? '';
      _link.text = (e['link'] as String?) ?? '';
      _notes.text = (e['notes'] as String?) ?? '';
    }
  }
  @override void dispose() {
    _media.dispose(); _account.dispose(); _username.dispose(); _password.dispose();
    _phone.dispose(); _link.dispose(); _notes.dispose(); super.dispose();
  }
  Future<void> _save() async {
    if (_media.text.trim().isEmpty) return;
    final map = {
      'media': _media.text.trim(),
      'account_name': _account.text.trim().isEmpty ? null : _account.text.trim(),
      'username': _username.text.trim().isEmpty ? null : _username.text.trim(),
      'password': _password.text.trim().isEmpty ? null : _password.text.trim(),
      'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      'link': _link.text.trim().isEmpty ? null : _link.text.trim(),
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      if (widget.existing == null) 'created_at': fmtDate(DateTime.now()),
    };
    if (widget.existing == null) await DB.insertCred(map);
    else await DB.updateCred(widget.existing!['id'] as int, map);
    if (mounted) Navigator.of(context).pop(true);
  }
  Future<void> _delete() async {
    if (widget.existing == null) return;
    await DB.deleteCred(widget.existing!['id'] as int);
    if (mounted) Navigator.of(context).pop(true);
  }
  @override Widget build(BuildContext c) {
    final pad = MediaQuery.of(c).viewInsets.bottom;
    return Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + pad), child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.existing == null ? 'Add Credential' : 'Edit Credential', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        TextField(controller: _media, autofocus: widget.existing == null,
          decoration: const InputDecoration(labelText: 'Media / Platform (Gmail, Instagram...)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _account,
          decoration: const InputDecoration(labelText: 'Account name (Personal, Work...)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _username,
          decoration: const InputDecoration(labelText: 'Username / Email', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _password, obscureText: !_showPw,
          decoration: InputDecoration(labelText: 'Password', border: const OutlineInputBorder(),
            suffixIcon: IconButton(icon: Icon(_showPw ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _showPw = !_showPw)))),
        const SizedBox(height: 12),
        TextField(controller: _phone, keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone number (login with number)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _link, keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Login link (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _notes, maxLines: 2,
          decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        FilledButton(onPressed: _save, child: Text(widget.existing == null ? 'Save' : 'Update')),
        if (widget.existing != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _delete, child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
        const SizedBox(height: 8),
      ])));
  }
}

