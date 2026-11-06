import 'dart:async';
import 'package:flutter/material.dart';
import '../db.dart';

class PomodoroPage extends StatefulWidget {
  const PomodoroPage({super.key});
  @override State<PomodoroPage> createState() => _PomodoroPageState();
}

class _PomodoroPageState extends State<PomodoroPage> {
  static const _focusTime = 25 * 60;
  static const _breakTime = 5 * 60;
  
  int _secondsLeft = _focusTime;
  bool _isRunning = false;
  bool _isFocus = true;
  Timer? _timer;
  String _currentTask = 'Deep Work';
  
  List<Map<String, dynamic>> _todaySessions = [];

  @override void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    try {
      final s = await DB.getTodayFocusSessions();
      if (mounted) setState(() => _todaySessions = s);
    } catch (e) {}
  }

  void _start() {
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft--);
      } else {
        _completeSession();
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _isRunning = false);
  }

  Future<void> _completeSession() async {
    _timer?.cancel();
    
    if (_isFocus) {
      await DB.addFocusSession(25, _currentTask);
      _loadSessions();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🎉 Focus session complete! Time for a break.'), backgroundColor: Colors.green)
        );
      }
      setState(() {
        _isFocus = false;
        _isRunning = false;
        _secondsLeft = _breakTime;
      });
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('☕ Break over! Ready for next focus?'), backgroundColor: Colors.blue)
        );
      }
      setState(() {
        _isFocus = true;
        _isRunning = false;
        _secondsLeft = _focusTime;
      });
    }
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _isFocus = true;
      _secondsLeft = _focusTime;
    });
  }

  Future<void> _pickTask() async {
    final ctrl = TextEditingController(text: _currentTask);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('What are you focusing on?'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'e.g. Math Revision', border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Set')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      setState(() => _currentTask = ctrl.text.trim());
    }
  }

  @override void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _formattedTime {
    final m = _secondsLeft ~/ 60;
    final s = _secondsLeft % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override Widget build(BuildContext context) {
    final totalSeconds = _isFocus ? _focusTime : _breakTime;
    final progress = 1.0 - (_secondsLeft / totalSeconds);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: _isFocus 
              ? [const Color(0xFF0F172A), const Color(0xFF1E3A8A)]
              : [const Color(0xFF0F172A), const Color(0xFF14532D)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              AppBar(
                backgroundColor: Colors.transparent, elevation: 0,
                title: Text(_isFocus ? 'Focus Mode' : 'Break Time', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                actions: [
                  IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: _reset),
                ],
              ),
              
              const Spacer(),
              
              // Task Chip
              InkWell(
                onTap: _pickTask,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.task_alt, color: Colors.white70, size: 18),
                    const SizedBox(width: 8),
                    Text(_currentTask, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 6),
                    const Icon(Icons.edit, color: Colors.white54, size: 14),
                  ]),
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Timer Ring
              SizedBox(
                width: 280, height: 280,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 280, height: 280,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 12,
                        backgroundColor: Colors.white.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation(_isFocus ? const Color(0xFF00E5FF) : Colors.greenAccent),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_formattedTime, style: const TextStyle(color: Colors.white, fontSize: 72, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()])),
                        Text(_isFocus ? 'STAY FOCUSED' : 'TAKE A BREAK', style: const TextStyle(color: Colors.white54, fontSize: 12, letterSpacing: 2)),
                      ],
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 60),
              
              // Controls
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isRunning)
                    _circleButton(Icons.pause, Colors.red, _pause)
                  else
                    _circleButton(Icons.play_arrow, _isFocus ? const Color(0xFF00E5FF) : Colors.greenAccent, _start),
                  const SizedBox(width: 24),
                  _circleButton(Icons.skip_next, Colors.white54, _completeSession),
                ],
              ),
              
              const Spacer(),
              
              // Today's Sessions
              if (_todaySessions.isNotEmpty)
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TODAY · ${_todaySessions.length} sessions', style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ..._todaySessions.take(3).map((s) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(children: [
                          const Icon(Icons.check_circle, color: Colors.greenAccent, size: 14),
                          const SizedBox(width: 8),
                          Expanded(child: Text(s['task_name'], style: const TextStyle(color: Colors.white, fontSize: 13))),
                          Text('${s['minutes']}m', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                        ]),
                      )),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: Container(
        width: 80, height: 80,
        decoration: BoxDecoration(
          color: color.withOpacity(0.2),
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2),
        ),
        child: Icon(icon, color: color, size: 40),
      ),
    );
  }
}
