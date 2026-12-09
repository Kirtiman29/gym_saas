import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/shell/screens/main_shell_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('shell_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  group('MainShellScreen Navigation & Integration Widget Tests', () {
    testWidgets('renders 5 bottom navigation tabs and defaults to TodayScreen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Check BottomNavigationBar items
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Run'), findsOneWidget);
      expect(find.text('Exercises'), findsOneWidget);
      expect(find.text('Analytics'), findsOneWidget);
      expect(find.text('Gym Log'), findsOneWidget);

      // Verify TodayScreen content is shown
      expect(find.text('RUVANTA'), findsOneWidget);
      expect(find.text('Good Morning, Alex'), findsOneWidget);
      expect(find.text('DAILY STEPS'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('navigates to Run tab when tapped', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'Run' tab
      await tester.tap(find.text('Run'));
      await tester.pumpAndSettle();

      expect(find.text('Run & Distance'), findsOneWidget);
      expect(find.text('Start Run'), findsOneWidget);
      expect(find.text('GPS READY'), findsOneWidget);
      expect(find.text('INDOOR / TREADMILL'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('navigates to Exercises tab when tapped', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'Exercises' tab
      await tester.tap(find.text('Exercises'));
      await tester.pumpAndSettle();

      expect(find.text('Exercise Library'), findsOneWidget);
      expect(find.text('Barbell Bench Press'), findsOneWidget);
      expect(find.text('Barbell Back Squat'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('navigates to Analytics tab when tapped', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'Analytics' tab
      await tester.tap(find.text('Analytics'));
      await tester.pumpAndSettle();

      expect(find.text('Athlete Analytics'), findsOneWidget);
      expect(find.text('STRENGTH & VOLUME'), findsOneWidget);
      expect(find.text('BODY & BMI'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('navigates to Gym Log tab and displays Logger, Custom Workout, and PRs', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'Gym Log' tab
      await tester.tap(find.text('Gym Log'));
      await tester.pumpAndSettle();

      expect(find.text('Gym Logger'), findsOneWidget);
      expect(find.text('Create Custom Workout'), findsOneWidget);
      expect(find.text('Quick Freestyle Session'), findsOneWidget);

      // Switch to Personal Records tab
      await tester.tap(find.text('PERSONAL RECORDS (PR)'));
      await tester.pumpAndSettle();
      expect(find.text('No Personal Records Yet'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
