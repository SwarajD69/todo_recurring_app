import 'package:flutter/material.dart';
import '../db.dart';
import '../workout_plan.dart';

// ==========================================
// SYSTEM COLORS
// ==========================================
const Color sysBlue = Color(0xFF0F172A);
const Color sysCyan = Color(0xFF00E5FF);
const Color sysText = Color(0xFFE2E8F0);

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});
  @override State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  Map<String, dynamic>? _profile;
  int _water = 0;
  bool _loading = true;

  @override void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _profile = await DB.getProfile();
      if (_profile != null) {
        _water = await DB.getTodayWater();
      }
    } catch (e) {
      print('Database error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Database error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: sysBlue, body: Center(child: CircularProgressIndicator(color: sysCyan)));
    if (_profile == null) return SetupProfileScreen(onSaved: _load);

    final weight = _profile!['weight'] as num;
    final targetBf = _profile!['target_body_fat'] as num;
    final currentBf = _profile!['body_fat'] as num;
    final rank = _profile!['rank'] as String? ?? 'E';
    final xp = _profile!['xp'] as int? ?? 0;
    final points = _profile!['points'] as int? ?? 0;

    final totalNeeded = currentBf - targetBf;
    final progress = totalNeeded <= 0 ? 1.0 : (1.0 - (currentBf - targetBf) / totalNeeded).clamp(0.0, 1.0);
    
    // Next rank XP
    int nextRankXp = 500;
    if (xp >= 10000) nextRankXp = 10000;
    else if (xp >= 5000) nextRankXp = 10000;
    else if (xp >= 3000) nextRankXp = 5000;
    else if (xp >= 1500) nextRankXp = 3000;
    else if (xp >= 500) nextRankXp = 1500;

    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent, 
        elevation: 0,
        title: const Text('[ SYSTEM : FITNESS ]', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, letterSpacing: 2)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Rank Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: sysCyan, width: 2),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [BoxShadow(color: sysCyan.withOpacity(0.2), blurRadius: 10)],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('HUNTER STATUS', style: TextStyle(color: sysText, fontSize: 12)),
                          Text('$rank-RANK', style: const TextStyle(color: sysCyan, fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 2)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('POINTS', style: TextStyle(color: sysText, fontSize: 12)),
                          Text('$points', style: const TextStyle(color: Colors.yellowAccent, fontSize: 24, fontWeight: FontWeight.bold)),
                        ],
                      )
                    ],
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(
                    value: (xp / nextRankXp).clamp(0.0, 1.0),
                    backgroundColor: sysCyan.withOpacity(0.2),
                    valueColor: const AlwaysStoppedAnimation(sysCyan),
                    minHeight: 8,
                  ),
                  const SizedBox(height: 4),
                  Align(alignment: Alignment.centerRight, child: Text('$xp / $nextRankXp XP', style: const TextStyle(color: sysText, fontSize: 10))),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Stats Card (RPG Style)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: sysCyan.withOpacity(0.05), 
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: sysCyan.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('[ STATUS WINDOW ]', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, letterSpacing: 2)),
                  const SizedBox(height: 16),
                  _statRow('STR (Weight)', '${weight}kg'),
                  const SizedBox(height: 8),
                  _statRow('VIT (Body Fat)', '$currentBf%'),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('PROGRESS TO TARGET', style: TextStyle(color: sysText, fontSize: 10)),
                      Text('$targetBf%', style: const TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: progress, 
                    minHeight: 8, 
                    borderRadius: BorderRadius.circular(4),
                    backgroundColor: Colors.black, 
                    valueColor: const AlwaysStoppedAnimation(Colors.greenAccent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Water Quest
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blueAccent),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('[ DAILY QUEST : HYDRATION ]', style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                      Text('$_water / 3000 ml', style: const TextStyle(color: sysText, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _waterBtn(250, '+250ml'),
                      _waterBtn(500, '+500ml'),
                      _waterBtn(1000, '+1L'),
                    ],
                  )
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Start Workout
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WorkoutLoggerScreen())).then((_) => _load()),
              child: Container(
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [sysCyan, Colors.blueAccent]),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [BoxShadow(color: sysCyan.withOpacity(0.5), blurRadius: 15)],
                ),
                alignment: Alignment.center,
                child: const Text('ENTER DUNGEON (START WORKOUT)', style: TextStyle(color: sysBlue, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  
  Widget _statRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14, fontWeight: FontWeight.bold)),
        Text(value, style: const TextStyle(color: sysText, fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }
Widget _waterBtn(int amount, String label) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.blueAccent), foregroundColor: Colors.blueAccent),
      onPressed: () async {
        await DB.addWater(amount);
        _load();
      },
      child: Text(label),
    );
  }
}

// ==========================================
// SETUP PROFILE (HUNTER AWAKENING)
// ==========================================
class SetupProfileScreen extends StatefulWidget {
  final VoidCallback onSaved;
  const SetupProfileScreen({super.key, required this.onSaved});
  @override State<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends State<SetupProfileScreen> {
  final _age = TextEditingController(text: '26');
  final _height = TextEditingController(text: '165');
  final _weight = TextEditingController(text: '68');
  final _bodyFat = TextEditingController(text: '25');
  final _targetBf = TextEditingController(text: '15');
  
  String _goal = 'Fat Loss (Cut)';
  String _bodyType = 'Skinny (Hard to gain)';
  int _days = 3;

  Future<void> _save() async {
    await DB.saveProfile({
      'age': int.tryParse(_age.text) ?? 26,
      'gender': 'Male',
      'height': double.tryParse(_height.text) ?? 165,
      'weight': double.tryParse(_weight.text) ?? 68,
      'body_fat': double.tryParse(_bodyFat.text) ?? 25,
      'target_body_fat': double.tryParse(_targetBf.text) ?? 15,
      'goal': _goal,
      'body_type': _bodyType,
      'diet_type': 'Natural',
      'days_per_week': _days,
      'rank': 'E',
      'xp': 0,
      'points': 0,
    });
    widget.onSaved();
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: const Text('SYSTEM AWAKENING', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text("You have acquired the qualifications to be a Player. Will you accept?", style: TextStyle(color: sysText, fontSize: 16, fontStyle: FontStyle.italic)),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: _input(_age, 'Age')),
              const SizedBox(width: 16),
              Expanded(child: _input(_height, 'Height (cm)')),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _input(_weight, 'Weight (kg)')),
              const SizedBox(width: 16),
              Expanded(child: _input(_bodyFat, 'Body Fat %')),
            ],
          ),
          const SizedBox(height: 16),
          _input(_targetBf, 'Target Body Fat %'),
          const SizedBox(height: 24),
          
          const Text('SELECT MAIN QUEST (GOAL)', style: TextStyle(color: sysCyan, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _goal,
            dropdownColor: sysBlue,
            style: const TextStyle(color: sysText),
            decoration: const InputDecoration(
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
            ),
            items: const [
              DropdownMenuItem(value: 'Fat Loss (Cut)', child: Text('Fat Loss (Cut)', style: TextStyle(color: sysText))),
              DropdownMenuItem(value: 'Muscle Gain (Bulk)', child: Text('Muscle Gain (Bulk)', style: TextStyle(color: sysText))),
              DropdownMenuItem(value: 'Weight Gain', child: Text('Weight Gain', style: TextStyle(color: sysText))),
              DropdownMenuItem(value: 'Weight Loss', child: Text('Weight Loss', style: TextStyle(color: sysText))),
              DropdownMenuItem(value: 'Recomp (Lose Fat + Gain Muscle)', child: Text('Recomp (Lose Fat + Gain Muscle)', style: TextStyle(color: sysText))),
            ],
            onChanged: (v) => setState(() => _goal = v!),
          ),
          
          const SizedBox(height: 24),
          const Text('CURRENT BODY TYPE', style: TextStyle(color: sysCyan, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _bodyType,
            dropdownColor: sysBlue,
            style: const TextStyle(color: sysText),
            decoration: const InputDecoration(
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
            ),
            items: const [
              DropdownMenuItem(value: 'Skinny (Hard to gain)', child: Text('Skinny (Hard to gain)', style: TextStyle(color: sysText))),
              DropdownMenuItem(value: 'Lean (Athletic)', child: Text('Lean (Athletic)', style: TextStyle(color: sysText))),
              DropdownMenuItem(value: 'Muscular (Bulky)', child: Text('Muscular (Bulky)', style: TextStyle(color: sysText))),
              DropdownMenuItem(value: 'Overweight', child: Text('Overweight', style: TextStyle(color: sysText))),
            ],
            onChanged: (v) => setState(() => _bodyType = v!),
          ),
          
          const SizedBox(height: 24),
          const Text('WEEKLY DUNGEON CLEARANCE (DAYS)', style: TextStyle(color: sysCyan, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            value: _days,
            dropdownColor: sysBlue,
            style: const TextStyle(color: sysText),
            decoration: const InputDecoration(
              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
            ),
            items: [3, 4, 5, 6]
                .map((v) => DropdownMenuItem(value: v, child: Text('$v Days per week', style: const TextStyle(color: sysText))))
                .toList(),
            onChanged: (v) => setState(() => _days = v!),
          ),

          const SizedBox(height: 40),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: sysCyan, foregroundColor: sysBlue, minimumSize: const Size.fromHeight(50)),
            onPressed: _save,
            child: const Text('ACCEPT SYSTEM', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          )
        ],
      ),
    );
  }

  Widget _input(TextEditingController c, String label) {
    return TextField(
      controller: c,
      style: const TextStyle(color: sysText),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label, 
        labelStyle: const TextStyle(color: sysCyan),
        enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
        focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white)),
      ),
    );
  }
}

// ==========================================
// WORKOUT LOGGER (THE DUNGEON)
// ==========================================
class WorkoutLoggerScreen extends StatefulWidget {
  const WorkoutLoggerScreen({super.key});
  @override State<WorkoutLoggerScreen> createState() => _WorkoutLoggerScreenState();
}

class _WorkoutLoggerScreenState extends State<WorkoutLoggerScreen> {
  WorkoutPlan? _plan;
  List<Map<String, dynamic>> _todayLogs = [];
  Map<String, Map<String, dynamic>?> _lastLogs = {};
  bool _loading = true;
  bool _saving = false;

  @override void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await DB.getProfile();
    final goal = profile?['goal'] as String? ?? 'Maintain';
    final daysPerWeek = profile?['days_per_week'] as int? ?? 3;
    
    // Generate today's plan based on profile
    _plan = WorkoutGenerator.getPlanForToday(daysPerWeek, goal);
    
    // Load previous logs for progressive overload
    for (var ex in _plan!.exercises) {
      _lastLogs[ex] = await DB.getLastLogForExercise(ex);
    }
    
    setState(() => _loading = false);
  }

  Future<void> _addLog(String exercise) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, 
      isScrollControlled: true,
      backgroundColor: sysBlue,
      builder: (_) => AddLiftSheet(exercise: exercise, lastLog: _lastLogs[exercise]),
    );

    if (result != null) {
      setState(() {
        _todayLogs.add({
          'exercise': exercise,
          'weight': result['weight'],
          'reps': result['reps'],
          'sets': result['sets'],
        });
      });
    }
  }

  Future<void> _finish() async {
    if (_todayLogs.isEmpty) return;
    setState(() => _saving = true);
    
    // Calculate total sets for the popup
    int totalSets = _todayLogs.fold(0, (sum, item) => sum + (item['sets'] as int));
    int xpEarned = totalSets * 5;
    
    await DB.finishWorkout(_todayLogs);
    
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          backgroundColor: sysBlue,
          title: const Text('DUNGEON CLEARED', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.military_tech, color: Colors.yellowAccent, size: 60),
              const SizedBox(height: 16),
              Text('+$xpEarned XP', style: const TextStyle(color: Colors.yellowAccent, fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('+${totalSets * 2} Points', style: const TextStyle(color: Colors.yellowAccent, fontSize: 16)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to dashboard
              },
              child: const Text('RETURN TO HUB', style: TextStyle(color: sysCyan)),
            )
          ],
        ),
      );
    }
  }

  @override Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: sysBlue, body: Center(child: CircularProgressIndicator(color: sysCyan)));

    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent, 
        elevation: 0, 
        title: const Text('INSTANT DUNGEON', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, letterSpacing: 2)),
      ),
      body: Column(
        children: [
          Expanded(
            child: _plan!.isRestDay
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bedtime, size: 80, color: sysCyan),
                      SizedBox(height: 16),
                      Text('RECOVERY DAY', style: TextStyle(color: sysCyan, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 2)),
                      SizedBox(height: 8),
                      Text('Muscles grow while you rest.', style: TextStyle(color: sysText, fontSize: 14)),
                      Text('No workout scheduled for today.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Plan Header
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(color: sysCyan.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: sysCyan.withOpacity(0.5))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_plan!.title, style: const TextStyle(color: sysCyan, fontSize: 20, fontWeight: FontWeight.bold)),
                          Text(_plan!.focus, style: const TextStyle(color: sysText, fontSize: 12)),
                        ],
                      ),
                    ),
                    const Text('TODAY\'S EXERCISES', style: TextStyle(color: sysText, fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ..._plan!.exercises.map((ex) {
                      final last = _lastLogs[ex];
                      final lastStr = last != null ? 'Last: ${last['weight']}kg x ${last['reps']} reps' : 'First time! Set a baseline.';
                      return Card(
                        color: Colors.transparent,
                        shape: RoundedRectangleBorder(side: BorderSide(color: sysCyan.withOpacity(0.3)), borderRadius: BorderRadius.circular(8)),
                        child: ListTile(
                          title: Text(ex, style: const TextStyle(color: sysText, fontWeight: FontWeight.bold)),
                          subtitle: Text(lastStr, style: TextStyle(color: sysCyan.withOpacity(0.7), fontSize: 12)),
                          trailing: const Icon(Icons.add_circle, color: sysCyan),
                          onTap: () => _addLog(ex),
                        ),
                      );
                    }),
                  ],
                ),
          ),
          
          // Today's Logs Area
          if (_todayLogs.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: sysBlue,
                border: Border(top: BorderSide(color: sysCyan.withOpacity(0.5))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("TODAY'S LOOT", style: TextStyle(color: Colors.yellowAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ..._todayLogs.map((log) => Text('• ${log['exercise']}: ${log['sets']} sets x ${log['reps']} reps @ ${log['weight']}kg', style: const TextStyle(color: sysText))),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent, foregroundColor: sysBlue),
                      onPressed: _saving ? null : _finish,
                      child: _saving ? const CircularProgressIndicator() : const Text('CLEAR DUNGEON (FINISH)', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  )
                ],
              ),
            )
        ],
      ),
    );
  }
}

// ==========================================
// ADD LIFT BOTTOM SHEET
// ==========================================
class AddLiftSheet extends StatefulWidget {
  final String exercise;
  final Map<String, dynamic>? lastLog;
  const AddLiftSheet({super.key, required this.exercise, this.lastLog});
  @override State<AddLiftSheet> createState() => _AddLiftSheetState();
}

class _AddLiftSheetState extends State<AddLiftSheet> {
  late TextEditingController _weight;
  final _reps = TextEditingController(text: '10');
  final _sets = TextEditingController(text: '3');

  @override void initState() {
    super.initState();
    // Progressive Overload: Suggest +2.5kg if last weight exists
    double suggested = 0.0;
    if (widget.lastLog != null) {
      suggested = (widget.lastLog!['weight'] as num).toDouble() + 2.5;
    }
    _weight = TextEditingController(text: suggested > 0 ? '$suggested' : '0');
  }

  @override Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 24, 16, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('LOG ${widget.exercise.toUpperCase()}', style: const TextStyle(color: sysCyan, fontSize: 18, fontWeight: FontWeight.bold)),
          if (widget.lastLog != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('⚠️ Previous: ${widget.lastLog!['weight']}kg. Try to beat it!', style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
            ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: _input(_weight, 'Weight (kg)')),
              const SizedBox(width: 12),
              Expanded(child: _input(_reps, 'Reps')),
              const SizedBox(width: 12),
              Expanded(child: _input(_sets, 'Sets')),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: sysCyan, foregroundColor: sysBlue),
              onPressed: () {
                Navigator.pop(context, {
                  'weight': double.tryParse(_weight.text) ?? 0.0,
                  'reps': int.tryParse(_reps.text) ?? 10,
                  'sets': int.tryParse(_sets.text) ?? 3,
                });
              },
              child: const Text('ADD TO DUNGEON', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }

  Widget _input(TextEditingController c, String label) {
    return TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(color: sysText),
      decoration: InputDecoration(
        labelText: label, 
        labelStyle: const TextStyle(color: sysCyan),
        enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
        focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white)),
      ),
    );
  }
}
