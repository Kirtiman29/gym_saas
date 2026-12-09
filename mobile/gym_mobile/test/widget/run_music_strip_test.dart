import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gym_mobile/core/database/hive_service.dart';
import 'package:gym_mobile/core/services/music_bridge_service.dart';
import 'package:gym_mobile/core/theme/app_theme.dart';
import 'package:gym_mobile/features/running/screens/running_screen.dart';
import 'package:gym_mobile/features/running/widgets/run_music_strip.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  late Directory tempDir;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('run_music_test_');
    await HiveService.init(subDir: tempDir.path);
  });

  setUp(() async {
    MusicBridgeService.resetForTest();
    await HiveService.clearPreferredMusicApp();
    await HiveService.setAutoPlayMusicOnRun(true);
  });

  tearDownAll(() async {
    MusicBridgeService.resetForTest();
    await HiveService.close();
  });

  group('RunMusicStrip & MusicBridgeService Tests', () {
    test('HiveService persists and clears preferred music app outside FakeAsync', () async {
      await HiveService.setPreferredMusicApp(
        packageName: 'com.heytap.music',
        appName: 'Music',
      );
      expect(HiveService.getPreferredMusicApp()?['package_name'], 'com.heytap.music');
      expect(HiveService.getPreferredMusicApp()?['app_name'], 'Music');
      await HiveService.clearPreferredMusicApp();
      expect(HiveService.getPreferredMusicApp(), isNull);
    });
    testWidgets('shows Connect prompt, discovers Phone Music Library + local players, and connects', (tester) async {
      MusicBridgeService.testInstalledAppsOverride = const [
        InstalledMusicApp(packageName: 'com.spotify.music', appName: 'Spotify'),
        InstalledMusicApp(packageName: 'com.heytap.music', appName: 'Music'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: RunMusicStrip(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Run Soundtrack'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);

      // Open companion sheet on Apps tab
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();

      expect(find.text('Run Music Companion'), findsOneWidget);
      expect(find.text('Phone Music Library'), findsOneWidget);
      expect(find.text('Spotify'), findsOneWidget);
      expect(find.text('Music'), findsOneWidget);

      // Connect local OEM Music app
      await tester.tap(find.text('Music'));
      await tester.pumpAndSettle();

      expect(MusicBridgeService.connectedApp.value?['package_name'], 'com.heytap.music');
      expect(find.text('Music Ready'), findsOneWidget);
    });

    testWidgets('displays local library songs & queue and plays selected local song in-app', (tester) async {
      final commands = <String>[];
      MusicBridgeService.testCommandOverride = (cmd) async {
        commands.add(cmd);
        return true;
      };
      MusicBridgeService.testLocalSongsOverride = const [
        MusicLibrarySong(id: '101', title: 'Till I Collapse', artist: 'Eminem', durationMs: 297000),
        MusicLibrarySong(id: '102', title: 'Lose Yourself', artist: 'Eminem', durationMs: 326000),
      ];
      MusicBridgeService.testQueueItemsOverride = const [
        MusicLibrarySong(id: '900', title: 'Eye of the Tiger', artist: 'Survivor'),
      ];
      MusicBridgeService.setTestState(
        connected: const {
          'package_name': MusicBridgeService.localLibraryPackage,
          'app_name': MusicBridgeService.localLibraryAppName,
        },
        notificationAccess: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: RunMusicStrip(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Library tab from strip
      await tester.tap(find.byKey(const Key('music_settings_button')));
      await tester.pumpAndSettle();

      expect(find.text('PHONE MUSIC LIBRARY'), findsOneWidget);
      expect(find.text('Till I Collapse'), findsOneWidget);
      expect(find.text('Lose Yourself'), findsOneWidget);
      expect(find.text('Eye of the Tiger'), findsOneWidget);

      // Tap a local song to play it right inside Ruvanta
      await tester.tap(find.text('Till I Collapse'));
      await tester.pumpAndSettle();

      expect(commands, ['playLocal:101']);
      expect(find.text('Till I Collapse'), findsOneWidget);
      expect(find.text('Eminem • Phone Music Library'), findsOneWidget);
    });

    testWidgets('displays live track metadata and dispatches play/pause/next/prev commands', (tester) async {
      final dispatched = <String>[];
      MusicBridgeService.testCommandOverride = (cmd) async {
        dispatched.add(cmd);
        return true;
      };
      MusicBridgeService.setTestState(
        connected: const {'package_name': 'com.spotify.music', 'app_name': 'Spotify'},
        notificationAccess: true,
        track: const NowPlayingTrack(
          title: 'Blinding Lights',
          artist: 'The Weeknd',
          packageName: 'com.spotify.music',
          appName: 'Spotify',
          isPlaying: true,
          hasActiveSession: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: RunMusicStrip(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Blinding Lights'), findsOneWidget);
      expect(find.text('The Weeknd • Spotify'), findsOneWidget);

      await tester.tap(find.byKey(const Key('music_prev_button')));
      await tester.tap(find.byKey(const Key('music_play_pause_button')));
      await tester.tap(find.byKey(const Key('music_next_button')));
      await tester.pump();

      expect(dispatched, ['previous', 'playPause', 'next']);
    });

    testWidgets('shows Open prompt when cold external app needs one-time wake', (tester) async {
      MusicBridgeService.setTestState(
        connected: const {'package_name': 'com.spotify.music', 'app_name': 'Spotify'},
        notificationAccess: false,
        track: const NowPlayingTrack(
          packageName: 'com.spotify.music',
          appName: 'Spotify',
          isPlaying: false,
          hasActiveSession: false,
          needsAppWake: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: RunMusicStrip(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('music_open_app_button')), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.textContaining('Start a song in Spotify once'), findsOneWidget);
    });

    testWidgets('RunningScreen renders RunMusicStrip cleanly on narrow 360px screen without overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      MusicBridgeService.setTestState(
        connected: const {'package_name': 'com.spotify.music', 'app_name': 'Spotify'},
        notificationAccess: false,
        track: const NowPlayingTrack(
          title: 'Very Long Workout Anthem Track Name That Must Ellipsize Cleanly',
          artist: 'Artist Name',
          packageName: 'com.spotify.music',
          appName: 'Spotify',
          isPlaying: false,
          hasActiveSession: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const RunningScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Run & Distance'), findsOneWidget);
      expect(find.byType(RunMusicStrip), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
