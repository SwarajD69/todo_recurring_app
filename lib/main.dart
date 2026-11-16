import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'db.dart';
import 'pin_helper.dart';
import 'usage_helper.dart';
import 'notification_helper.dart';
import 'encryption_helper.dart';
import 'settings_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/lock_screen.dart';
import 'pin_helper.dart';
import 'pages/onboarding_page.dart';
import 'pages/tasks_page.dart';
import 'pages/notes_page.dart';
import 'pages/mocks_page.dart';
import 'pages/exams_page.dart';
import 'pages/watch_page.dart';
import 'pages/courses_page.dart';
import 'pages/creds_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/lock_screen.dart';
import 'pin_helper.dart';
import 'pages/onboarding_page.dart';
import 'pages/tasks_page.dart';
import 'pages/math_page.dart';
import 'pages/workout_page.dart';
import 'pages/expense_page.dart';
import 'pages/skill_page.dart';
import 'pages/pomodoro_page.dart';
import 'pages/habit_page.dart';
import 'pages/diary_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EncryptionHelper.init();
  await NotificationHelper.init();
  await NotificationHelper.requestPermissions();
  UsageHelper.recordOpen();

  runApp(const TodoApp());
}

final GlobalKey<TasksPageState> _globalTasksKey = GlobalKey<TasksPageState>();

class TodoApp extends StatefulWidget {
  const TodoApp({super.key});
  @override
  State<TodoApp> createState() => _TodoAppState();
}

class _TodoAppState extends State<TodoApp> {
  ThemeMode _mode = ThemeMode.system;
  bool _checkingOnboard = true;
  bool _onboarded = false;
  @override
  void initState() {
    super.initState();
    _load();
    _checkOnboard();
  }

  Future<void> _checkOnboard() async {
    final sp = await SharedPreferences.getInstance();
    setState(() {
      _onboarded = sp.getBool('onboarded') ?? false;
      _checkingOnboard = false;
    });
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final s = sp.getString('theme') ?? 'system';
    setState(
      () => _mode = s == 'dark'
          ? ThemeMode.dark
          : s == 'light'
          ? ThemeMode.light
          : ThemeMode.system,
    );
  }

  Future<void> _toggle() async {
    final next = _mode == ThemeMode.dark
        ? ThemeMode.light
        : _mode == ThemeMode.light
        ? ThemeMode.system
        : ThemeMode.dark;
    setState(() => _mode = next);
    final sp = await SharedPreferences.getInstance();
    await sp.setString(
      'theme',
      next == ThemeMode.dark
          ? 'dark'
          : next == ThemeMode.light
          ? 'light'
          : 'system',
    );
  }

  @override
  Widget build(BuildContext c) => MaterialApp(
    title: 'Study Buddy',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.indigo,
      useMaterial3: true,
      brightness: Brightness.dark,
    ),
    themeMode: _mode,
    home: _checkingOnboard
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : _onboarded
            ? MainShell(mode: _mode, onToggleMode: _toggle)
            : OnboardingPage(onComplete: () => setState(() => _onboarded = true)),
  );
}

class MainShell extends StatefulWidget {
  final ThemeMode mode;
  final VoidCallback onToggleMode;
  const MainShell({super.key, required this.mode, required this.onToggleMode});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  int _refreshKey = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationHelper.syncAll(force: true);
    });
  }

  void _refreshAll() => setState(() {
    _refreshKey++;
  });

  Future<void> _onTabSelected(int i) async {
    if (i == 1) _globalTasksKey.currentState?.refresh();
    if (i == 8 || i == 14) { // Diary (8) or Credentials (13)
      final enabled = await PinHelper.isEnabled();
      if (enabled) {
        final pin = await _askPin();
        if (pin == null) return;
        final ok = await PinHelper.verify(pin);
        if (!ok) {
          if (mounted)
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Wrong PIN')));
          return;
        }
      }
    }
    setState(() => _index = i);
  }

  Future<String?> _askPin() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Enter PIN'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          autofocus: true,
          maxLength: 6,
          decoration: const InputDecoration(
            hintText: '••••',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final pages = [
      DashboardPage(
        onNavigateTab: _onTabSelected,
        mode: widget.mode,
        onToggleMode: widget.onToggleMode,
      ),
      TasksPage(
        key: _globalTasksKey,
        onRefreshAll: _refreshAll,
        onNavigateToMath: () => _onTabSelected(4),
      ),
      const NotesPage(),
      const MocksPage(),
      const MathPage(),
      WorkoutPage(),
      const ExpensePage(),
      const HabitPage(),
      const DiaryPage(),
      const SkillPage(),
      const PomodoroPage(),
      const ExamsPage(),
      const WatchPage(),
      const CoursesPage(),
      const CredsPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Buddy'),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(c).colorScheme.primary),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.school, color: Colors.white, size: 40),
                  SizedBox(height: 8),
                  Text('Study Buddy', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            _drawerTile(c, Icons.dashboard, 'Dashboard', 0),
            _drawerTile(c, Icons.checklist, 'Tasks', 1),
            _drawerTile(c, Icons.folder_outlined, 'Notes', 2),
            _drawerTile(c, Icons.quiz_outlined, 'Mocks', 3),
            _drawerTile(c, Icons.calculate_outlined, 'Math', 4),
            _drawerTile(c, Icons.fitness_center, 'Workout', 5),
            _drawerTile(c, Icons.account_balance_wallet_outlined, 'Expenses', 6),
            _drawerTile(c, Icons.check_circle_outline, 'Habits', 7),
            _drawerTile(c, Icons.book_outlined, 'Diary', 8),
            _drawerTile(c, Icons.auto_stories, 'Skills', 9),
            _drawerTile(c, Icons.timer_outlined, 'Focus Timer', 10),
            _drawerTile(c, Icons.school_outlined, 'Exams', 11),
            _drawerTile(c, Icons.movie_outlined, 'Watch', 12),
            _drawerTile(c, Icons.school, 'Courses', 13),
            _drawerTile(c, Icons.key_outlined, 'Creds', 14),
            const Divider(),
            ListTile(
              leading: Icon(widget.mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode),
              title: Text(widget.mode == ThemeMode.dark ? 'Light Mode' : 'Dark Mode'),
              onTap: widget.onToggleMode,
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(c);
                Navigator.of(c).push(MaterialPageRoute(builder: (_) => SettingsPage(onRefreshAll: _refreshAll)));
              },
            ),
          ],
        ),
      ),
      body: IndexedStack(key: ValueKey(_refreshKey), index: _index, children: pages),
    );
  }

  Widget _drawerTile(BuildContext context, IconData icon, String label, int index) {
    final isSelected = _index == index;
    return ListTile(
      leading: Icon(icon, color: isSelected ? Theme.of(context).colorScheme.primary : null),
      title: Text(label, style: TextStyle(
        color: isSelected ? Theme.of(context).colorScheme.primary : null,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      )),
      selected: isSelected,
      selectedTileColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
      onTap: () {
        Navigator.pop(context);
        _onTabSelected(index);
      },
    );
  }
}
