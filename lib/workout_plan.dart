class WorkoutPlan {
  final String title;
  final String focus;
  final List<String> exercises;
  final bool isRestDay;

  WorkoutPlan({required this.title, required this.focus, required this.exercises, this.isRestDay = false});
}

class WorkoutGenerator {
  static final Map<String, List<String>> _exerciseDb = {
    'Push': ['Bench Press', 'Incline Dumbbell Press', 'Shoulder Press', 'Tricep Pushdowns', 'Lateral Raises', 'Push Ups'],
    'Pull': ['Deadlift', 'Pull Ups', 'Barbell Rows', 'Lat Pulldowns', 'Bicep Curls', 'Face Pulls'],
    'Legs': ['Squats', 'Leg Press', 'Romanian Deadlift', 'Leg Curls', 'Calf Raises'],
    'Core/Cardio': ['Plank', 'Russian Twists', 'Burpees', 'Mountain Climbers', 'Jumping Jacks'],
  };

  static WorkoutPlan getPlanForToday(int daysPerWeek, String goal) {
    // 1 = Monday, 7 = Sunday
    final day = DateTime.now().weekday;

    // If goal is Fat Loss, add cardio to the end of every workout
    bool isFatLoss = goal.contains('Fat Loss');

    if (daysPerWeek == 3) {
      if (day == 1) return WorkoutPlan(title: 'PUSH DAY', focus: 'Chest, Shoulders, Triceps', exercises: [..._exerciseDb['Push']!, if (isFatLoss) _exerciseDb['Core/Cardio']![2]]);
      if (day == 3) return WorkoutPlan(title: 'PULL DAY', focus: 'Back, Biceps', exercises: [..._exerciseDb['Pull']!, if (isFatLoss) _exerciseDb['Core/Cardio']![3]]);
      if (day == 5) return WorkoutPlan(title: 'LEGS DAY', focus: 'Quads, Hamstrings, Calves', exercises: [..._exerciseDb['Legs']!, if (isFatLoss) _exerciseDb['Core/Cardio']![0]]);
      return WorkoutPlan(title: 'RECOVERY DAY', focus: 'Rest and muscle repair', exercises: [], isRestDay: true);
    } 
    else if (daysPerWeek == 4) {
      if (day == 1) return WorkoutPlan(title: 'UPPER BODY A', focus: 'Chest, Back, Arms', exercises: ['Bench Press', 'Barbell Rows', 'Shoulder Press', 'Bicep Curls', 'Tricep Pushdowns', if (isFatLoss) 'Burpees']);
      if (day == 2) return WorkoutPlan(title: 'LOWER BODY A', focus: 'Quads, Calves', exercises: ['Squats', 'Leg Press', 'Calf Raises', if (isFatLoss) 'Jumping Jacks']);
      if (day == 4) return WorkoutPlan(title: 'UPPER BODY B', focus: 'Shoulders, Back', exercises: ['Pull Ups', 'Incline Dumbbell Press', 'Lateral Raises', 'Face Pulls', 'Bicep Curls', if (isFatLoss) 'Russian Twists']);
      if (day == 5) return WorkoutPlan(title: 'LOWER BODY B', focus: 'Hamstrings, Glutes', exercises: ['Deadlift', 'Romanian Deadlift', 'Leg Curls', 'Calf Raises', if (isFatLoss) 'Plank']);
      return WorkoutPlan(title: 'RECOVERY DAY', focus: 'Rest and muscle repair', exercises: [], isRestDay: true);
    }
    else {
      // 5 or 6 days a week (High Intensity)
      if (day == 1) return WorkoutPlan(title: 'PUSH DAY', focus: 'Chest, Shoulders, Triceps', exercises: _exerciseDb['Push']!);
      if (day == 2) return WorkoutPlan(title: 'PULL DAY', focus: 'Back, Biceps', exercises: _exerciseDb['Pull']!);
      if (day == 3) return WorkoutPlan(title: 'LEGS DAY', focus: 'Quads, Hamstrings', exercises: _exerciseDb['Legs']!);
      if (day == 4) return WorkoutPlan(title: 'UPPER BODY', focus: 'Full Upper', exercises: ['Incline Dumbbell Press', 'Pull Ups', 'Lateral Raises', 'Face Pulls']);
      if (day == 5) return WorkoutPlan(title: 'LOWER BODY + CORE', focus: 'Legs & Abs', exercises: ['Romanian Deadlift', 'Leg Curls', 'Plank', 'Russian Twists']);
      if (day == 6 && daysPerWeek == 6) return WorkoutPlan(title: 'CARDIO & ABS', focus: 'Fat Burning', exercises: ['Burpees', 'Mountain Climbers', 'Jumping Jacks', 'Plank']);
      return WorkoutPlan(title: 'RECOVERY DAY', focus: 'Rest and muscle repair', exercises: [], isRestDay: true);
    }
  }
}
