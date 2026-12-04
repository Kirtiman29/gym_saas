import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import '../database/hive_service.dart';
import 'background_step_service.dart';
import 'step_cadence_filter.dart';

/// Hardware Sensor Event-Driven Step Tracking Service
/// Adheres strictly to ARCHITECTURE_RULES_100K.md:
/// - Rule 1: 0 Cloud traffic (persists to local Hive only)
/// - Rule 2: Zero battery drain (event-driven hardware listener + low-overhead foreground service)
/// - Rule 4: Zero memory leaks (stream subscription cancellation)
/// - Rule 5: Daily aggregated rollup with persistent Hive baseline & Anti-Shake Cadence Filter
class PedometerService {
  PedometerService._();

  static StreamSubscription<StepCount>? _stepCountSubscription;
  static String _lastRecordedDate = '';
  static bool _isSensorAvailable = true;
  static StepCadenceFilter? _cadenceFilter;
  static Timer? _hydrationReminderTimer;

  /// Reactive status of the device step sensor for UI banners & diagnostics:
  /// 'initializing' | 'active' | 'sensor_unavailable' | 'permission_denied' | 'error'
  static final ValueNotifier<String> sensorStatus = ValueNotifier<String>('initializing');

  static bool get isSensorAvailable => _isSensorAvailable;

  /// Returns the singleton anti-shake filter calibrated for Android hardware batching
  static StepCadenceFilter get cadenceFilter {
    return _cadenceFilter ??= StepCadenceFilter(
      kThreshold: 4,
      maxCadenceHz: 4.5,
      timeoutDuration: const Duration(milliseconds: 6000),
      batchThreshold: 3,
      onStepsConfirmed: _onStepsConfirmed,
      onStepsDiscarded: _onStepsDiscarded,
    );
  }

  /// Callback when noise / false hand shakes are filtered out
  static void _onStepsDiscarded(int discardedSteps) {
    debugPrint('[PedometerService] Filter discarded $discardedSteps false hand/gesture steps');
    HiveService.incrementTodayBaseline(discardedSteps);
  }

  /// Callback when gait is verified and steps are confirmed
  static void _onStepsConfirmed(int confirmedCount) {
    final currentMetrics = HiveService.getTodayMetrics();
    final savedSteps = (currentMetrics['steps'] as num?)?.toInt() ?? 0;
    final newCalculatedSteps = savedSteps + confirmedCount;
    _commitSteps(newCalculatedSteps);
  }

  /// Requests runtime permissions on Android 10+ / iOS and starts listening
  static Future<bool> initialize() async {
    _lastRecordedDate = HiveService.todayKey;

    // Skip hardware sensor in automated test environment to avoid headless test timeout
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      _isSensorAvailable = false;
      sensorStatus.value = 'test_environment';
      return false;
    }

    if (_stepCountSubscription != null) {
      return true; // Already actively listening
    }

    try {
      // 1. Initialize Foreground Task configuration
      BackgroundStepService.initialize();

      // 2. Request Notification Permission (Android 13+ runtime dialog)
      try {
        final notifStatus = await Permission.notification.status;
        if (!notifStatus.isGranted) {
          await Permission.notification.request();
        }
      } catch (e) {
        debugPrint('[PedometerService] Notification permission check error: $e');
      }

      // 3. Request Physical Activity Recognition (Android 10+ hardware step sensor)
      try {
        final actStatus = await Permission.activityRecognition.status;
        if (!actStatus.isGranted) {
          final actResult = await Permission.activityRecognition.request();
          if (!actResult.isGranted) {
            debugPrint('[PedometerService] Activity Recognition permission denied: $actResult');
            _isSensorAvailable = false;
            sensorStatus.value = 'permission_denied';
            return false;
          }
        }
      } catch (e) {
        debugPrint('[PedometerService] Activity permission check error: $e');
      }

      // 4. Request Battery Optimization Exemption & Foreground Task sync
      await BackgroundStepService.requestPermissions();

      // 4. Start foreground service with initial today metrics (fail-safe)
      try {
        final todayMetrics = HiveService.getTodayMetrics();
        final initialSteps = (todayMetrics['steps'] as num?)?.toInt() ?? 0;
        final initialKm = (todayMetrics['distance_km'] as num?)?.toDouble() ?? 0.0;
        final initialKcal = (todayMetrics['calories_kcal'] as num?)?.toInt() ?? 0;
        await BackgroundStepService.startService(
          steps: initialSteps,
          km: initialKm,
          kcal: initialKcal,
        );
      } catch (e) {
        debugPrint('[PedometerService] Background service start error (non-fatal): $e');
      }

      // 5. Connect passive hardware step stream
      _stepCountSubscription?.cancel();
      _stepCountSubscription = Pedometer.stepCountStream.listen(
        _onStepCount,
        onError: _onStepCountError,
        cancelOnError: false,
      );

      // 6. Start smart hydration reminder loop
      _startHydrationReminderLoop();

      _isSensorAvailable = true;
      sensorStatus.value = 'active';
      return true;
    } catch (e) {
      debugPrint('[PedometerService] Sensor init error: $e');
      _isSensorAvailable = false;
      sensorStatus.value = 'error';
      return false;
    }
  }

  /// Processes hardware step counter events through Anti-Shake Cadence Filter
  /// Note: The hardware sensor returns cumulative steps since device boot.
  static void _onStepCount(StepCount event) {
    final today = HiveService.todayKey;
    final currentMetrics = HiveService.getTodayMetrics();
    final savedSteps = (currentMetrics['steps'] as num?)?.toInt() ?? 0;
    int baseline = HiveService.getTodayBaselineBootSteps();

    // Reset baseline if a new day has rolled over
    if (_lastRecordedDate != today) {
      _lastRecordedDate = today;
      baseline = event.steps;
      HiveService.setTodayBaselineBootSteps(baseline);
      _cadenceFilter?.reset();
    }

    // Initialize baseline on first event of the day
    if (baseline == -1) {
      baseline = event.steps - savedSteps;
      if (baseline < 0) baseline = event.steps;
      HiveService.setTodayBaselineBootSteps(baseline);
    }

    // Detect device reboot (event steps dropped below baseline)
    if (event.steps < baseline) {
      baseline = event.steps;
      HiveService.setTodayBaselineBootSteps(baseline);
      _cadenceFilter?.reset();
    }

    // Catch-up sync: If steps were accumulated while app was in background or closed
    final hardwareRecordedSteps = event.steps - baseline;
    if (hardwareRecordedSteps > savedSteps) {
      final catchUpDelta = hardwareRecordedSteps - savedSteps;
      if (catchUpDelta > 0 && catchUpDelta < 100000) {
        _commitSteps(hardwareRecordedSteps);
      }
    }

    // Mark sensor as active and receiving events
    if (sensorStatus.value != 'active') {
      sensorStatus.value = 'active';
      _isSensorAvailable = true;
    }

    // Pass through Anti-Shake Cadence Filter to reject brief hand movements and violent shaking
    cadenceFilter.processHardwareStepEvent(event.steps, event.timeStamp);
  }

  /// Commits confirmed steps to Hive and updates active notifications
  static void _commitSteps(int calculatedSteps) {
    HiveService.updateTodaySteps(calculatedSteps);

    final distanceKm = double.parse((calculatedSteps * 0.00075).toStringAsFixed(2));
    final calories = (calculatedSteps * 0.043).round();
    final goal = HiveService.getStepGoal();
    final isGoalMet = calculatedSteps >= goal;

    // Milestone 1: Celebratory notification on goal completion
    if (isGoalMet && !HiveService.isGoalNotifiedToday()) {
      HiveService.setGoalNotifiedToday(true);
      BackgroundStepService.notifyGoalReached(goal);
    } else if (isGoalMet) {
      // Keep celebratory victory badge active in notification drawer
      BackgroundStepService.updateNotification(
        steps: calculatedSteps,
        km: distanceKm,
        kcal: calories,
        isGoalAchieved: true,
        goal: goal,
      );
    } else {
      // Milestone 2: Periodic reminder check (every 3 hours during active day: 9 AM - 9 PM)
      final now = DateTime.now();
      final lastReminder = HiveService.getLastReminderMillis();
      final nowMillis = now.millisecondsSinceEpoch;
      const threeHours = 3 * 60 * 60 * 1000;

      if (now.hour >= 9 && now.hour <= 21 && (nowMillis - lastReminder > threeHours)) {
        HiveService.setLastReminderMillis(nowMillis);
        final remaining = goal - calculatedSteps;
        BackgroundStepService.notifyStepReminder(
          remainingSteps: remaining,
          goal: goal,
          currentSteps: calculatedSteps,
        );
      } else {
        BackgroundStepService.updateNotification(
          steps: calculatedSteps,
          km: distanceKm,
          kcal: calories,
          isGoalAchieved: false,
          goal: goal,
        );
      }
    }
  }

  static void _onStepCountError(dynamic error) {
    debugPrint('[PedometerService] Hardware sensor error: $error');
    _isSensorAvailable = false;
    final errStr = error.toString().toLowerCase();
    if (errStr.contains('not available') || errStr.contains('1')) {
      sensorStatus.value = 'sensor_unavailable';
    } else if (errStr.contains('permission') || errStr.contains('denied')) {
      sensorStatus.value = 'permission_denied';
    } else {
      sensorStatus.value = 'error';
    }
  }

  /// Manual step increment (useful for desktop, testing, or simulator)
  static Future<void> addSimulatedSteps(int count) async {
    final current = HiveService.getTodayMetrics();
    final currentSteps = (current['steps'] as num?)?.toInt() ?? 0;
    final newSteps = currentSteps + count;
    await HiveService.updateTodaySteps(newSteps);

    final distanceKm = double.parse((newSteps * 0.00075).toStringAsFixed(2));
    final calories = (newSteps * 0.043).round();
    final goal = HiveService.getStepGoal();

    final isGoalMet = newSteps >= goal;

    if (isGoalMet && !HiveService.isGoalNotifiedToday()) {
      await HiveService.setGoalNotifiedToday(true);
      await BackgroundStepService.notifyGoalReached(goal);
    } else {
      await BackgroundStepService.updateNotification(
        steps: newSteps,
        km: distanceKm,
        kcal: calories,
        isGoalAchieved: isGoalMet,
        goal: goal,
      );
    }
  }

  /// Starts periodic 5-minute hydration reminder monitoring loop
  static void _startHydrationReminderLoop() {
    _hydrationReminderTimer?.cancel();
    _hydrationReminderTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      checkHydrationReminder();
    });
    // Trigger an initial evaluation
    checkHydrationReminder();
  }

  /// Evaluates smart rules and delivers a gentle hydration reminder if user hasn't drank water
  static Future<bool> checkHydrationReminder([DateTime? testNow]) async {
    final now = testNow ?? DateTime.now();

    // 1. Is water reminder enabled by athlete?
    if (!HiveService.isWaterReminderEnabled()) return false;

    // 2. Night protection: strictly between 8:00 AM and 10:00 PM (22:00)
    if (now.hour < 8 || now.hour >= 22) return false;

    final metrics = HiveService.getTodayMetrics();
    final currentWater = (metrics['water_ml'] as num?)?.toInt() ?? 0;
    final waterGoal = HiveService.getWaterGoal();

    // 3. Goal already achieved? Do not nag the athlete!
    if (currentWater >= waterGoal) return false;

    final intervalHours = HiveService.getWaterReminderIntervalHours();
    final intervalMillis = intervalHours * 60 * 60 * 1000;
    final lastDrink = HiveService.getLastWaterDrinkMillis();
    final lastReminder = HiveService.getLastWaterReminderMillis();

    // Base interval comparison against the most recent activity (drink or reminder)
    final lastActivity = lastDrink > lastReminder ? lastDrink : lastReminder;

    if (lastActivity > 0 && (now.millisecondsSinceEpoch - lastActivity < intervalMillis)) {
      return false; // User drank water or got a reminder recently!
    }

    // 4. Threshold met: fire notification and persist reminder timestamp
    final remainingMl = (waterGoal - currentWater).clamp(0, 15000);
    await HiveService.setLastWaterReminderMillis(now.millisecondsSinceEpoch);
    await BackgroundStepService.notifyWaterReminder(
      remainingMl: remainingMl,
      goalMl: waterGoal,
      currentMl: currentWater,
    );
    return true;
  }

  /// Mandatory lifecycle disposal to prevent memory leaks (Rule 4)
  static void dispose() {
    _stepCountSubscription?.cancel();
    _stepCountSubscription = null;
    _cadenceFilter?.dispose();
    _cadenceFilter = null;
    _hydrationReminderTimer?.cancel();
    _hydrationReminderTimer = null;
  }
}
