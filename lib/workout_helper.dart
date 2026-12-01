enum ExerciseType { weight, bodyweight, time, cardio }

class WorkoutSkill {
  final String name; final String description; final String requiredExercise; final int requiredReps;
  WorkoutSkill(this.name, this.description, this.requiredExercise, this.requiredReps);
}

class WorkoutHelper {
  static final Map<String, ExerciseType> library = {
    'Bench Press': ExerciseType.weight, 'Squat': ExerciseType.weight, 'Deadlift': ExerciseType.weight,
    'Shoulder Press': ExerciseType.weight, 'Barbell Rows': ExerciseType.weight, 'Bicep Curls': ExerciseType.weight,
    'Tricep Pushdowns': ExerciseType.weight, 'Leg Press': ExerciseType.weight, 'Romanian Deadlift': ExerciseType.weight,
    'Pull Ups': ExerciseType.bodyweight, 'Chin Ups': ExerciseType.bodyweight, 'Dips': ExerciseType.bodyweight,
    'Push Ups': ExerciseType.bodyweight, 'Inverted Rows': ExerciseType.bodyweight, 'Pistol Squats': ExerciseType.bodyweight,
    'Plank': ExerciseType.time, 'Wall Sit': ExerciseType.time, 'Hollow Body Hold': ExerciseType.time,
    'Running': ExerciseType.cardio, 'Cycling': ExerciseType.cardio, 'Jump Rope': ExerciseType.cardio, 'Swimming': ExerciseType.cardio,
  };

  static final List<WorkoutSkill> skillTree = [
    WorkoutSkill('Iron Body', 'Complete 100 total Push Ups', 'Push Ups', 100),
    WorkoutSkill('Muscle Up', 'Complete 50 Pull Ups & 50 Dips', 'Pull Ups', 50),
    WorkoutSkill('Pistol Squat', 'Complete 100 total Squats', 'Squat', 100),
    WorkoutSkill('Marathoner', 'Run a total of 50km', 'Running', 50),
  ];

  static ExerciseType getType(String name) {
    if (library.containsKey(name)) return library[name]!;
    final l = name.toLowerCase();
    if (l.contains('run') || l.contains('cycle') || l.contains('jump') || l.contains('swim')) return ExerciseType.cardio;
    if (l.contains('plank') || l.contains('hold') || l.contains('sit')) return ExerciseType.time;
    if (l.contains('pull') || l.contains('push') || l.contains('dip')) return ExerciseType.bodyweight;
    return ExerciseType.weight;
  }

  static String getTypeLabel(ExerciseType type) {
    switch (type) {
      case ExerciseType.weight: return 'Weight & Reps';
      case ExerciseType.bodyweight: return 'Bodyweight Reps';
      case ExerciseType.time: return 'Time (Seconds)';
      case ExerciseType.cardio: return 'Cardio (Distance)';
    }
  }
}
