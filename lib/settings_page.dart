import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pin_helper.dart';
import 'backup_helper.dart';
import 'usage_helper.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback? onRefreshAll;
  const SettingsPage({super.key, this.onRefreshAll});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _pinEnabled = false;
  bool _busy = false;
  int _dayCount = 1;
  int _streak = 1;
  int _mathGoal = 15;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final enabled = await PinHelper.isEnabled();
    final day = await UsageHelper.dayCount();
    final streak = await UsageHelper.streak();
    final sp = await SharedPreferences.getInstance();
    final goal = sp.getInt('math_goal') ?? 15;
    if (!mounted) return;
    setState(() {
      _pinEnabled = enabled;
      _dayCount = day;
      _streak = streak;
      _mathGoal = goal;
    });
  }

  Future<String?> _askPin(String title) async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          autofocus: true,
          decoration: const InputDecoration(
              hintText: '••••', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, ctrl.text),
              child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _togglePin() async {
    if (_pinEnabled) {
      final pin = await _askPin('Enter current PIN to disable');
      if (pin == null) return;
      final ok = await PinHelper.verify(pin);
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Wrong PIN')));
        }
        return;
      }
      await PinHelper.disable();
      await _load();
    } else {
      final pin = await _askPin('Set a new PIN (4–6 digits)');
      if (pin == null || pin.length < 4) return;
      await PinHelper.setPin(pin);
      await _load();
    }
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      await BackupHelper.shareBackup();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backup ready — pick a destination')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Import backup?'),
        content: const Text(
            'This REPLACES all current data with the backup contents. '
            'Export first if you want to keep the current data.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Import')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final success = await BackupHelper.importFromFile();
      if (success) {
        widget.onRefreshAll?.call();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Imported successfully')));
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Import failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : ListView(children: [
              Card(
                margin: const EdgeInsets.all(12),
                color: Theme.of(c).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Column(children: [
                        Text('Day $_dayCount',
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold)),
                        const Text('using the app',
                            style: TextStyle(fontSize: 11)),
                      ]),
                      Column(children: [
                        Text('🔥 $_streak',
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold)),
                        const Text('day streak',
                            style: TextStyle(fontSize: 11)),
                      ]),
                    ],
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: Icon(_pinEnabled ? Icons.lock : Icons.lock_open),
                title: const Text('PIN lock for Credentials'),
                subtitle:
                    Text(_pinEnabled ? 'Enabled — 4–6 digit PIN' : 'Disabled'),
                trailing: Switch(
                    value: _pinEnabled, onChanged: (_) => _togglePin()),
                onTap: _togglePin,
              ),
              const Divider(),
              
                            ListTile(
                leading: const Icon(Icons.upload_file),
                title: const Text('Export all data'),
                subtitle: const Text(
                    'Share JSON via WhatsApp, Drive, email — includes everything'),
                onTap: _export,
              ),
              ListTile(
                leading: const Icon(Icons.download),
                title: const Text('Import from backup'),
                subtitle: const Text('Replace all data from a JSON backup'),
                onTap: _import,
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Backup includes: tasks, quotes, notes (metadata), mocks, exams, watchlist, credentials, and daily log.\n\n'
                  'Uploaded note files (PDFs, images) are NOT included — back them up separately if needed.',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ),
            ]),
    );
  }
}
