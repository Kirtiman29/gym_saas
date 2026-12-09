import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/running/screens/running_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('running_recovery_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  tearDownAll(() async {
    await HiveService.clearActiveRunSnapshot();
    await HiveService.close();
  });

  group('RunningScreen Background & Lock-Screen Recovery Tests', () {
    test('HiveService saves, reads, and clears active run snapshot cleanly', () async {
      await HiveService.saveActiveRunSnapshot({
        'state': 'running',
        'accumulated_ms': 60000,
        'segment_started_ms': DateTime.now().millisecondsSinceEpoch - 65000,
        'distance_meters': 1420.0,
        'run_steps': 1850,
        'today_steps_baseline': 1000,
        'route_points': const [
          {'lat': 28.6139, 'lng': 77.2090},
          {'lat': 28.6180, 'lng': 77.2120},
        ],
      });
      final saved = HiveService.getActiveRunSnapshot();
      expect(saved, isNotNull);
      expect(saved!['state'], 'running');
      expect(saved['distance_meters'], 1420.0);
    });

    testWidgets('restores active running session and real wall-clock elapsed time after background kill', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const RunningScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Restores distance, real elapsed wall-clock timer (02:05+), and active controls
      expect(find.text('1.42'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Finish & Save'), findsOneWidget);
      expect(find.text('GPS Active • Tracking outdoor distance'), findsOneWidget);
      expect(find.textContaining('02:0'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    test('updates persisted snapshot to paused state outside FakeAsync', () async {
      await HiveService.saveActiveRunSnapshot({
        'state': 'paused',
        'session_start_time': DateTime.now().subtract(const Duration(minutes: 10)).toIso8601String(),
        'accumulated_ms': 300000,
        'segment_started_ms': 0,
        'distance_meters': 2500.0,
        'run_steps': 3100,
        'route_points': const [
          {'lat': 28.6139, 'lng': 77.2090},
        ],
      });
      expect(HiveService.getActiveRunSnapshot()?['state'], 'paused');
    });

    testWidgets('restores paused run session and shows Resume button', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const RunningScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2.50'), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('Finish & Save'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
