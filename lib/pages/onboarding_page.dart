import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingPage extends StatefulWidget {
  final VoidCallback onComplete;
  const OnboardingPage({super.key, required this.onComplete});
  @override State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _ctrl = PageController();
  int _page = 0;

  final _slides = const [
    {'icon': Icons.checklist, 'title': 'Organize Your Life', 'desc': 'Manage tasks, routines, and reminders all in one place.'},
    {'icon': Icons.fitness_center, 'title': 'Track Your Progress', 'desc': 'Log workouts, habits, and study sessions to see your growth.'},
    {'icon': Icons.auto_awesome, 'title': 'Level Up Daily', 'desc': 'Earn XP, unlock skills, and become the best version of yourself.'},
  ];

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarded', true);
    widget.onComplete();
  }

  @override Widget build(BuildContext context) {
    final c = Theme.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _ctrl,
                onPageChanged: (i) => setState(() => _page = i),
                itemCount: _slides.length,
                itemBuilder: (_, i) {
                  final s = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.all(40),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(s['icon'] as IconData, size: 120, color: const Color(0xFF00E5FF)),
                        const SizedBox(height: 40),
                        Text(s['title'] as String, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        Text(s['desc'] as String, style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.5), textAlign: TextAlign.center),
                      ],
                    ),
                  );
                },
              ),
            ),
            // Dots indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: _page == i ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _page == i ? const Color(0xFF00E5FF) : Colors.white30,
                  borderRadius: BorderRadius.circular(4),
                ),
              )),
            ),
            const SizedBox(height: 40),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00E5FF), foregroundColor: const Color(0xFF0F172A), minimumSize: const Size.fromHeight(55)),
                  onPressed: () {
                    if (_page == _slides.length - 1) { _finish(); }
                    else { _ctrl.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut); }
                  },
                  child: Text(_page == _slides.length - 1 ? "LET'S GO" : 'NEXT', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                ),
              ),
            ),
            TextButton(onPressed: _finish, child: const Text('Skip', style: TextStyle(color: Colors.white54))),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
