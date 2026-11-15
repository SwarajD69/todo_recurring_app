import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db.dart';

class CredsPage extends StatefulWidget {
  const CredsPage({super.key});
  @override State<CredsPage> createState() => _CredsPageState();
}

class _CredsPageState extends State<CredsPage> {
  List<Map<String, dynamic>> _creds = [];
  bool _loading = true;
  final Set<int> _visible = {};

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try { _creds = await DB.allCreds(); } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addOrEdit({Map<String, dynamic>? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, 
      builder: (_) => EditCredSheet(existing: existing)
    );
    if (saved == true) _load();
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Delete Credential?'),
      content: const Text('This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ],
    ));
    if (ok == true) { await DB.deleteCred(id); _load(); }
  }

  void _copy(String text, String label) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('📋 $label copied!')));
  }

  IconData _iconFor(String media) {
    final s = media.toLowerCase();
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

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Credentials')),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _creds.isEmpty ? const Center(child: Text('No credentials saved.\nTap + to add one.', textAlign: TextAlign.center))
        : ListView.builder(
            padding: const EdgeInsets.only(bottom: 100),
            itemCount: _creds.length,
            itemBuilder: (_, i) {
              final cr = _creds[i];
              final id = cr['id'] as int;
              final isVisible = _visible.contains(id);
              final pw = cr['password'] as String? ?? '';

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      CircleAvatar(child: Icon(_iconFor(cr['media'] ?? ''), size: 20)),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${cr['media']}${cr['account_name'] != null ? " · ${cr['account_name']}" : ""}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        if (cr['username'] != null) Text(cr['username'], style: const TextStyle(color: Colors.grey, fontSize: 12)),
                      ])),
                      PopupMenuButton<String>(
                        onSelected: (v) { if (v == 'edit') _addOrEdit(existing: cr); if (v == 'delete') _delete(id); },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Edit')),
                          const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                        ],
                      ),
                    ]),
                    const SizedBox(height: 12),
                    if (cr['phone'] != null) _copyRow(Icons.phone, cr['phone'], 'Phone'),
                    if (cr['link'] != null) _copyRow(Icons.link, cr['link'], 'Link'),
                    if (pw.isNotEmpty) Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        const Icon(Icons.lock, size: 18, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(child: Text(isVisible ? pw : '•' * pw.length, style: const TextStyle(fontFamily: 'monospace', fontSize: 14))),
                        IconButton(icon: Icon(isVisible ? Icons.visibility_off : Icons.visibility, size: 18), onPressed: () => setState(() => isVisible ? _visible.remove(id) : _visible.add(id))),
                        IconButton(icon: const Icon(Icons.copy, size: 18, color: Colors.blue), onPressed: () => _copy(pw, 'Password')),
                      ]),
                    ),
                  ]),
                ),
              );
            },
          ),
      floatingActionButton: FloatingActionButton(heroTag: 'creds_fab', onPressed: () => _addOrEdit(), child: const Icon(Icons.add)),
    );
  }

  Widget _copyRow(IconData icon, String text, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        IconButton(icon: const Icon(Icons.copy, size: 18, color: Colors.blue), onPressed: () => _copy(text, label)),
      ]),
    );
  }
}

class EditCredSheet extends StatefulWidget {
  final Map<String, dynamic>? existing;
  const EditCredSheet({super.key, this.existing});
  @override State<EditCredSheet> createState() => _EditCredSheetState();
}

class _EditCredSheetState extends State<EditCredSheet> {
  final _media = TextEditingController(); final _account = TextEditingController();
  final _username = TextEditingController(); final _password = TextEditingController();
  final _phone = TextEditingController(); final _link = TextEditingController();
  bool _showPw = false;

  @override void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _media.text = e['media'] ?? ''; _account.text = e['account_name'] ?? '';
      _username.text = e['username'] ?? ''; _password.text = e['password'] ?? '';
      _phone.text = e['phone'] ?? ''; _link.text = e['link'] ?? '';
    }
  }

  @override Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.existing == null ? 'Add Credential' : 'Edit Credential', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        TextField(controller: _media, autofocus: widget.existing == null, decoration: const InputDecoration(labelText: 'Platform (e.g. Gmail, Instagram)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: _account, decoration: const InputDecoration(labelText: 'Account Name (e.g. Personal, Work)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: _username, decoration: const InputDecoration(labelText: 'Username / Email', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: _password, obscureText: !_showPw, decoration: InputDecoration(labelText: 'Password', border: const OutlineInputBorder(), suffixIcon: IconButton(icon: Icon(_showPw ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _showPw = !_showPw)))),
        const SizedBox(height: 8),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone Number (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: _link, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Login URL (optional)', border: OutlineInputBorder())),
        const SizedBox(height: 16),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), onPressed: () async {
          if (_media.text.trim().isEmpty) return;
          final map = {
            'media': _media.text.trim(), 'account_name': _account.text.trim().isEmpty ? null : _account.text.trim(),
            'username': _username.text.trim().isEmpty ? null : _username.text.trim(),
            'password': _password.text.trim().isEmpty ? null : _password.text.trim(),
            'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            'link': _link.text.trim().isEmpty ? null : _link.text.trim(),
            if (widget.existing == null) 'created_at': DateTime.now().toIso8601String(),
          };
          if (widget.existing == null) await DB.insertCred(map);
          else await DB.updateCred(widget.existing!['id'], map);
          if (mounted) Navigator.pop(context, true);
        }, child: Text(widget.existing == null ? 'Save' : 'Update')),
      ]),
    );
  }
}
