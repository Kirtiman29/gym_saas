import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/services/pedometer_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('pedometer_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  tearDownAll(() async {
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
}
