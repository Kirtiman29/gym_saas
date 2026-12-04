import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/exercises/screens/exercise_catalog_screen.dart';
import 'package:gym_mobile/features/exercises/widgets/exercise_detail_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('ExerciseCatalogScreen & ExerciseDetailSheet Widget Tests', () {
    testWidgets('renders search bar, category chips, and master exercise catalog list', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ExerciseCatalogScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Header checks
      expect(find.text('Exercise Library'), findsOneWidget);
      expect(find.text('Master catalog with 3D biomechanics & activation cues.'), findsOneWidget);

      // Search bar
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Search 28+ exercises, muscles, cues...'), findsOneWidget);

      // Category chips
      expect(find.text('All Muscles'), findsOneWidget);
      expect(find.text('Chest'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Shoulders'), findsOneWidget);
      expect(find.text('Arms'), findsOneWidget);
      expect(find.text('Legs'), findsOneWidget);
      expect(find.text('Core'), findsOneWidget);

      // Default exercises present
      expect(find.text('Barbell Bench Press'), findsOneWidget);
      expect(find.text('Barbell Back Squat'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('filtering by muscle group updates list and displays only matching exercises', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ExerciseCatalogScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on 'Back' chip
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();

      // Back exercises should appear
      expect(find.text('Barbell Deadlift'), findsOneWidget);
      expect(find.text('Wide-Grip Lat Pulldown'), findsOneWidget);
      expect(find.text('Bent-Over Barbell Row'), findsOneWidget);

      // Chest exercise should no longer be present
      expect(find.text('Barbell Bench Press'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('searching by keyword filters exercises in real-time', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ExerciseCatalogScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Enter search query
      await tester.enterText(find.byType(TextField), 'Squat');
      await tester.pumpAndSettle();

      expect(find.text('Barbell Back Squat'), findsOneWidget);
      expect(find.text('Bulgarian Split Squat'), findsOneWidget);
      expect(find.text('Barbell Deadlift'), findsNothing);

      // Clear search
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();

      expect(find.text('Barbell Bench Press'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('tapping an exercise card opens ExerciseDetailSheet with setup steps and cues', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ExerciseCatalogScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on Barbell Bench Press card
      await tester.tap(find.text('Barbell Bench Press'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify sheet is open
      expect(find.byType(ExerciseDetailSheet), findsOneWidget);
      expect(find.text('MIND-MUSCLE ACTIVATION CUE'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ExerciseDetailSheet),
          matching: find.text('"Pull inner biceps across chest rather than just pushing upward."'),
        ),
        findsOneWidget,
      );
      expect(find.text('ANATOMICAL TARGETS'), findsOneWidget);
      expect(find.text('BIOMECHANICAL SETUP & EXECUTION'), findsOneWidget);
      expect(find.text('COMMON FORM MISTAKES TO AVOID'), findsOneWidget);
      expect(find.text('Launch Olympic Plate Calculator'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('renders cleanly on narrow 360px and 320px screens without any RenderFlex overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ExerciseCatalogScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Exercise Library'), findsOneWidget);

      // Test 320px compact viewport
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Exercise Library'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
