import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../db.dart';

const Color sysBlue = Color(0xFF0F172A);
const Color sysCyan = Color(0xFF00E5FF);
const Color sysText = Color(0xFFE2E8F0);

class HunterProfilePage extends StatefulWidget {
  const HunterProfilePage({super.key});
  @override State<HunterProfilePage> createState() => _HunterProfilePageState();
}

class _HunterProfilePageState extends State<HunterProfilePage> {
  Map<String, dynamic>? _profile;
  bool _loading = true;

  @override void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      _profile = await DB.getProfile();
    } catch (e) {}
    if (mounted) setState(() => _loading = false);
  }

  int _calculateAge(String? dobString) {
    if (dobString == null || dobString.isEmpty) return _profile?['age'] ?? 26;
    try {
      final dob = DateTime.parse(dobString);
      final now = DateTime.now();
      int age = now.year - dob.year;
      if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) age--;
      return age;
    } catch (e) { return 26; }
  }

  @override Widget build(BuildContext context) {
    if (_loading) return const Scaffold(backgroundColor: sysBlue, body: Center(child: CircularProgressIndicator(color: sysCyan)));
    if (_profile == null) return const Scaffold(backgroundColor: sysBlue, body: Center(child: Text('Profile not set up', style: TextStyle(color: sysText))));

    final rank = _profile!['rank'] ?? 'E';
    final xp = _profile!['xp'] ?? 0;
    final points = _profile!['points'] ?? 0;
    final age = _calculateAge(_profile!['dob']);
    
    final weight = _profile!['weight'] ?? 68;
    final bodyFat = _profile!['body_fat'] ?? 25;
    final targetBf = _profile!['target_body_fat'] ?? 15;
    final height = _profile!['height'] ?? 165;
    final goal = _profile!['goal'] ?? 'Fat Loss';
    final diet = _profile!['diet_type'] ?? 'Natural';
    final days = _profile!['days_per_week'] ?? 3;
    final bodyType = _profile!['body_type'] ?? 'Skinny';

    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0,
        title: const Text('HUNTER PROFILE', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, letterSpacing: 2)),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, color: sysCyan),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditHunterProfilePage(profile: _profile!))).then((_) => _load()),
          )
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Rank Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              border: Border.all(color: sysCyan, width: 2),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: sysCyan.withOpacity(0.2), blurRadius: 10)],
            ),
            child: Column(
              children: [
                Text('$rank-RANK', style: const TextStyle(color: sysCyan, fontSize: 40, fontWeight: FontWeight.bold, letterSpacing: 4)),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  Column(children: [
                    Text('$xp', style: const TextStyle(color: sysText, fontSize: 20, fontWeight: FontWeight.bold)),
                    const Text('TOTAL XP', style: TextStyle(color: Colors.grey, fontSize: 10)),
                  ]),
                  Column(children: [
                    Text('$points', style: const TextStyle(color: Colors.yellowAccent, fontSize: 20, fontWeight: FontWeight.bold)),
                    const Text('POINTS', style: TextStyle(color: Colors.grey, fontSize: 10)),
                  ]),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Stats Grid
          const Text('STATUS WINDOW', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10, crossAxisSpacing: 10,
            childAspectRatio: 2.5,
            children: [
              _statBox('AGE', '$age Years'),
              _statBox('HEIGHT', '${height} cm'),
              _statBox('WEIGHT', '${weight} kg'),
              _statBox('BODY FAT', '$bodyFat%'),
              _statBox('TARGET BF', '$targetBf%'),
              _statBox('WORKOUTS', '$days / week'),
            ],
          ),
          const SizedBox(height: 24),

          // Attributes
          const Text('ATTRIBUTES', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.5)),
          const SizedBox(height: 12),
          _attributeRow(Icons.flag, 'Main Goal', goal),
          _attributeRow(Icons.restaurant, 'Diet Type', diet),
          _attributeRow(Icons.accessibility_new, 'Body Type', bodyType),
        ],
      ),
    );
  }

  Widget _statBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: sysCyan.withOpacity(0.05), border: Border.all(color: sysCyan.withOpacity(0.2)), borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: sysText, fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _attributeRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: sysCyan, size: 20),
          const SizedBox(width: 16),
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
          const Spacer(),
          Text(value, style: const TextStyle(color: sysText, fontSize: 14, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

// ==========================================
// EDIT PROFILE PAGE
// ==========================================
class EditHunterProfilePage extends StatefulWidget {
  final Map<String, dynamic> profile;
  const EditHunterProfilePage({super.key, required this.profile});
  @override State<EditHunterProfilePage> createState() => _EditHunterProfilePageState();
}

class _EditHunterProfilePageState extends State<EditHunterProfilePage> {
  late TextEditingController _height, _weight, _bf, _targetBf;
  DateTime _dob = DateTime(1998, 1, 1);
  String _goal = 'Fat Loss';
  String _diet = 'Natural';
  String _bodyType = 'Skinny';
  int _days = 3;

  @override void initState() {
    super.initState();
    final p = widget.profile;
    _height = TextEditingController(text: '${p['height'] ?? 165}');
    _weight = TextEditingController(text: '${p['weight'] ?? 68}');
    _bf = TextEditingController(text: '${p['body_fat'] ?? 25}');
    _targetBf = TextEditingController(text: '${p['target_body_fat'] ?? 15}');
    _goal = p['goal'] ?? 'Fat Loss';
    _diet = p['diet_type'] ?? 'Natural';
    _bodyType = p['body_type'] ?? 'Skinny';
    _days = p['days_per_week'] ?? 3;
    
    if (p['dob'] != null && p['dob'].toString().isNotEmpty) {
      _dob = DateTime.parse(p['dob']);
    } else if (p['age'] != null) {
      _dob = DateTime(DateTime.now().year - (p['age'] as int), 1, 1);
    }
  }

  int _getAge() {
    final now = DateTime.now();
    int age = now.year - _dob.year;
    if (now.month < _dob.month || (now.month == _dob.month && now.day < _dob.day)) age--;
    return age;
  }

  Future<void> _pickDob() async {
    final p = await showDatePicker(
      context: context, initialDate: _dob, firstDate: DateTime(1940), lastDate: DateTime.now(),
      helpText: 'Select Date of Birth (Age will be calculated)',
    );
    if (p != null) setState(() => _dob = p);
  }

  Future<void> _save() async {
    await DB.updateUserProfile({
      'dob': _dob.toIso8601String(),
      'age': _getAge(),
      'height': double.tryParse(_height.text) ?? 165,
      'weight': double.tryParse(_weight.text) ?? 68,
      'body_fat': double.tryParse(_bf.text) ?? 25,
      'target_body_fat': double.tryParse(_targetBf.text) ?? 15,
      'goal': _goal,
      'diet_type': _diet,
      'body_type': _bodyType,
      'days_per_week': _days,
    });
    if (mounted) Navigator.pop(context);
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sysBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0,
        title: const Text('EDIT STATUS', style: TextStyle(color: sysCyan, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // DOB Picker (Hides the date, shows the Age)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cake, color: sysCyan),
            title: Text('Age: ${_getAge()} years', style: const TextStyle(color: sysText, fontWeight: FontWeight.bold, fontSize: 16)),
            subtitle: const Text('Tap to change Date of Birth', style: TextStyle(color: Colors.grey, fontSize: 12)),
            trailing: const Icon(Icons.edit, color: sysCyan, size: 18),
            onTap: _pickDob,
          ),
          const Divider(color: Colors.grey),
          const SizedBox(height: 16),

          _input(_height, 'Height (cm)'),
          const SizedBox(height: 16),
          _input(_weight, 'Weight (kg)'),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _input(_bf, 'Current BF %')),
            const SizedBox(width: 16),
            Expanded(child: _input(_targetBf, 'Target BF %')),
          ]),
          const SizedBox(height: 16),
          
          // Dropdowns
          _dropdown('Main Goal', ['Fat Loss', 'Muscle Gain', 'Recomp', 'Maintain'], _goal, (v) => setState(() => _goal = v!)),
          const SizedBox(height: 16),
          _dropdown('Diet Type', ['Natural', 'Vegetarian', 'Vegan', 'Keto'], _diet, (v) => setState(() => _diet = v!)),
          const SizedBox(height: 16),
          _dropdown('Body Type', ['Skinny', 'Athletic', 'Muscular', 'Overweight'], _bodyType, (v) => setState(() => _bodyType = v!)),
          const SizedBox(height: 16),
          _dropdown('Workout Days/Week', ['3', '4', '5', '6'], '$_days', (v) => setState(() => _days = int.parse(v!))),

          const SizedBox(height: 32),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: sysCyan, foregroundColor: sysBlue, minimumSize: const Size.fromHeight(50)),
            onPressed: _save,
            child: const Text('SAVE STATUS', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          ),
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

  Widget _dropdown(String label, List<String> items, String value, Function(String?) onChanged) {
    return DropdownButtonFormField<String>(
      value: items.contains(value) ? value : items.first,
      dropdownColor: sysBlue,
      style: const TextStyle(color: sysText),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: sysCyan),
        enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: sysCyan)),
      ),
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: onChanged,
    );
  }
}
