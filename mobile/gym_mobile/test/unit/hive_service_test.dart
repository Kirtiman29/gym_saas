import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_mobile/core/database/hive_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('hive_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  tearDownAll(() async {
    await HiveService.close();
  });

  group('HiveService Offline Local Storage Unit Tests', () {
    test('getTodayMetrics returns clean default aggregated record on first launch', () {
      final metrics = HiveService.getTodayMetrics();
      expect(metrics['date'], HiveService.todayKey);
      expect(metrics['steps'], 0);
      expect(metrics['water_ml'], 0);
      expect(metrics['distance_km'], 0.0);
    });

    test('updateTodaySteps updates steps, distance, and calories correctly', () async {
      await HiveService.updateTodaySteps(7420);

      final metrics = HiveService.getTodayMetrics();
      expect(metrics['steps'], 7420);
      // 7420 * 0.00075 = 5.565 km => rounded to 5.57 km
      expect(metrics['distance_km'], 5.57);
      // 7420 * 0.043 = 319.06 => rounded to 319 kcal
      expect(metrics['calories_kcal'], 319);
    });

    test('addTodayWater increments daily water intake without resetting steps', () async {
      await HiveService.addTodayWater(250);
      var metrics = HiveService.getTodayMetrics();
      expect(metrics['water_ml'], 250);
      expect(metrics['steps'], 7420); // Steps preserved

      await HiveService.addTodayWater(250);
      metrics = HiveService.getTodayMetrics();
      expect(metrics['water_ml'], 500);
    });

    test('getLast7DaysMetrics returns 7 records for weekly cadence chart', () {
      final last7 = HiveService.getLast7DaysMetrics();
      expect(last7.length, 7);
      // Last element should be today's record
      expect(last7.last['date'], HiveService.todayKey);
      expect(last7.last['steps'], 7420);
      expect(last7.last['water_ml'], 500);
    });

    test('getUserProfile returns athlete profile and saveUserProfile persists updates', () async {
      final profile = HiveService.getUserProfile();
      expect(profile['name'], 'Alex Morgan');
      expect(profile['step_goal'], 10000);

      profile['name'] = 'Vikram Malhotra';
      await HiveService.saveUserProfile(profile);

      final updated = HiveService.getUserProfile();
      expect(updated['name'], 'Vikram Malhotra');
    });

    test('getStepGoal and setStepGoal customize user target dynamically', () async {
      expect(HiveService.getStepGoal(), 10000);
      await HiveService.setStepGoal(6000);
      expect(HiveService.getStepGoal(), 6000);
    });

    test('getYesterdayMetrics and getWeeklyStepSummary calculate history correctly', () {
      final yesterday = HiveService.getYesterdayMetrics();
      expect(yesterday, isNotNull);
      expect(yesterday.containsKey('steps'), isTrue);

      final summary = HiveService.getWeeklyStepSummary();
      expect(summary.containsKey('total_steps'), isTrue);
      expect(summary.containsKey('daily_average'), isTrue);
      expect(summary['target_goal'], 6000);
    });

    test('goal notification flag persists without overriding step counts', () async {
      expect(HiveService.isGoalNotifiedToday(), isFalse);
      await HiveService.setGoalNotifiedToday(true);
      expect(HiveService.isGoalNotifiedToday(), isTrue);
    });

    test('getTodayActiveMinutes calculates dynamically from steps, runs, and workouts', () async {
      await HiveService.updateTodaySteps(0);
      expect(HiveService.getTodayActiveMinutes(), 0);

      await HiveService.updateTodaySteps(3500); // ~35 mins
      expect(HiveService.getTodayActiveMinutes(), 35);

      await HiveService.saveCompletedWorkout({
        'id': 'w_today_1',
        'start_time': DateTime.now().toIso8601String(),
        'duration_seconds': 1800, // 30 mins
      });
      expect(HiveService.getTodayActiveMinutes(), 65);
    });
  });
}
