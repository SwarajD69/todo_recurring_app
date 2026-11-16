enum ExerciseType { weight, bodyweight, time, cardio }

class WorkoutSkill {
  final String name;
  final String description;
  final String requiredExercise;
  final int requiredReps;
  WorkoutSkill(this.name, this.description, this.requiredExercise, this.requiredReps);
}

class WorkoutHelper {
  static final Map<String, ExerciseType> library = {
    'Bench Press': ExerciseType.weight, 'Squat': ExerciseType.weight, 'Deadlift': ExerciseType.weight,
    'Pull Ups': ExerciseType.bodyweight, 'Dips': ExerciseType.bodyweight, 'Push Ups': ExerciseType.bodyweight,
    'Running': ExerciseType.cardio, 'Plank': ExerciseType.time,
  };

  // FOUNDATION-BASED SKILLS
  static final List<WorkoutSkill> skillTree = [
    WorkoutSkill('Iron Body', 'Complete 100 total Push Ups', 'Push Ups', 100),
    WorkoutSkill('Muscle Up', 'Complete 50 Pull Ups & 50 Dips', 'Pull Ups', 50), // Simplified for this demo
    WorkoutSkill('Pistol Squat', 'Complete 100 total Squats', 'Squat', 100),
    WorkoutSkill('Marathoner', 'Run a total of 50km', 'Running', 50),
  ];

  static ExerciseType getType(String name) {
    if (library.containsKey(name)) return library[name]!;
    return ExerciseType.weight; // Default fallback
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
