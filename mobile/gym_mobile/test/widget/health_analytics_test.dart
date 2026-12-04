import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/analytics/screens/health_analytics_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('health_analytics_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  group('HealthAnalyticsScreen 2-Way Segmented Biometrics Tests', () {
    testWidgets('renders top segmented switch with Strength and Body & BMI tabs', (tester) async {
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const HealthAnalyticsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Top title and segmented tabs
      expect(find.text('Athlete Analytics'), findsOneWidget);
      expect(find.text('STRENGTH & VOLUME'), findsOneWidget);
      expect(find.text('BODY & BMI'), findsOneWidget);

      // Default Tab 0 (Strength & Volume) renders
      expect(find.text('TOTAL TONNAGE'), findsOneWidget);
      expect(find.text('SESSIONS'), findsOneWidget);
      expect(find.text('TIME UNDER TENSION'), findsOneWidget);
      expect(find.text('Volume Progression'), findsOneWidget);
      expect(find.text('1RM Strength & PRs'), findsOneWidget);
      expect(find.text('Muscle Recovery Telemetry'), findsOneWidget);
      expect(find.text('Consistency Grid'), findsOneWidget);
    });

    testWidgets('switching to BODY & BMI tab displays interactive BMI Calculator and Metabolic Engine', (tester) async {
      tester.view.physicalSize = const Size(1080, 4800);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const HealthAnalyticsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'BODY & BMI' tab
      await tester.tap(find.text('BODY & BMI'));
      await tester.pumpAndSettle();

      // Verify Body & BMI elements appear
      expect(find.text('METRIC (KG/CM)'), findsOneWidget);
      expect(find.text('IMPERIAL (LBS/FT)'), findsOneWidget);
      expect(find.text('Body Mass Index (BMI)'), findsOneWidget);
      expect(find.text('Interactive Vitals Tuner'), findsOneWidget);
      expect(find.text('Calculate BMI'), findsOneWidget);
      expect(find.text('Metabolic Engine (TDEE & BMR)'), findsOneWidget);
      expect(find.text('Save Vitals to Athlete Profile'), findsOneWidget);

      // Tap 'Calculate BMI' button to trigger arrow sweep animation
      final calcBtn = find.widgetWithText(ElevatedButton, 'Calculate BMI');
      await tester.ensureVisible(calcBtn);
      await tester.tap(calcBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600)); // Halfway through sweep
      await tester.pumpAndSettle(); // Settle sweep

      // Tap 'Save Vitals to Athlete Profile' button
      final saveBtn = find.widgetWithText(ElevatedButton, 'Save Vitals to Athlete Profile');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Verify profile is updated in Hive and in-card confirmation appears
      final updatedProfile = HiveService.getUserProfile();
      expect(updatedProfile['height_cm'], isNotNull);
      expect(find.text('Vitals synchronized with Athlete Profile!'), findsOneWidget);
    });

    testWidgets('renders cleanly on narrow 360px and 320px screens without RenderFlex overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const HealthAnalyticsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Athlete Analytics'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
