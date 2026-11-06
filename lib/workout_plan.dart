class WorkoutPlan {
  final String title;
  final String focus;
  final List<String> exercises;
  final bool isRestDay;
  WorkoutPlan({required this.title, required this.focus, required this.exercises, this.isRestDay = false});
}

class WorkoutGenerator {
  static WorkoutPlan getNextWorkout(String goal, String lastWorkoutFocus) {
    return WorkoutPlan(title: 'Coming Soon', focus: 'Workout disabled', exercises: [], isRestDay: true);
  }
}
