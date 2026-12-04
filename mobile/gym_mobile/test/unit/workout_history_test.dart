import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/features/workouts/models/workout_models.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('hive_workout_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  tearDownAll(() async {
    await HiveService.close();
  });

  group('Workout History Hive Persistence Unit Tests', () {
    test('initially returns empty workout history', () {
      final workouts = HiveService.getCompletedWorkouts();
      expect(workouts, isEmpty);
      expect(HiveService.getWeeklyWorkoutCount(), 0);
    });

    test('saveCompletedWorkout saves a live workout session and retrieves it sorted by date descending', () async {
      final now = DateTime.now();
      final session1 = CompletedWorkoutSession(
        id: 'session_1',
        programId: 'ppl_hypertrophy',
        dayTitle: 'Day 1: Push Power',
        startTime: now.subtract(const Duration(hours: 3)),
        endTime: now.subtract(const Duration(hours: 2)),
        durationSeconds: 3600,
        totalVolumeKg: 8400.0,
        totalSets: 16,
        totalReps: 160,
        exerciseSummaries: [
          {
            'name': 'Barbell Flat Bench Press',
            'target_muscle': 'Chest',
            'equipment': 'Barbell',
            'sets_completed': 4,
            'total_sets': 4,
            'sets': [
              {'set_number': 1, 'weight_kg': 60.0, 'reps': 10, 'is_completed': true},
              {'set_number': 2, 'weight_kg': 70.0, 'reps': 10, 'is_completed': true},
              {'set_number': 3, 'weight_kg': 80.0, 'reps': 8, 'is_completed': true},
              {'set_number': 4, 'weight_kg': 85.0, 'reps': 6, 'is_completed': true},
            ],
          },
        ],
      );

      final session2 = CompletedWorkoutSession(
        id: 'session_2',
        programId: 'ppl_hypertrophy',
        dayTitle: 'Day 2: Pull Power',
        startTime: now.subtract(const Duration(hours: 1)),
        endTime: now,
        durationSeconds: 3200,
        totalVolumeKg: 7200.0,
        totalSets: 14,
        totalReps: 140,
        exerciseSummaries: [
          {
            'name': 'Barbell Bent Over Row',
            'target_muscle': 'Upper Back & Lats',
            'equipment': 'Barbell',
            'sets_completed': 4,
            'total_sets': 4,
            'sets': [
              {'set_number': 1, 'weight_kg': 60.0, 'reps': 10, 'is_completed': true},
            ],
          },
        ],
      );

      await HiveService.saveCompletedWorkout(session1.toJson());
      await HiveService.saveCompletedWorkout(session2.toJson());

      final history = HiveService.getCompletedWorkouts();
      expect(history.length, 2);
      // Newest first (session2 was 1 hour ago vs session1 was 3 hours ago)
      expect(history.first['id'], 'session_2');
      expect(history.first['day_title'], 'Day 2: Pull Power');
      expect(history.last['id'], 'session_1');

      // Weekly workout count should be 2
      expect(HiveService.getWeeklyWorkoutCount(), 2);
    });

    test('getLastExerciseRecord finds previous session performance for exercise auto-fill', () {
      final benchRecord = HiveService.getLastExerciseRecord('Barbell Flat Bench Press');
      expect(benchRecord, isNotNull);
      expect(benchRecord!['name'], 'Barbell Flat Bench Press');
      expect(benchRecord['sets_completed'], 4);

      final nonExistent = HiveService.getLastExerciseRecord('Incline Cable Fly');
      expect(nonExistent, isNull);
    });
  });
}
