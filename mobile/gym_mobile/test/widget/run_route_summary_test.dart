import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/running/widgets/run_route_summary_sheet.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('RunRouteSummarySheet Widget Tests', () {
    testWidgets('renders route summary with GPS points and Start/Finish legend', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: RunRouteSummarySheet(
              runSession: {
                'id': 'run_1',
                'start_time': '2026-12-07T07:00:00.000',
                'mode': 'GPS Outdoor',
                'distance_km': 3.45,
                'duration_seconds': 1120,
                'pace_per_km': "5'24\"",
                'calories_kcal': 250,
                'route_points': [
                  {'lat': 28.6139, 'lng': 77.2090},
                  {'lat': 28.6150, 'lng': 77.2110},
                  {'lat': 28.6170, 'lng': 77.2130},
                ],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Run Route Summary'), findsOneWidget);
      expect(find.text('3.45'), findsOneWidget);
      expect(find.text('km'), findsOneWidget);
      expect(find.text("5'24\" /km"), findsOneWidget);
      expect(find.text('250 kcal'), findsOneWidget);
      expect(find.text('PACE SPLITS'), findsOneWidget);
      expect(find.text('Share Route'), findsOneWidget);
      expect(find.text('Run Again'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('3.45 km'), findsOneWidget);
      expect(find.text('Finish'), findsOneWidget);
    });

    testWidgets('renders Indoor / Treadmill placeholder when route_points is empty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: RunRouteSummarySheet(
              runSession: {
                'id': 'run_2',
                'start_time': '2026-12-07T08:00:00.000',
                'mode': 'Indoor Stride',
                'distance_km': 2.10,
                'duration_seconds': 750,
                'pace_per_km': "5'57\"",
                'calories_kcal': 150,
                'route_points': [],
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Indoor / Treadmill Session'), findsOneWidget);
      expect(find.text('2.10'), findsOneWidget);
      expect(find.text('km'), findsOneWidget);
    });

    testWidgets('animates distance from 0.00 to target and replays when Replay icon is tapped', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: RunRouteSummarySheet(
              runSession: {
                'id': 'run_3',
                'start_time': '2026-12-07T07:00:00.000',
                'mode': 'GPS Outdoor',
                'distance_km': 4.00,
                'duration_seconds': 1200,
                'pace_per_km': "5'00\"",
                'calories_kcal': 280,
                'route_points': [
                  {'lat': 28.6139, 'lng': 77.2090},
                  {'lat': 28.6159, 'lng': 77.2110},
                ],
              },
            ),
          ),
        ),
      );

      // Frame 0 starts at 0.00 km before advancing animation
      expect(find.text('0.00'), findsOneWidget);
      expect(find.text('0.00 km'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('4.00'), findsOneWidget);
      expect(find.text('4.00 km'), findsOneWidget);

      // Tap Replay button and verify animation restarts from 0.00 and settles at 4.00
      final replayButton = find.byIcon(LucideIcons.rotateCcw);
      expect(replayButton, findsOneWidget);
      await tester.tap(replayButton);
      await tester.pump();
      expect(find.text('0.00'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('4.00'), findsOneWidget);
      expect(find.text('4.00 km'), findsOneWidget);
    });

    test('interpolateRoute produces distance-weighted points from start to finish', () {
      const pts = [
        LatLng(28.6000, 77.2000),
        LatLng(28.6100, 77.2000),
        LatLng(28.6200, 77.2000),
      ];

      final atStart = RunRouteSummarySheet.interpolateRoute(pts, 0.0);
      expect(atStart.length, 1);
      expect(atStart.first.latitude, closeTo(28.6000, 1e-6));

      final atMid = RunRouteSummarySheet.interpolateRoute(pts, 0.5);
      expect(atMid.last.latitude, closeTo(28.6100, 1e-4));

      final atEnd = RunRouteSummarySheet.interpolateRoute(pts, 1.0);
      expect(atEnd.length, 3);
      expect(atEnd.last.latitude, closeTo(28.6200, 1e-6));
    });
  });
}
