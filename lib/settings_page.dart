import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'usage_helper.dart';
import 'pin_helper.dart';
import 'backup_helper.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback? onRefreshAll;
  const SettingsPage({super.key, this.onRefreshAll});
  @override State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _pinEnabled = false;
  bool _busy = false;
  int _dayCount = 1;
  int _streak = 1;
  String _lastBackupText = '';
  bool _backupDue = false;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final enabled = await PinHelper.isEnabled();
    final day = await UsageHelper.dayCount();
    final streak = await UsageHelper.streak();
    final backupText = await BackupHelper.getLastBackupStatus();
    final backupDue = await BackupHelper.shouldRemindBackup();
    if (!mounted) return;
    setState(() {
      _pinEnabled = enabled;
      _dayCount = day;
      _streak = streak;
      _lastBackupText = backupText;
      _backupDue = backupDue;
    });
  }

  Future<void> _togglePin(bool val) async {
    if (val) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        title: const Text('Set New PIN'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: true, decoration: const InputDecoration(hintText: 'Enter 4-digit PIN')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ));
      if (ok == true && ctrl.text.length == 4) {
        await PinHelper.setPin(ctrl.text);
        setState(() => _pinEnabled = true);
      }
    } else {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        title: const Text('Disable PIN'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: true, decoration: const InputDecoration(hintText: 'Enter current PIN')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Disable')),
        ],
      ));
      if (ok == true) {
        final valid = await PinHelper.verify(ctrl.text);
        if (valid) {
          await PinHelper.disable();
          setState(() => _pinEnabled = false);
        } else {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wrong PIN')));
        }
      }
    }
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      await BackupHelper.shareBackup();
      await _load(); // Refresh the backup status card (turns green)
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup ready — pick a destination')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _import() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Import backup?'),
      content: const Text('This REPLACES all current data with the backup contents.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Import')),
      ],
    ));
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final count = await BackupHelper.importFromFile();
      if (count > 0) {
        await _load();
        widget.onRefreshAll?.call();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Imported successfully')));
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Import failed: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _busy ? const Center(child: CircularProgressIndicator()) : ListView(children: [
        Card(
          margin: const EdgeInsets.all(12),
          color: Theme.of(c).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Column(children: [
                Text('Day $_dayCount', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const Text('using the app', style: TextStyle(fontSize: 11)),
              ]),
              Column(children: [
                Text('🔥 $_streak', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const Text('day streak', style: TextStyle(fontSize: 11)),
              ]),
            ]),
          ),
        ),
        const Divider(),
        
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text('SECURITY', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
        ),
        SwitchListTile(
          secondary: Icon(_pinEnabled ? Icons.lock : Icons.lock_open),
          title: const Text('PIN Lock'),
          subtitle: const Text('Protect Diary & Credentials with a 4-digit PIN'),
          value: _pinEnabled,
          onChanged: _togglePin,
        ),
        const Divider(),
        
        ListTile(
          leading: const Icon(Icons.upload_file),
          title: const Text('Export All Data'),
          subtitle: const Text('Share JSON backup via WhatsApp/Drive'),
          onTap: _export,
        ),
        ListTile(
          leading: const Icon(Icons.download),
          title: const Text('Import from Backup'),
          subtitle: const Text('Restore from a JSON backup file'),
          onTap: _import,
        ),
        
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Backup includes: every table in the app — tasks, quotes, notes, mocks, math, exams, watchlist, credentials, expenses, budgets, habits, diary, skills, courses, workouts, and settings.', style: TextStyle(fontSize: 12, color: Colors.grey)),
        ),
        if (_lastBackupText.isNotEmpty)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            color: _backupDue ? Colors.red.withOpacity(0.1) : Colors.green.withOpacity(0.1),
            child: ListTile(
              leading: Icon(_backupDue ? Icons.warning_amber : Icons.check_circle,
                  color: _backupDue ? Colors.red : Colors.green),
              title: Text(_backupDue ? 'Backup Overdue' : 'Backup Healthy',
                  style: TextStyle(fontWeight: FontWeight.bold,
                      color: _backupDue ? Colors.red : Colors.green)),
              subtitle: Text(_lastBackupText),
            ),
          ),
        
        const Divider(),
        
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text('APP INFO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
        ),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('Study Buddy'),
          subtitle: const Text('Version 3.0.0'),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Colors.blue.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
            child: const Text('Latest', style: TextStyle(color: Colors.blue, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ),
        const ListTile(
          leading: Icon(Icons.code),
          title: Text('Made for Hunters'),
          subtitle: Text('Level up your life, one day at a time.'),
        ),
        const SizedBox(height: 32),
      ]),
    );
  }
}
