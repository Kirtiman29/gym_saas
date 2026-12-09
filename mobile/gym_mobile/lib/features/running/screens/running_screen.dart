import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pedometer/pedometer.dart';
import '../../../core/database/hive_service.dart';
import '../../../core/services/music_bridge_service.dart';
import '../../../core/services/pedometer_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_gold_button.dart';
import '../../../core/widgets/aurum_pill.dart';
import '../widgets/run_music_strip.dart';
import '../widgets/run_route_summary_sheet.dart';

enum _RunState { idle, running, paused }

/// Dedicated Outdoor GPS Running & Distance Tracker Screen
class RunningScreen extends StatefulWidget {
  const RunningScreen({super.key});

  @override
  State<RunningScreen> createState() => _RunningScreenState();
}

class _RunningScreenState extends State<RunningScreen> with WidgetsBindingObserver {
  _RunState _runState = _RunState.idle;

  Timer? _timer;
  StreamSubscription<Position>? _gpsSub;
  StreamSubscription<StepCount>? _stepSub;

  DateTime? _sessionStartTime;
  int _accumulatedMillis = 0;
  int _segmentStartedAtMillis = 0;
  int _elapsedSeconds = 0;
  double _distanceMeters = 0.0;
  int _runSteps = 0;
  int? _todayStepsAtRunStart;
  int? _lastRawSteps;
  Position? _lastPosition;
  final List<Map<String, double>> _routePoints = [];
  String _statusNote = 'Ready to track your run';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MusicBridgeService.initialize();
    _restoreActiveRunIfNeeded();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      if (_runState != _RunState.idle && !Platform.environment.containsKey('FLUTTER_TEST')) {
        _persistActiveSnapshot();
      }
      return;
    }

    if (state == AppLifecycleState.resumed) {
      MusicBridgeService.refreshState();
      if (_runState == _RunState.running) {
        _syncElapsedAndBackgroundTelemetry();
      }
    }
  }

  Future<void> _syncElapsedAndBackgroundTelemetry() async {
    await PedometerService.syncFromBackground();
    if (!mounted) return;
    setState(() {
      _elapsedSeconds = _currentElapsedSeconds;
      if (_todayStepsAtRunStart != null) {
        final todaySteps = (HiveService.getTodayMetrics()['steps'] as num?)?.toInt() ?? 0;
        final bgRunSteps = math.max(0, todaySteps - _todayStepsAtRunStart!);
        if (bgRunSteps > _runSteps) {
          _runSteps = bgRunSteps;
        }
      }
    });
    if (_runState == _RunState.running && (_timer == null || !_timer!.isActive)) {
      _startTimer();
    }
    if (_runState == _RunState.running && _gpsSub == null) {
      _startSensors();
    }
  }

  void _restoreActiveRunIfNeeded() {
    try {
      final snap = HiveService.getActiveRunSnapshot();
      if (snap == null) return;
      final stateStr = snap['state'] as String? ?? 'idle';
      if (stateStr != 'running' && stateStr != 'paused') return;

      _sessionStartTime = DateTime.tryParse(snap['session_start_time'] as String? ?? '') ?? DateTime.now();
      _accumulatedMillis = (snap['accumulated_ms'] as num?)?.toInt() ?? 0;
      _segmentStartedAtMillis = (snap['segment_started_ms'] as num?)?.toInt() ?? 0;
      _distanceMeters = (snap['distance_meters'] as num?)?.toDouble() ?? 0.0;
      _runSteps = (snap['run_steps'] as num?)?.toInt() ?? 0;
      _todayStepsAtRunStart = (snap['today_steps_baseline'] as num?)?.toInt();

      final rawPoints = snap['route_points'] as List<dynamic>? ?? const [];
      _routePoints
        ..clear()
        ..addAll(rawPoints.whereType<Map>().map((p) => <String, double>{
              'lat': (p['lat'] as num?)?.toDouble() ?? 0.0,
              'lng': (p['lng'] as num?)?.toDouble() ?? 0.0,
            }));

      _runState = stateStr == 'running' ? _RunState.running : _RunState.paused;
      _elapsedSeconds = _currentElapsedSeconds;
      _statusNote = _runState == _RunState.running
          ? 'GPS Active • Tracking outdoor distance'
          : 'Run paused';

      if (_runState == _RunState.running) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _runState == _RunState.running) {
            _startTimer();
            _startSensors();
          }
        });
      }
    } catch (e) {
      debugPrint('[RunningScreen] Restore active snapshot error: $e');
    }
  }

  Future<void> _persistActiveSnapshot() async {
    if (Platform.environment.containsKey('FLUTTER_TEST') || _runState == _RunState.idle) {
      return;
    }
    try {
      await HiveService.saveActiveRunSnapshot({
        'state': _runState == _RunState.running ? 'running' : 'paused',
        'session_start_time': (_sessionStartTime ?? DateTime.now()).toIso8601String(),
        'accumulated_ms': _accumulatedMillis,
        'segment_started_ms': _segmentStartedAtMillis,
        'distance_meters': _distanceMeters,
        'run_steps': _runSteps,
        'today_steps_baseline': _todayStepsAtRunStart,
        'route_points': List<Map<String, double>>.from(_routePoints),
      });
    } catch (e) {
      debugPrint('[RunningScreen] Persist active snapshot error: $e');
    }
  }

  int get _currentElapsedSeconds {
    var totalMs = _accumulatedMillis;
    if (_runState == _RunState.running && _segmentStartedAtMillis > 0) {
      totalMs += math.max(0, DateTime.now().millisecondsSinceEpoch - _segmentStartedAtMillis);
    }
    return totalMs ~/ 1000;
  }

  @override
  void dispose() {
    if (_runState != _RunState.idle && !Platform.environment.containsKey('FLUTTER_TEST')) {
      _persistActiveSnapshot();
    }
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _gpsSub?.cancel();
    _stepSub?.cancel();
    super.dispose();
  }

  double get _distanceKm => _distanceMeters / 1000.0;

  double get _userWeightKg {
    final profile = HiveService.getUserProfile();
    return (profile['weight_kg'] as num?)?.toDouble() ?? 70.0;
  }

  int get _estimatedCalories => (_userWeightKg * _distanceKm * 1.036).round();

  String get _formattedDuration {
    final h = _elapsedSeconds ~/ 3600;
    final m = (_elapsedSeconds % 3600) ~/ 60;
    final s = _elapsedSeconds % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String get _formattedPace {
    if (_distanceKm < 0.02 || _elapsedSeconds < 5) return "--'--\"";
    final secPerKm = (_elapsedSeconds / _distanceKm).round();
    final mins = secPerKm ~/ 60;
    final secs = secPerKm % 60;
    if (mins > 30) return "--'--\"";
    return "$mins'${secs.toString().padLeft(2, '0')}\"";
  }

  Future<void> _startRun() async {
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      final hasGps = await _ensureLocationPermission();
      if (!hasGps) {
        if (!mounted) return;
        setState(() {
          _statusNote = 'Location permission required for GPS run tracking';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enable Location / GPS permission to start a run')),
        );
        return;
      }
    }

    _sessionStartTime ??= DateTime.now();
    _todayStepsAtRunStart ??= (HiveService.getTodayMetrics()['steps'] as num?)?.toInt() ?? 0;
    _segmentStartedAtMillis = DateTime.now().millisecondsSinceEpoch;

    if (!mounted) return;
    setState(() {
      _runState = _RunState.running;
      _elapsedSeconds = _currentElapsedSeconds;
      _statusNote = 'GPS Active • Tracking outdoor distance';
    });

    await _persistActiveSnapshot();
    _startTimer();
    _startSensors();
    if (HiveService.isAutoPlayMusicOnRun()) {
      MusicBridgeService.playIfPaused();
    }
  }

  void _pauseRun() {
    if (_segmentStartedAtMillis > 0) {
      _accumulatedMillis += math.max(0, DateTime.now().millisecondsSinceEpoch - _segmentStartedAtMillis);
      _segmentStartedAtMillis = 0;
    }
    _timer?.cancel();
    _timer = null;
    _gpsSub?.cancel();
    _gpsSub = null;
    _stepSub?.cancel();
    _stepSub = null;
    _lastPosition = null;
    _lastRawSteps = null;
    if (HiveService.isAutoPlayMusicOnRun()) {
      MusicBridgeService.pauseIfPlaying();
    }
    setState(() {
      _runState = _RunState.paused;
      _elapsedSeconds = _currentElapsedSeconds;
      _statusNote = 'Run paused';
    });
    _persistActiveSnapshot();
  }

  Future<void> _finishAndSaveRun() async {
    if (_runState == _RunState.running && _segmentStartedAtMillis > 0) {
      _accumulatedMillis += math.max(0, DateTime.now().millisecondsSinceEpoch - _segmentStartedAtMillis);
      _segmentStartedAtMillis = 0;
    }
    _elapsedSeconds = _currentElapsedSeconds;
    _timer?.cancel();
    _timer = null;
    await _gpsSub?.cancel();
    _gpsSub = null;
    await _stepSub?.cancel();
    _stepSub = null;
    if (HiveService.isAutoPlayMusicOnRun()) {
      MusicBridgeService.pauseIfPlaying();
    }

    final durationSec = _elapsedSeconds;
    final distKm = double.parse(_distanceKm.toStringAsFixed(2));
    final kcal = _estimatedCalories;
    final pace = _formattedPace;
    final start = _sessionStartTime ?? DateTime.now();

    Map<String, dynamic>? savedRun;
    if (durationSec >= 3 || distKm > 0) {
      savedRun = {
        'id': 'run_${DateTime.now().millisecondsSinceEpoch}',
        'start_time': start.toIso8601String(),
        'end_time': DateTime.now().toIso8601String(),
        'mode': 'GPS Outdoor',
        'distance_km': distKm,
        'duration_seconds': durationSec,
        'pace_per_km': pace,
        'calories_kcal': kcal,
        'steps': _runSteps,
        'route_points': List<Map<String, double>>.from(_routePoints),
      };
      await HiveService.saveRunSession(savedRun);
    }

    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      await HiveService.clearActiveRunSnapshot();
    }

    if (!mounted) return;
    final savedMsg = savedRun != null
        ? 'Run saved: ${distKm.toStringAsFixed(2)} km in $_formattedDuration'
        : 'Run discarded (too short)';

    setState(() {
      _runState = _RunState.idle;
      _sessionStartTime = null;
      _accumulatedMillis = 0;
      _segmentStartedAtMillis = 0;
      _elapsedSeconds = 0;
      _distanceMeters = 0.0;
      _runSteps = 0;
      _todayStepsAtRunStart = null;
      _lastPosition = null;
      _lastRawSteps = null;
      _routePoints.clear();
      _statusNote = 'Ready to track your run';
    });

    if (savedRun != null) {
      _showRouteSummarySheet(savedRun);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(savedMsg)));
    }
  }

  void _showRouteSummarySheet(Map<String, dynamic> runSession) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (_) => RunRouteSummarySheet(runSession: runSession),
    );
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _runState == _RunState.running) {
        final realSeconds = _currentElapsedSeconds;
        if (realSeconds != _elapsedSeconds) {
          setState(() => _elapsedSeconds = realSeconds);
        }
      }
    });
  }

  LocationSettings _buildLocationSettings() {
    if (!kIsWeb && Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 3,
        intervalDuration: const Duration(seconds: 2),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Ruvanta Run Active',
          notificationText: 'Tracking GPS route, distance & pace in background',
          notificationChannelName: 'Ruvanta Run Tracker',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (!kIsWeb && (Platform.isIOS || Platform.isMacOS)) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.fitness,
        distanceFilter: 3,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 3,
    );
  }

  void _startSensors() {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;

    _gpsSub?.cancel();
    _stepSub?.cancel();

    _gpsSub = Geolocator.getPositionStream(
      locationSettings: _buildLocationSettings(),
    ).listen(
      (pos) {
        if (!mounted || _runState != _RunState.running) return;
        if (_lastPosition == null) {
          _routePoints.add({'lat': pos.latitude, 'lng': pos.longitude});
          _persistActiveSnapshot();
        } else {
          final delta = Geolocator.distanceBetween(
            _lastPosition!.latitude,
            _lastPosition!.longitude,
            pos.latitude,
            pos.longitude,
          );
          // Filter tiny GPS drift (< 1.5m) and unrealistic teleport spikes (> 80m)
          if (delta >= 1.5 && delta <= 80.0) {
            setState(() => _distanceMeters += delta);
            _routePoints.add({'lat': pos.latitude, 'lng': pos.longitude});
            _persistActiveSnapshot();
          }
        }
        _lastPosition = pos;
      },
      onError: (e) {
        debugPrint('[RunningScreen] GPS stream error: $e');
        if (mounted) {
          setState(() => _statusNote = 'GPS signal weak — keep moving outdoors');
        }
      },
    );

    // Listen to hardware pedometer to record running step count alongside GPS
    _stepSub = Pedometer.stepCountStream.listen(
      (event) {
        if (!mounted || _runState != _RunState.running) return;
        if (_lastRawSteps == null) {
          _lastRawSteps = event.steps;
          return;
        }
        final deltaSteps = event.steps - _lastRawSteps!;
        _lastRawSteps = event.steps;
        if (deltaSteps > 0 && deltaSteps < 200) {
          setState(() {
            _runSteps += deltaSteps;
          });
        }
      },
      onError: (_) {},
      cancelOnError: false,
    );
  }

  Future<bool> _ensureLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text('Run & Distance', style: AppTypography.headlineLg),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: AurumPill(
              label: 'GPS READY',
              style: PillStyle.emerald,
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: HiveService.runHistoryListenable,
        builder: (context, _, _) {
          final weekly = HiveService.getWeeklyRunSummary();
          final history = HiveService.getRunHistory();

          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            children: [
              // Live Distance & Pace HUD
              AurumCard(
                borderColor: _runState == _RunState.running
                    ? AppColors.emerald.withValues(alpha: 0.7)
                    : AppColors.cardBorder,
                backgroundColor: AppColors.card,
                child: Column(
                  children: [
                    Text(_statusNote, style: AppTypography.bodySm.copyWith(color: AppColors.gold)),
                    const SizedBox(height: 14),
                    Text(
                      _distanceKm.toStringAsFixed(2),
                      style: AppTypography.metricLg.copyWith(
                        fontSize: 52,
                        color: AppColors.textPrimary,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('KILOMETERS', style: AppTypography.labelSm.copyWith(letterSpacing: 1.8)),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: _RunMetricTile(
                            label: 'DURATION',
                            value: _formattedDuration,
                          ),
                        ),
                        Expanded(
                          child: _RunMetricTile(
                            label: 'AVG PACE',
                            value: '$_formattedPace /km',
                          ),
                        ),
                        Expanded(
                          child: _RunMetricTile(
                            label: 'CALORIES',
                            value: '$_estimatedCalories kcal',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    if (_runState == _RunState.idle)
                      AurumGoldButton(
                        label: 'Start Run',
                        icon: LucideIcons.play,
                        onPressed: _startRun,
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: _runState == _RunState.running ? _pauseRun : _startRun,
                                icon: Icon(
                                  _runState == _RunState.running
                                      ? LucideIcons.pause
                                      : LucideIcons.play,
                                  size: 16,
                                ),
                                label: Text(_runState == _RunState.running ? 'Pause' : 'Resume'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AurumGoldButton(
                              label: 'Finish & Save',
                              icon: LucideIcons.flag,
                              onPressed: _finishAndSaveRun,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Minimal Run Soundtrack / Music Control Strip
              const RunMusicStrip(),
              const SizedBox(height: 16),

              // Weekly Run Summary
              Row(
                children: [
                  Expanded(
                    child: _WeeklyStatCard(
                      label: '7D DISTANCE',
                      value: '${weekly['total_km']} km',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _WeeklyStatCard(
                      label: '7D RUNS',
                      value: '${weekly['total_runs']}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _WeeklyStatCard(
                      label: '7D BURN',
                      value: '${weekly['total_calories']} kcal',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Recent Runs History
              Text('RECENT RUNS', style: AppTypography.labelSm),
              const SizedBox(height: 10),
              if (history.isEmpty)
                AurumCard(
                  child: Row(
                    children: [
                      const Icon(LucideIcons.footprints, size: 20, color: AppColors.textMuted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'No runs logged yet. Tap "Start Run" to track your distance and pace.',
                          style: AppTypography.bodySm,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...history.take(10).map((run) {
                  final dist = ((run['distance_km'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(2);
                  final sec = (run['duration_seconds'] as num?)?.toInt() ?? 0;
                  final mins = sec ~/ 60;
                  final remSec = sec % 60;
                  final durStr = '${mins}m ${remSec.toString().padLeft(2, '0')}s';
                  final pace = run['pace_per_km'] as String? ?? "--'--\"";
                  final mode = run['mode'] as String? ?? 'GPS Outdoor';
                  final startDt = DateTime.tryParse(run['start_time'] as String? ?? '');
                  final dateStr =
                      startDt != null ? DateFormat('MMM d, h:mm a').format(startDt) : 'Recent';

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      onTap: () => _showRouteSummarySheet(run),
                      child: AurumCard(
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.cardHigh,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.borderGold),
                              ),
                              child: const Icon(LucideIcons.navigation, size: 18, color: AppColors.gold),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$dist km • $mode',
                                    style: AppTypography.bodyMd.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$dateStr • $durStr',
                                    style: AppTypography.bodySm.copyWith(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$pace /km',
                                  style: AppTypography.labelMd.copyWith(color: AppColors.gold),
                                ),
                                Text(
                                  'View Map',
                                  style: AppTypography.bodySm.copyWith(fontSize: 10, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

class _RunMetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _RunMetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: AppTypography.labelSm.copyWith(fontSize: 9)),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTypography.labelMd.copyWith(color: AppColors.textPrimary),
        ),
      ],
    );
  }
}

class _WeeklyStatCard extends StatelessWidget {
  final String label;
  final String value;

  const _WeeklyStatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return AurumCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        children: [
          Text(label, style: AppTypography.labelSm.copyWith(fontSize: 8.5)),
          const SizedBox(height: 6),
          Text(value, style: AppTypography.metricMd.copyWith(color: AppColors.gold, fontSize: 16)),
        ],
      ),
    );
  }
}
