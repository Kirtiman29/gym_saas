import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/services/music_bridge_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/analytics/screens/health_analytics_screen.dart';
import 'package:gym_mobile/features/exercises/data/master_exercise_catalog.dart';
import 'package:gym_mobile/features/exercises/screens/exercise_catalog_screen.dart';
import 'package:gym_mobile/features/exercises/widgets/exercise_detail_sheet.dart';
import 'package:gym_mobile/features/profile/screens/athlete_profile_screen.dart';
import 'package:gym_mobile/features/running/screens/running_screen.dart';
import 'package:gym_mobile/features/running/widgets/run_route_summary_sheet.dart';
import 'package:gym_mobile/features/shell/screens/main_shell_screen.dart';
import 'package:gym_mobile/features/splash/screens/splash_screen.dart';
import 'package:gym_mobile/features/today/screens/today_screen.dart';
import 'package:gym_mobile/features/today/widgets/step_goal_bottom_sheet.dart';
import 'package:gym_mobile/features/today/widgets/step_history_bottom_sheet.dart';
import 'package:gym_mobile/features/today/widgets/water_reminder_bottom_sheet.dart';
import 'package:gym_mobile/features/workouts/data/bundled_programs.dart';
import 'package:gym_mobile/features/workouts/screens/active_workout_session_screen.dart';
import 'package:gym_mobile/features/workouts/screens/gym_logger_screen.dart';
import 'package:gym_mobile/features/workouts/screens/workout_programs_screen.dart';
import 'package:gym_mobile/features/workouts/widgets/custom_workout_builder_sheet.dart';
import 'package:gym_mobile/features/workouts/widgets/plate_calculator_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('responsive_audit_');
    await HiveService.init(subDir: tempDir.path);
    await HiveService.updateTodaySteps(8450);
    await HiveService.addTodayWater(1750);
  });

  /// Helper that wraps [child] in a simulated phone viewport + safe area insets + text scale
  Future<void> pumpDevice(
    WidgetTester tester, {
    required Widget child,
    required Size size,
    EdgeInsets safeInsets = EdgeInsets.zero,
    double textScale = 1.0,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = FakeViewPadding(
      top: safeInsets.top,
      bottom: safeInsets.bottom,
      left: safeInsets.left,
      right: safeInsets.right,
    );
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            padding: safeInsets,
            viewPadding: safeInsets,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  group('Full App Responsive & Cross-Device Overflow Audit', () {
    const seSize = Size(320, 568); // Smallest Android / iPhone SE
    const iphoneNotchSize = Size(393, 852); // iPhone 15 / Dynamic Island + Home Bar
    const iphoneInsets = EdgeInsets.only(top: 59, bottom: 34);

    testWidgets('SplashScreen renders cleanly on 320x568 and Dynamic Island iPhone', (tester) async {
      await pumpDevice(
        tester,
        child: const SplashScreen(enableAutoAdvance: false),
        size: seSize,
        textScale: 1.2,
      );
      expect(tester.takeException(), isNull);

      await pumpDevice(
        tester,
        child: const SplashScreen(enableAutoAdvance: false),
        size: iphoneNotchSize,
        safeInsets: iphoneInsets,
        textScale: 1.2,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('MainShellScreen + TodayScreen render cleanly on 320x568 and iOS Dynamic Island', (tester) async {
      await pumpDevice(tester, child: const MainShellScreen(), size: seSize, textScale: 1.2);

      await pumpDevice(
        tester,
        child: const TodayScreen(),
        size: iphoneNotchSize,
        safeInsets: iphoneInsets,
        textScale: 1.25,
      );
    });

    testWidgets('RunningScreen & RunRouteSummarySheet render cleanly on 320x568 and 393x852', (tester) async {
      MusicBridgeService.setTestState(
        connected: const {'package_name': 'com.spotify.music', 'app_name': 'Spotify'},
        notificationAccess: true,
        track: const NowPlayingTrack(
          title: 'Long Running Anthem Track Title Testing Ellipsis',
          artist: 'Artist Name Featuring Someone',
          packageName: 'com.spotify.music',
          appName: 'Spotify',
          isPlaying: true,
          hasActiveSession: true,
        ),
      );
      await pumpDevice(tester, child: const RunningScreen(), size: seSize, textScale: 1.2);
      expect(tester.takeException(), isNull);

      await pumpDevice(
        tester,
        child: Scaffold(
          body: RunRouteSummarySheet(
            runSession: {
              'distance_km': 5.42,
              'duration_seconds': 1840,
              'pace_min_km': 5.65,
              'calories_kcal': 380,
              'mode': 'GPS Outdoor',
              'route_points': const [
                {'lat': 28.6139, 'lng': 77.2090},
                {'lat': 28.6160, 'lng': 77.2115},
              ],
            },
          ),
        ),
        size: seSize,
        textScale: 1.2,
      );
      expect(tester.takeException(), isNull);
      MusicBridgeService.resetForTest();
    });

    testWidgets('ExerciseCatalogScreen & ExerciseDetailSheet render cleanly on 320x568', (tester) async {
      await pumpDevice(tester, child: const ExerciseCatalogScreen(), size: seSize, textScale: 1.2);
      expect(tester.takeException(), isNull);

      await pumpDevice(
        tester,
        child: Scaffold(
          body: ExerciseDetailSheet(exercise: MasterExerciseCatalog.allExercises.first),
        ),
        size: seSize,
        textScale: 1.2,
        settle: false,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('HealthAnalyticsScreen (Strength + BMI cm/ft) renders cleanly on 320x568', (tester) async {
      await pumpDevice(tester, child: const HealthAnalyticsScreen(), size: seSize, textScale: 1.2);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('BODY & BMI'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Switch to ft unit as well
      final ftFinder = find.text('ft');
      if (ftFinder.evaluate().isNotEmpty) {
        await tester.ensureVisible(ftFinder.first);
        await tester.tap(ftFinder.first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('GymLoggerScreen, WorkoutProgramsScreen, ActiveWorkoutSessionScreen, AthleteProfileScreen', (tester) async {
      await pumpDevice(tester, child: const GymLoggerScreen(), size: seSize, textScale: 1.2);

      await pumpDevice(tester, child: const WorkoutProgramsScreen(), size: seSize, textScale: 1.2);

      await pumpDevice(
        tester,
        child: ActiveWorkoutSessionScreen(workoutDay: BundledPrograms.pushPullLegs.days.first),
        size: seSize,
        textScale: 1.2,
        settle: false,
      );
      await tester.pumpWidget(const SizedBox());

      await pumpDevice(tester, child: const AthleteProfileScreen(), size: seSize, textScale: 1.2);
    });

    testWidgets('All Bottom Sheets render cleanly on 320x568', (tester) async {
      await pumpDevice(tester, child: const Scaffold(body: StepGoalBottomSheet(currentGoal: 10000)), size: seSize, textScale: 1.2);

      await pumpDevice(tester, child: const Scaffold(body: WaterReminderBottomSheet(initialEnabled: true, initialIntervalHours: 2)), size: seSize, textScale: 1.2);

      await pumpDevice(tester, child: const Scaffold(body: StepHistoryBottomSheet()), size: seSize, textScale: 1.2);

      await pumpDevice(tester, child: const Scaffold(body: PlateCalculatorSheet()), size: seSize, textScale: 1.2);

      await pumpDevice(tester, child: const Scaffold(body: CustomWorkoutBuilderSheet()), size: seSize, textScale: 1.2);
    });
  });
}
