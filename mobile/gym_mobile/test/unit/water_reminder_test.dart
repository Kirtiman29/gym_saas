import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/services/pedometer_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('water_reminder_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  tearDownAll(() async {
    await HiveService.close();
  });

  group('Smart Hydration Reminder Logic Unit Tests', () {
    test('returns false during night hours (Do Not Disturb between 10 PM - 8 AM)', () async {
      await HiveService.setWaterReminderEnabled(true);
      await HiveService.setWaterGoal(3000);

      // 11:30 PM (23:30)
      final nightTime = DateTime(2026, 11, 4, 23, 30);
      final shouldNotify = await PedometerService.checkHydrationReminder(nightTime);
      expect(shouldNotify, isFalse);

      // 4:00 AM
      final earlyMorning = DateTime(2026, 11, 4, 4, 0);
      final shouldNotifyEarly = await PedometerService.checkHydrationReminder(earlyMorning);
      expect(shouldNotifyEarly, isFalse);
    });

    test('returns false when water reminders are disabled in settings', () async {
      await HiveService.setWaterReminderEnabled(false);

      // 2:00 PM (14:00) daytime
      final dayTime = DateTime(2026, 11, 4, 14, 0);
      final shouldNotify = await PedometerService.checkHydrationReminder(dayTime);
      expect(shouldNotify, isFalse);
    });

    test('returns false when daily water goal is already 100% achieved', () async {
      await HiveService.setWaterReminderEnabled(true);
      await HiveService.setWaterGoal(3000);
      await HiveService.setTodayWater(3000); // 100% completed

      final dayTime = DateTime(2026, 11, 4, 14, 0);
      final shouldNotify = await PedometerService.checkHydrationReminder(dayTime);
      expect(shouldNotify, isFalse);
    });

    test('returns false if user drank water recently within the interval', () async {
      await HiveService.setWaterReminderEnabled(true);
      await HiveService.setWaterGoal(3000);
      await HiveService.setTodayWater(500); // Drank 500ml
      await HiveService.setWaterReminderIntervalHours(2);

      // User drank at 12:00 PM
      final drinkTime = DateTime(2026, 11, 4, 12, 0);
      await HiveService.setLastWaterDrinkMillis(drinkTime.millisecondsSinceEpoch);

      // 12:45 PM (only 45 mins passed, less than 2 hours)
      final checkTime = DateTime(2026, 11, 4, 12, 45);
      final shouldNotify = await PedometerService.checkHydrationReminder(checkTime);
      expect(shouldNotify, isFalse);
    });

    test('returns true and fires reminder when 2+ hours have passed during active day', () async {
      await HiveService.setWaterReminderEnabled(true);
      await HiveService.setWaterGoal(3000);
      await HiveService.setTodayWater(500); // 2500ml remaining
      await HiveService.setWaterReminderIntervalHours(2);

      // User drank at 10:00 AM
      final drinkTime = DateTime(2026, 11, 4, 10, 0);
      await HiveService.setLastWaterDrinkMillis(drinkTime.millisecondsSinceEpoch);
      await HiveService.setLastWaterReminderMillis(0);

      // 12:30 PM (2.5 hours passed)
      final checkTime = DateTime(2026, 11, 4, 12, 30);
      final shouldNotify = await PedometerService.checkHydrationReminder(checkTime);
      expect(shouldNotify, isTrue);

      // Verify that reminder timestamp was recorded in Hive
      expect(HiveService.getLastWaterReminderMillis(), checkTime.millisecondsSinceEpoch);
    });
  });
}
