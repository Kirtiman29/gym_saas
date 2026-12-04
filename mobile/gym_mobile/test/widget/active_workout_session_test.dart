import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/workouts/data/bundled_programs.dart';
import 'package:gym_mobile/features/workouts/screens/active_workout_session_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('active_session_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  group('ActiveWorkoutSessionScreen Live In-Gym HUD Tests', () {
    testWidgets('renders active workout HUD with exercises, set rows, and stopwatch', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final day = BundledPrograms.todayDefaultDay;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: ActiveWorkoutSessionScreen(workoutDay: day),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Header checks
      expect(find.text(day.dayTitle), findsOneWidget);
      expect(find.text('Plate Calculator'), findsNothing); // Tooltip only
      expect(find.byIcon(LucideIcons.weight), findsOneWidget); // Plate calculator icon
      expect(find.text('Finish'), findsOneWidget);

      // Stats checks
      expect(find.text('TIME'), findsOneWidget);
      expect(find.text('VOLUME'), findsOneWidget);
      expect(find.text('PROGRESS'), findsOneWidget);

      // Exercises checks
      expect(find.text('Barbell Flat Bench Press'), findsOneWidget);
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);

      // Check first set completion toggle
      final checkIcons = find.byIcon(LucideIcons.check);
      expect(checkIcons, findsWidgets);

      // Tap on the first set's checkmark to log completion
      await tester.tap(checkIcons.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Rest interval timer should appear
      expect(find.text('REST INTERVAL'), findsOneWidget);
      expect(find.text('+30s'), findsOneWidget);

      // Tap +30s booster
      await tester.tap(find.text('+30s'));
      await tester.pump();

      // Tap Skip on rest timer
      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Rest timer dismissed
      expect(find.text('REST INTERVAL'), findsNothing);

      // Clean up widget tree to cancel periodic timers
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('opens Plate Calculator sheet when plate icon is tapped', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final day = BundledPrograms.todayDefaultDay;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: ActiveWorkoutSessionScreen(workoutDay: day),
        ),
      );
      await tester.pump();

      // Tap plate calculator action button
      await tester.tap(find.byIcon(LucideIcons.weight));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Barbell Plate Calculator modal sheet should be visible
      expect(find.text('Barbell Plate Calculator'), findsOneWidget);
      expect(find.text('BAR WEIGHT:'), findsOneWidget);
      expect(find.textContaining('EACH SIDE LOAD:'), findsOneWidget);

      // Close modal by tapping X
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      // Modal closed
      expect(find.text('Barbell Plate Calculator'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('shows warning snackbar if finish is tapped without any completed sets', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final day = BundledPrograms.todayDefaultDay;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: ActiveWorkoutSessionScreen(workoutDay: day),
        ),
      );
      await tester.pump();

      // Tap Finish without completing any sets
      await tester.tap(find.text('Finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // SnackBar warning
      expect(find.text('Log at least 1 completed set to record session.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('completing a set and finishing triggers confirmation dialog and celebration modal', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final day = BundledPrograms.todayDefaultDay;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: ActiveWorkoutSessionScreen(workoutDay: day),
        ),
      );
      await tester.pump();

      // Check first set
      final checkIcons = find.byIcon(LucideIcons.check);
      await tester.tap(checkIcons.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Tap Finish
      await tester.tap(find.text('Finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Confirmation dialog
      expect(find.text('Finish Workout?'), findsOneWidget);
      expect(find.text('Finish & Save'), findsOneWidget);

      // Confirm finish
      await tester.tap(find.text('Finish & Save'));
      await tester.pump();
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();

      // Celebration modal bottom sheet
      expect(find.text('WORKOUT CRUSHED! 🎉'), findsOneWidget);
      expect(find.text('Save & Return to Dashboard'), findsOneWidget);

      // Dismiss celebration sheet
      await tester.tap(find.text('Save & Return to Dashboard'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify session was saved in Hive
      final history = HiveService.getCompletedWorkouts();
      expect(history, isNotEmpty);
      expect(history.first['day_title'], day.dayTitle);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
