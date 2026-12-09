import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/services/pedometer_service.dart';
import 'package:gym_mobile/core/services/step_day_resolver.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('pedometer_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  tearDownAll(() async {
    PedometerService.resetForTest();
    await HiveService.close();
  });

  group('PedometerService & Biometric Calculations Unit Tests', () {
    test('addSimulatedSteps updates today steps, distance (km), and calories (kcal)', () async {
      await PedometerService.addSimulatedSteps(5000);

      final metrics = HiveService.getTodayMetrics();
      expect(metrics['steps'], 5000);
      // 5000 * 0.00075 = 3.75 km
      expect(metrics['distance_km'], 3.75);
      // 5000 * 0.043 = 215 kcal
      expect(metrics['calories_kcal'], 215);
    });

    test('addSimulatedSteps accumulates incrementally without data loss', () async {
      await PedometerService.addSimulatedSteps(2420);

      final metrics = HiveService.getTodayMetrics();
      expect(metrics['steps'], 7420);
      // 7420 * 0.00075 = 5.565 km => 5.57 km
      expect(metrics['distance_km'], 5.57);
      // 7420 * 0.043 = 319.06 => 319 kcal
      expect(metrics['calories_kcal'], 319);
    });
  });

  group('StepDayResolver & Midnight Rollover Unit Tests', () {
    test('fresh install anchors baseline to current boot steps so historical steps are ignored', () {
      final baseline = StepDayResolver.resolveBaseline(
        rawBootSteps: 42000,
        today: '2026-12-08',
        currentDayBaseline: -1,
        currentDaySavedSteps: 0,
        lastBootSteps: -1,
        lastBootDate: '',
      );
      expect(baseline, 42000);
      expect(
        StepDayResolver.calculateDaySteps(rawBootSteps: 42000, baseline: baseline),
        0,
      );
    });

    test('midnight rollover preserves steps walked after 12 AM before app was opened', () async {
      PedometerService.resetForTest();
      final day1 = DateTime(2026, 1, 10, 23, 50);
      final day2Morning = DateTime(2026, 1, 11, 8, 0);

      // Day 1: Initial sensor reading at 50,000 boot steps, then walk 10 continuous steps
      await PedometerService.processStepCount(50000, timestamp: day1, now: day1);
      for (int i = 1; i <= 10; i++) {
        final t = day1.add(Duration(milliseconds: 500 * i));
        await PedometerService.processStepCount(50000 + i, timestamp: t, now: day1);
      }

      final day1Metrics = HiveService.getOrCreateMetricsForDateKey('2026-01-10');
      expect(day1Metrics['steps'], 10);
      expect(HiveService.getPedometerState()['last_boot_steps'], 50010);

      // Simulate app closed overnight; user walks 800 steps after 12 AM before opening app at 8 AM
      PedometerService.resetForTest();
      await PedometerService.processStepCount(
        50810,
        timestamp: day2Morning,
        now: day2Morning,
      );

      final day2Metrics = HiveService.getOrCreateMetricsForDateKey('2026-01-11');
      expect(day2Metrics['baseline_boot_steps'], 50010);
      expect(day2Metrics['steps'], 800);

      // Subsequent 5 live walking steps should add +5 (805 total) with no double-counting
      for (int i = 1; i <= 5; i++) {
        final t = day2Morning.add(Duration(milliseconds: 500 * i));
        await PedometerService.processStepCount(50810 + i, timestamp: t, now: day2Morning);
      }
      expect(HiveService.getOrCreateMetricsForDateKey('2026-01-11')['steps'], 805);
      expect(HiveService.getOrCreateMetricsForDateKey('2026-01-10')['steps'], 10);
    });

    test('device reboot overnight or mid-day preserves saved steps and counts post-reboot steps', () async {
      PedometerService.resetForTest();
      final day3 = DateTime(2026, 1, 12, 9, 0);

      // Simulate prior day had last_boot_steps = 50815; device rebooted overnight and user walked 250 steps
      await PedometerService.processStepCount(250, timestamp: day3, now: day3);
      expect(HiveService.getOrCreateMetricsForDateKey('2026-01-12')['steps'], 250);

      // Mid-day reboot after 250 saved steps: hardware resets to 0 and user walks 40 steps
      await PedometerService.processStepCount(
        40,
        timestamp: day3.add(const Duration(hours: 2)),
        now: day3.add(const Duration(hours: 2)),
      );
      expect(HiveService.getOrCreateMetricsForDateKey('2026-01-12')['steps'], 290);
    });

    test('ignores 0-step HAL glitch and guards against 162k raw boot-counter leak', () async {
      PedometerService.resetForTest();
      final day4 = DateTime(2026, 1, 13, 10, 0);

      // Bogus 0 event must be ignored completely
      await PedometerService.processStepCount(0, timestamp: day4, now: day4);
      await PedometerService.processStepCount(162779, timestamp: day4, now: day4);

      final m = HiveService.getOrCreateMetricsForDateKey('2026-01-13');
      expect(m['steps'], 0);
      expect(m['baseline_boot_steps'], 162779);

      // Even if baseline was corrupted to 0 before, spike guard re-anchors instead of committing 162779
      await HiveService.setBaselineBootStepsForDate('2026-01-13', 0);
      PedometerService.resetForTest();
      await PedometerService.processStepCount(
        162900,
        timestamp: day4.add(const Duration(minutes: 5)),
        now: day4.add(const Duration(minutes: 5)),
      );
      expect(HiveService.getOrCreateMetricsForDateKey('2026-01-13')['steps'], 0);
      expect(HiveService.getOrCreateMetricsForDateKey('2026-01-13')['baseline_boot_steps'], 162900);
    });

    test('healCorruptedTodaySteps resets leaked raw boot step count (>80k)', () async {
      final day5 = DateTime(2026, 1, 14, 14, 0);
      await HiveService.updateStepsForDate('2026-01-14', 162779);
      await HiveService.setBaselineBootStepsForDate('2026-01-14', 0);
      await HiveService.savePedometerState(lastBootSteps: 162779, lastBootDate: '2026-01-14');

      final healed = await PedometerService.healCorruptedTodaySteps(day5);
      expect(healed, isTrue);

      final fixed = HiveService.getOrCreateMetricsForDateKey('2026-01-14');
      expect(fixed['steps'], 0);
      expect(fixed['baseline_boot_steps'], 162779);
    });
  });
}
