import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../database/hive_service.dart';

/// Represents an installed music/audio app discovered on the user's phone.
class InstalledMusicApp {
  final String packageName;
  final String appName;
  final Uint8List? iconBytes;

  const InstalledMusicApp({
    required this.packageName,
    required this.appName,
    this.iconBytes,
  });

  factory InstalledMusicApp.fromMap(Map<dynamic, dynamic> map) {
    final rawIcon = map['icon'];
    return InstalledMusicApp(
      packageName: map['packageName'] as String? ?? '',
      appName: map['appName'] as String? ?? 'Music App',
      iconBytes: rawIcon is Uint8List ? rawIcon : null,
    );
  }
}

/// Represents a song in the phone's local audio library or an external app's Up Next queue.
class MusicLibrarySong {
  final String id;
  final String title;
  final String artist;
  final int durationMs;

  const MusicLibrarySong({
    required this.id,
    required this.title,
    required this.artist,
    this.durationMs = 0,
  });

  factory MusicLibrarySong.fromMap(Map<dynamic, dynamic> map) {
    return MusicLibrarySong(
      id: map['id']?.toString() ?? '',
      title: map['title'] as String? ?? 'Unknown Track',
      artist: map['artist'] as String? ?? '',
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
    );
  }

  String get formattedDuration {
    if (durationMs <= 0) return '';
    final totalSec = durationMs ~/ 1000;
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }
}

/// Represents the current system MediaSession / active audio track snapshot.
class NowPlayingTrack {
  final String? title;
  final String? artist;
  final String? packageName;
  final String? appName;
  final bool isPlaying;
  final bool hasActiveSession;
  final bool needsAppWake;
  final Uint8List? albumArtBytes;

  const NowPlayingTrack({
    this.title,
    this.artist,
    this.packageName,
    this.appName,
    this.isPlaying = false,
    this.hasActiveSession = false,
    this.needsAppWake = false,
    this.albumArtBytes,
  });

  factory NowPlayingTrack.fromMap(Map<dynamic, dynamic> map) {
    final rawArt = map['albumArt'];
    return NowPlayingTrack(
      title: map['title'] as String?,
      artist: map['artist'] as String?,
      packageName: map['packageName'] as String?,
      appName: map['appName'] as String?,
      isPlaying: (map['isPlaying'] as bool?) ?? false,
      hasActiveSession: (map['hasSession'] as bool?) ?? false,
      needsAppWake: (map['needsAppWake'] as bool?) ?? false,
      albumArtBytes: rawArt is Uint8List ? rawArt : null,
    );
  }
}

/// Bridges OnyxFit's RunningScreen with both:
/// 1. Built-in Phone Music Library (`MediaStore` + in-app `MediaPlayer`)
/// 2. Installed external music apps (Local OEM players, Spotify, YT Music, etc.)
///    controlled in the background via `MediaSessionManager` / `AudioManager` media keys.
class MusicBridgeService {
  MusicBridgeService._();

  static const String localLibraryPackage = 'onyxfit.local';
  static const String localLibraryAppName = 'Phone Music Library';

  static const MethodChannel _methodChannel = MethodChannel('com.gymsaas.gymmobile/music');
  static const EventChannel _eventChannel = EventChannel('com.gymsaas.gymmobile/music_events');

  static final ValueNotifier<NowPlayingTrack?> nowPlaying = ValueNotifier<NowPlayingTrack?>(null);
  static final ValueNotifier<bool> hasNotificationAccess = ValueNotifier<bool>(false);
  static final ValueNotifier<Map<String, String>?> connectedApp = ValueNotifier<Map<String, String>?>(null);

  static StreamSubscription<dynamic>? _eventSub;
  static bool _isInitialized = false;

  @visibleForTesting
  static List<InstalledMusicApp>? testInstalledAppsOverride;

  @visibleForTesting
  static List<MusicLibrarySong>? testLocalSongsOverride;

  @visibleForTesting
  static List<MusicLibrarySong>? testQueueItemsOverride;

  @visibleForTesting
  static Future<bool> Function(String command)? testCommandOverride;

  static bool get isPlatformSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.environment.containsKey('FLUTTER_TEST'));

  static bool get _isSupportedAndroid =>
      !kIsWeb && Platform.isAndroid && !Platform.environment.containsKey('FLUTTER_TEST');

  /// Initializes native media event listening and loads persisted preferred app
  static Future<void> initialize() async {
    connectedApp.value = HiveService.getPreferredMusicApp();

    if (_isInitialized || !_isSupportedAndroid) {
      return;
    }

    _isInitialized = true;
    try {
      final preferredPkg = connectedApp.value?['package_name'];
      if (preferredPkg != null) {
        await _methodChannel.invokeMethod<bool>('setPreferredPackage', {
          'packageName': preferredPkg,
        });
      }

      _eventSub?.cancel();
      _eventSub = _eventChannel.receiveBroadcastStream().listen(
        (dynamic event) {
          if (event is Map) {
            nowPlaying.value = NowPlayingTrack.fromMap(event);
          }
        },
        onError: (Object e) {
          debugPrint('[MusicBridgeService] Event stream error: $e');
        },
      );

      await refreshState();
    } catch (e) {
      debugPrint('[MusicBridgeService] Init error: $e');
    }
  }

  /// Refreshes notification access permission status and current playback snapshot
  static Future<void> refreshState() async {
    final saved = HiveService.getPreferredMusicApp();
    if (saved != null) {
      connectedApp.value = saved;
    } else if (_isSupportedAndroid) {
      connectedApp.value = null;
    }
    if (!_isSupportedAndroid) return;

    try {
      final granted = await _methodChannel.invokeMethod<bool>('isNotificationAccessGranted') ?? false;
      hasNotificationAccess.value = granted;

      final state = await _methodChannel.invokeMapMethod<dynamic, dynamic>('getCurrentState', {
        'preferredPackage': connectedApp.value?['package_name'],
      });
      if (state != null) {
        nowPlaying.value = NowPlayingTrack.fromMap(state);
      }
    } catch (e) {
      debugPrint('[MusicBridgeService] Refresh state error: $e');
    }
  }

  /// Lists all installed music apps discovered on the Android device
  static Future<List<InstalledMusicApp>> getInstalledMusicApps() async {
    if (testInstalledAppsOverride != null) {
      return testInstalledAppsOverride!;
    }
    if (!_isSupportedAndroid) return const [];

    try {
      final raw = await _methodChannel.invokeListMethod<dynamic>('getInstalledMusicApps');
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(InstalledMusicApp.fromMap)
          .where((a) => a.packageName.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[MusicBridgeService] Query music apps error: $e');
      return const [];
    }
  }

  /// Requests audio/storage permission to browse local phone songs
  static Future<bool> ensureAudioLibraryPermission() async {
    if (testLocalSongsOverride != null) return true;
    if (!_isSupportedAndroid) return false;

    try {
      final audioStatus = await Permission.audio.status;
      if (audioStatus.isGranted) return true;
      final audioReq = await Permission.audio.request();
      if (audioReq.isGranted) return true;

      // Fallback for Android 12 (API 32) and below
      final storageStatus = await Permission.storage.status;
      if (storageStatus.isGranted) return true;
      final storageReq = await Permission.storage.request();
      return storageReq.isGranted;
    } catch (e) {
      debugPrint('[MusicBridgeService] Audio permission error: $e');
      return false;
    }
  }

  /// Checks whether audio library permission is currently granted without prompting
  static Future<bool> hasAudioLibraryPermission() async {
    if (testLocalSongsOverride != null) return true;
    if (!_isSupportedAndroid) return false;
    try {
      if (await Permission.audio.isGranted) return true;
      return await Permission.storage.isGranted;
    } catch (_) {
      return false;
    }
  }

  /// Scans local MP3/audio files on the device via Android MediaStore
  static Future<List<MusicLibrarySong>> getLocalSongs() async {
    if (testLocalSongsOverride != null) {
      return testLocalSongsOverride!;
    }
    if (!_isSupportedAndroid) return const [];

    try {
      final raw = await _methodChannel.invokeListMethod<dynamic>('getLocalSongs');
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(MusicLibrarySong.fromMap)
          .where((s) => s.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[MusicBridgeService] Query local songs error: $e');
      return const [];
    }
  }

  /// Plays a local phone audio file directly inside OnyxFit without leaving the app
  static Future<bool> playLocalSong(MusicLibrarySong song) async {
    connectedApp.value = const {
      'package_name': localLibraryPackage,
      'app_name': localLibraryAppName,
    };
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      await HiveService.setPreferredMusicApp(
        packageName: localLibraryPackage,
        appName: localLibraryAppName,
      );
    }

    if (testCommandOverride != null) {
      nowPlaying.value = NowPlayingTrack(
        title: song.title,
        artist: song.artist,
        packageName: localLibraryPackage,
        appName: localLibraryAppName,
        isPlaying: true,
        hasActiveSession: true,
      );
      return testCommandOverride!('playLocal:${song.id}');
    }

    if (!_isSupportedAndroid) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('playLocalSong', {
            'songId': song.id,
            'preferredPackage': localLibraryPackage,
          }) ??
          false;
      await refreshState();
      return ok;
    } catch (e) {
      debugPrint('[MusicBridgeService] Play local song error: $e');
      return false;
    }
  }

  /// Returns Up Next / Queue items exposed by the currently connected MediaSession
  static Future<List<MusicLibrarySong>> getQueueItems() async {
    if (testQueueItemsOverride != null) {
      return testQueueItemsOverride!;
    }
    if (!_isSupportedAndroid) return const [];

    try {
      final raw = await _methodChannel.invokeListMethod<dynamic>('getQueueItems', {
        'preferredPackage': connectedApp.value?['package_name'],
      });
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(MusicLibrarySong.fromMap)
          .where((s) => s.id.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('[MusicBridgeService] Query queue error: $e');
      return const [];
    }
  }

  /// Jumps directly to a queued track inside the connected external player
  static Future<bool> skipToQueueItem(String queueId) async {
    if (testCommandOverride != null) {
      return testCommandOverride!('skipToQueue:$queueId');
    }
    if (!_isSupportedAndroid) return false;
    try {
      final ok = await _methodChannel.invokeMethod<bool>('skipToQueueItem', {
            'queueId': queueId,
            'preferredPackage': connectedApp.value?['package_name'],
          }) ??
          false;
      Future<void>.delayed(const Duration(milliseconds: 250), refreshState);
      return ok;
    } catch (e) {
      debugPrint('[MusicBridgeService] Skip queue item error: $e');
      return false;
    }
  }

  /// Connects and persists the chosen music app without forcing it into the foreground
  static Future<void> connectApp(InstalledMusicApp app, {bool launchApp = false}) async {
    connectedApp.value = {
      'package_name': app.packageName,
      'app_name': app.appName,
    };
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      await HiveService.setPreferredMusicApp(
        packageName: app.packageName,
        appName: app.appName,
      );
    }

    if (!_isSupportedAndroid) return;
    try {
      await _methodChannel.invokeMethod<bool>('setPreferredPackage', {
        'packageName': app.packageName,
      });
      if (launchApp && app.packageName != localLibraryPackage) {
        await openMusicApp(app.packageName);
      } else {
        await refreshState();
      }
    } catch (e) {
      debugPrint('[MusicBridgeService] Connect app error: $e');
    }
  }

  /// Disconnects the preferred music app
  static Future<void> disconnectApp() async {
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      await HiveService.clearPreferredMusicApp();
    }
    connectedApp.value = null;
    if (!_isSupportedAndroid) return;
    try {
      await _methodChannel.invokeMethod<bool>('setPreferredPackage', {'packageName': null});
      await refreshState();
    } catch (e) {
      debugPrint('[MusicBridgeService] Disconnect app error: $e');
    }
  }

  /// Opens Android Notification Listener Settings for live track metadata permission
  static Future<void> openNotificationAccessSettings() async {
    if (!_isSupportedAndroid) return;
    try {
      await _methodChannel.invokeMethod<bool>('openNotificationAccessSettings');
    } catch (e) {
      debugPrint('[MusicBridgeService] Open settings error: $e');
    }
  }

  /// Launches the given music app on the phone (only on explicit user tap)
  static Future<bool> openMusicApp(String packageName) async {
    if (!_isSupportedAndroid || packageName == localLibraryPackage) return false;
    try {
      return await _methodChannel.invokeMethod<bool>('openMusicApp', {
            'packageName': packageName,
          }) ??
          false;
    } catch (e) {
      debugPrint('[MusicBridgeService] Open app error: $e');
      return false;
    }
  }

  static Future<bool> play() => _sendCommand('play');
  static Future<bool> pause() => _sendCommand('pause');
  static Future<bool> playPause() => _sendCommand('playPause');
  static Future<bool> next() => _sendCommand('next');
  static Future<bool> previous() => _sendCommand('previous');

  /// Auto-starts connected music when user taps Start Run (if not already playing)
  static Future<void> playIfPaused() async {
    if (connectedApp.value == null && nowPlaying.value?.hasActiveSession != true) return;
    if (nowPlaying.value?.isPlaying == true) return;
    await play();
  }

  /// Auto-pauses music when user pauses or finishes a run (if currently playing)
  static Future<void> pauseIfPlaying() async {
    if (nowPlaying.value?.isPlaying == true) {
      await pause();
    }
  }

  static Future<bool> _sendCommand(String command) async {
    if (testCommandOverride != null) {
      return testCommandOverride!(command);
    }
    if (!_isSupportedAndroid) return false;

    try {
      final result = await _methodChannel.invokeMethod<bool>(command, {
        'preferredPackage': connectedApp.value?['package_name'],
      });
      Future<void>.delayed(const Duration(milliseconds: 250), refreshState);
      return result ?? false;
    } catch (e) {
      debugPrint('[MusicBridgeService] Command $command error: $e');
      return false;
    }
  }

  @visibleForTesting
  static void setTestState({
    NowPlayingTrack? track,
    bool? notificationAccess,
    Map<String, String>? connected,
  }) {
    nowPlaying.value = track;
    if (notificationAccess != null) {
      hasNotificationAccess.value = notificationAccess;
    }
    connectedApp.value = connected;
  }

  @visibleForTesting
  static void resetForTest() {
    nowPlaying.value = null;
    hasNotificationAccess.value = false;
    connectedApp.value = null;
    testInstalledAppsOverride = null;
    testLocalSongsOverride = null;
    testQueueItemsOverride = null;
    testCommandOverride = null;
  }

  /// Disposes native event stream subscription cleanly (Rule 4)
  static void dispose() {
    _eventSub?.cancel();
    _eventSub = null;
    _isInitialized = false;
  }
}
