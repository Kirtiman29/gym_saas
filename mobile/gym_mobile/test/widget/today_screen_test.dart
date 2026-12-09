import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/today/screens/today_screen.dart';
import 'package:gym_mobile/features/today/widgets/step_history_bottom_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('today_screen_test_');
    await HiveService.init(subDir: tempDir.path);
    // Pre-populate with realistic 7,420 steps and 2,250ml water
    await HiveService.updateTodaySteps(7420);
    await HiveService.addTodayWater(2250);
  });

  group('TodayScreen Widget & Integration Tests', () {
    testWidgets('renders all Stitch AI modules: step ring, consistency cadence, hydration, and focus workout', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const TodayScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Top branding & Greeting (without notification bell or profile avatar in header)
      expect(find.text('RUVANTA'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      final headerRow = find.ancestor(of: find.text('RUVANTA'), matching: find.byType(Row)).last;
      expect(find.descendant(of: headerRow, matching: find.byIcon(LucideIcons.bell)), findsNothing);
      expect(find.byIcon(LucideIcons.user), findsNothing);
      expect(find.text('Good Morning, Alex'), findsOneWidget);
      expect(find.text('Ready for your daily peak?'), findsOneWidget);

      // Hero Step Counter Ring
      expect(find.text('DAILY STEPS'), findsOneWidget);
      expect(find.text('7420'), findsOneWidget);
      expect(find.text('of 10k steps'), findsOneWidget);
      expect(find.text('74%'), findsOneWidget);

      // Sub-metrics pill
      expect(find.text('5.6'), findsOneWidget); // 5.57 => 5.6
      expect(find.text('km'), findsOneWidget);
      expect(find.text('319'), findsOneWidget);
      expect(find.text('kcal'), findsOneWidget);

      // Consistency Cadence Bar
      expect(find.text('CONSISTENCY CADENCE'), findsOneWidget);
      expect(find.text('92% On-Target'), findsOneWidget);

      // Daily Hydration Card
      expect(find.text('Daily Hydration'), findsOneWidget);
      expect(find.text('2.25L / 3.0L (75%)'), findsOneWidget);

      // Today's Focus Workout Card
      expect(find.text("TODAY'S FOCUS"), findsOneWidget);
      expect(find.text('Push Power & Core'), findsOneWidget);
      expect(find.text('Start Session'), findsOneWidget);

      // Recovery Tiles
      expect(find.text('SLEEP'), findsOneWidget);
      expect(find.text('7h 48m'), findsOneWidget);
      expect(find.text('RESTING HR'), findsOneWidget);
      expect(find.text('58 bpm'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('tapping +250ML increments water intake and updates readout reactively', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const TodayScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2.25L / 3.0L (75%)'), findsOneWidget);

      // Tap on '+250ML' button
      await tester.tap(find.text('+250ML'));
      await tester.pumpAndSettle();

      // 2250 + 250 = 2500 ml => 2.50L / 3.0L (83%)
      expect(find.text('2.50L / 3.0L (83%)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('renders cleanly on narrow 360px and 320px screens without any RenderFlex overflow', (tester) async {
      // Simulate compact 360x780 phone (e.g. Galaxy A series or Pixel compact)
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const TodayScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Ensure no overflow errors occurred
      expect(tester.takeException(), isNull);
      expect(find.byType(TodayScreen), findsOneWidget);

      // Now test ultra-compact 320px device width
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('RUVANTA'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('StepHistoryBottomSheet renders Week and Month views on narrow 360px/320px without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: StepHistoryBottomSheet()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Step Analytics & History'), findsOneWidget);
      expect(find.text('WEEKLY BIOMETRIC TOTALS'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify narrower 320px width also renders Week & Month tabs cleanly
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Last Month'));
      await tester.pumpAndSettle();
      expect(find.text('LAST 30 DAYS'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
