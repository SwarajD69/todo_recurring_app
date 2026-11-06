import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import '../models.dart';
import '../db.dart';

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});
  @override State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  int? _currentFolderId;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _breadcrumb = [];
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items = await DB.folderContents(_currentFolderId);
    final crumbs = await DB.folderPath(_currentFolderId);
    setState(() { _items = items; _breadcrumb = crumbs; _loading = false; });
  }

  void _enterFolder(int id) { setState(() => _currentFolderId = id); _load(); }
  void _goUp() {
    if (_breadcrumb.isEmpty) return;
    final parent = _breadcrumb.length > 1 ? _breadcrumb[_breadcrumb.length - 2]['id'] as int : null;
    setState(() => _currentFolderId = parent);
    _load();
  }
  void _jumpTo(int? id) { setState(() => _currentFolderId = id); _load(); }

  Future<void> _openFile(String path) async {
    try { await OpenFile.open(path); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cannot open: $e'))); }
  }

  Future<void> _newFolder() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('New Folder'),
      content: TextField(controller: ctrl, autofocus: true,
        decoration: const InputDecoration(labelText: 'Folder name', border: OutlineInputBorder())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
      ]));
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await DB.createFolder(ctrl.text.trim(), _currentFolderId);
      _load();
    }
  }

  Future<void> _uploadFile() async {
    final res = await FilePicker.pickFile();
    if (res == null || res.path == null) return;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final notesDir = Directory(p.join(appDir.path, 'notes'));
      if (!await notesDir.exists()) await notesDir.create(recursive: true);
      final uniqueName = '${DateTime.now().millisecondsSinceEpoch}_${res.name}';
      final localPath = p.join(notesDir.path, uniqueName);
      await File(res.path!).copy(localPath);
      await DB.addFile(_currentFolderId, res.name, localPath);
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  Future<void> _showAddMenu() async {
    final a = await showModalBottomSheet<String>(context: context, builder: (_) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.create_new_folder_outlined),
          title: const Text('New Folder'), onTap: () => Navigator.pop(context, 'folder')),
        ListTile(leading: const Icon(Icons.upload_file_outlined),
          title: const Text('Upload File'), onTap: () => Navigator.pop(context, 'file')),
      ])));
    if (a == 'folder') await _newFolder();
    if (a == 'file') await _uploadFile();
  }

  Future<void> _itemMenu(Map<String, dynamic> item) async {
    final isFolder = item['type'] == 'folder';
    final a = await showModalBottomSheet<String>(context: context, builder: (_) => SafeArea(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        if (isFolder) ListTile(leading: const Icon(Icons.drive_file_rename_outline),
          title: const Text('Rename folder'), onTap: () => Navigator.pop(context, 'rename')),
        ListTile(leading: const Icon(Icons.delete_outline, color: Colors.red),
          title: Text(isFolder ? 'Delete folder + contents' : 'Delete file', style: const TextStyle(color: Colors.red)),
          onTap: () => Navigator.pop(context, 'delete')),
      ])));
    if (a == 'rename') {
      final ctrl = TextEditingController(text: item['name'] as String);
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        title: const Text('Rename folder'),
        content: TextField(controller: ctrl, autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Rename')),
        ]));
      if (ok == true && ctrl.text.trim().isNotEmpty) {
        await DB.renameFolder(item['id'] as int, ctrl.text.trim());
        _load();
      }
    }
    if (a == 'delete') {
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        title: Text(isFolder ? 'Delete this folder and everything inside?' : 'Delete this file?'),
        content: Text((item['name'] ?? item['file_name'] ?? '').toString()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ]));
      if (ok == true) {
        if (isFolder) await DB.deleteFolder(item['id'] as int);
        else await DB.deleteFile(item['id'] as int, item['file_path'] as String);
        _load();
      }
    }
  }

  IconData _iconFor(String name) {
    final l = name.toLowerCase();
    if (l.endsWith('.pdf')) return Icons.picture_as_pdf;
    if (l.endsWith('.png') || l.endsWith('.jpg') || l.endsWith('.jpeg')) return Icons.image;
    if (l.endsWith('.mp4') || l.endsWith('.mov')) return Icons.video_file;
    if (l.endsWith('.doc') || l.endsWith('.docx')) return Icons.description;
    return Icons.insert_drive_file;
  }

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(
        leading: _currentFolderId != null
          ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _goUp)
          : null,
        title: const Text('Class Notes'),
        actions: [
          if (_items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Delete all in this folder',
              onPressed: () async {
                final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
                  title: const Text('Delete all contents?'),
                  content: const Text('This removes every folder and file shown here.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete all')),
                  ]));
                if (ok == true) {
                  for (final it in _items) {
                    if (it['type'] == 'folder') await DB.deleteFolder(it['id'] as int);
                    else await DB.deleteFile(it['id'] as int, it['file_path'] as String);
                  }
                  _load();
                }
              }),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 44,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              InkWell(
                onTap: () => _jumpTo(null),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Row(children: const [
                    Icon(Icons.home_outlined, size: 16),
                    SizedBox(width: 4),
                    Text('Root', style: TextStyle(fontSize: 13)),
                  ])),
              ),
              for (int i = 0; i < _breadcrumb.length; i++) ...[
                const Icon(Icons.chevron_right, size: 14),
                InkWell(
                  onTap: () => _jumpTo(_breadcrumb[i]['id'] as int),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                    child: Text(_breadcrumb[i]['name'] as String,
                      style: TextStyle(fontSize: 13,
                        fontWeight: i == _breadcrumb.length - 1 ? FontWeight.bold : FontWeight.normal))),
                ),
              ],
            ]),
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(32),
                child: Text(_currentFolderId == null
                    ? 'No notes yet.\nTap + to create a folder or upload a file.'
                    : 'This folder is empty.\nTap + to add a folder or file.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey))))
            : ListView.separated(
                itemCount: _items.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 56),
                itemBuilder: (_, i) {
                  final it = _items[i];
                  final isFolder = it['type'] == 'folder';
                  final name = isFolder ? it['name'] as String : it['file_name'] as String;
                  return ListTile(
                    leading: isFolder
                      ? const Icon(Icons.folder, color: Colors.amber, size: 32)
                      : Icon(_iconFor(name), color: Theme.of(c).colorScheme.primary, size: 28),
                    title: Text(name),
                    subtitle: isFolder
                      ? const Text('Folder', style: TextStyle(fontSize: 11, color: Colors.grey))
                      : Text('Added ${it['created_at']}', style: const TextStyle(fontSize: 11)),
                    trailing: IconButton(icon: const Icon(Icons.more_vert),
                      onPressed: () => _itemMenu(it)),
                    onTap: isFolder
                      ? () => _enterFolder(it['id'] as int)
                      : () => _openFile(it['file_path'] as String),
                  );
                })),
      ]),
      floatingActionButton: FloatingActionButton(
        heroTag: 'notes_page_fab',
        
        onPressed: _showAddMenu, child: const Icon(Icons.add)),
    );
  }
}

