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
      expect(find.text('Workouts'), findsOneWidget);
      expect(find.text('Exercises'), findsOneWidget);
      expect(find.text('Analytics'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      // Verify TodayScreen content is shown
      expect(find.text('AURUM'), findsOneWidget);
      expect(find.text('Good Morning, Alex'), findsOneWidget);
      expect(find.text('DAILY STEPS'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('navigates to Workouts tab when tapped', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'Workouts' tab
      await tester.tap(find.text('Workouts'));
      await tester.pumpAndSettle();

      expect(find.text('Workout Programs'), findsOneWidget);
      expect(find.text('Push • Pull • Legs'), findsOneWidget);
      expect(find.text('Offline Vault Active'), findsOneWidget);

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

    testWidgets('navigates to Profile tab and displays Partner Gym Gateway', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'Profile' tab
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Athlete Profile'), findsOneWidget);
      expect(find.text('Alex Morgan'), findsOneWidget);
      expect(find.text('Member of an Aurum Partner Gym?'), findsOneWidget);
      expect(find.text('Scan Gym QR Pass'), findsOneWidget);
      expect(find.text('Enter 6-Digit Gym Code'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
