import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/shell/screens/main_shell_screen.dart';
import 'package:gym_mobile/features/splash/screens/splash_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('splash_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  group('SplashScreen Widget Tests', () {
    testWidgets('renders OnyxFit splash screen elements without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SplashScreen(enableAutoAdvance: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('SYSTEM READY'), findsOneWidget);
      expect(find.text('ONYXFIT'), findsOneWidget);
      expect(find.text('STEPS • GPS RUN • STRENGTH'), findsOneWidget);
      expect(find.text('INITIALIZING'), findsOneWidget);
      expect(find.text('Enter Today'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('tapping Enter Today navigates to MainShellScreen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SplashScreen(enableAutoAdvance: false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enter Today'));
      await tester.pumpAndSettle();

      expect(find.byType(MainShellScreen), findsOneWidget);
      expect(find.text('DAILY STEPS'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
