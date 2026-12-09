import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import '../database/hive_service.dart';
import 'background_step_service.dart';
import 'step_cadence_filter.dart';
import 'step_day_resolver.dart';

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
  static String _activeDate = '';
  static bool _isSensorAvailable = true;
  static StepCadenceFilter? _cadenceFilter;
  static Timer? _hydrationReminderTimer;
  static Future<void> _eventChain = Future<void>.value();
  static bool _taskCallbackRegistered = false;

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
    final targetDate = _activeDate.isNotEmpty ? _activeDate : HiveService.todayKey;
    debugPrint('[PedometerService] Filter discarded $discardedSteps false hand/gesture steps');
    HiveService.incrementBaselineForDate(targetDate, discardedSteps);
  }

  /// Callback when gait is verified and steps are confirmed
  static void _onStepsConfirmed(int confirmedCount) {
    final targetDate = _activeDate.isNotEmpty ? _activeDate : HiveService.todayKey;
    final currentMetrics = HiveService.getOrCreateMetricsForDateKey(targetDate);
    final savedSteps = (currentMetrics['steps'] as num?)?.toInt() ?? 0;
    final newCalculatedSteps = savedSteps + confirmedCount;
    _commitStepsForDate(targetDate, newCalculatedSteps);
  }

  /// Requests runtime permissions on Android 10+ / iOS and starts listening
  static Future<bool> initialize() async {
    _lastRecordedDate = HiveService.todayKey;
    _activeDate = _lastRecordedDate;

    // Skip hardware sensor in automated test environment to avoid headless test timeout
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      _isSensorAvailable = false;
      sensorStatus.value = 'test_environment';
      return false;
    }

    if (_stepCountSubscription != null) {
      await syncFromBackground();
      return true; // Already actively listening
    }

    try {
      // 1. Initialize Foreground Task configuration & IPC callback
      BackgroundStepService.initialize();
      _registerTaskDataCallback();

      // 2. Reconcile any steps/midnight rollover captured by background StepTaskHandler while UI was closed
      await syncFromBackground();

      // 2b. Auto-heal any corrupted raw boot-counter leak (e.g. > 80k steps from baseline 0)
      await healCorruptedTodaySteps();

      // 3. Request Notification Permission (Android 13+ runtime dialog)
      try {
        final notifStatus = await Permission.notification.status;
        if (!notifStatus.isGranted) {
          await Permission.notification.request();
        }
      } catch (e) {
        debugPrint('[PedometerService] Notification permission check error: $e');
      }

      // 4. Request Physical Activity Recognition (Android 10+ hardware step sensor)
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

      // 5. Request Notification & Battery Optimization Exemption (prompt once if not yet granted)
      final pedState = HiveService.getPedometerState();
      final alreadyPromptedBattery = (pedState['battery_opt_prompted'] as bool?) ?? false;
      final prompted = await BackgroundStepService.requestPermissions(
        requestBatteryOptimization: !alreadyPromptedBattery,
      );
      if (prompted) {
        await HiveService.setBatteryOptPrompted(true);
      }

      // 6. Push latest Hive state to shared prefs before starting/updating foreground service
      await _pushStateToBackground();

      // 7. Start foreground service with initial today metrics (fail-safe)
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

      // 8. Connect passive hardware step stream
      await _stepCountSubscription?.cancel();
      _stepCountSubscription = Pedometer.stepCountStream.listen(
        _onStepCount,
        onError: _onStepCountError,
        cancelOnError: false,
      );

      // 9. Start smart hydration reminder loop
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

  static void _registerTaskDataCallback() {
    if (_taskCallbackRegistered || Platform.environment.containsKey('FLUTTER_TEST')) return;
    BackgroundStepService.addTaskDataCallback(_onTaskData);
    _taskCallbackRegistered = true;
  }

  static void _onTaskData(Object data) {
    if (data is Map) {
      final type = data['type'];
      if (type == 'midnight_rollover' || type == 'step_update') {
        syncFromBackground();
      }
    }
  }

  /// Syncs foreground state into SharedPreferences before the app moves to background
  static Future<void> onAppPaused() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    await _pushStateToBackground();
  }

  /// Reconciles background-tracked steps and midnight rollovers when app resumes
  static Future<void> onAppResumed() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    await syncFromBackground();
    // Reset cadence filter so the next foreground sensor event cleanly catches up & seeds
    _cadenceFilter?.reset();
    _lastRecordedDate = HiveService.todayKey;
    _activeDate = _lastRecordedDate;
  }

  /// Reconciles steps and yesterday's rollover recorded by [StepTaskHandler] into Hive
  static Future<void> syncFromBackground() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      final bg = await BackgroundStepService.readSyncedState();
      final bgPrevDate = bg['prev_date'] as String? ?? '';
      final bgPrevSteps = bg['prev_steps'] as int? ?? 0;
      final bgDayDate = bg['day_date'] as String? ?? '';
      final bgDayBaseline = bg['day_baseline'] as int? ?? -1;
      final bgDaySteps = bg['day_steps'] as int? ?? 0;
      final bgLastBootSteps = bg['last_boot_steps'] as int? ?? -1;
      final bgLastBootDate = bg['last_boot_date'] as String? ?? '';

      if (bgPrevDate.isNotEmpty && bgPrevSteps > 0) {
        final prevMetrics = HiveService.getOrCreateMetricsForDateKey(bgPrevDate);
        final hivePrevSteps = (prevMetrics['steps'] as num?)?.toInt() ?? 0;
        if (bgPrevSteps > hivePrevSteps &&
            !StepDayResolver.isSuspiciousSpike(
              calculatedSteps: bgPrevSteps,
              currentSavedSteps: hivePrevSteps,
            )) {
          await HiveService.updateStepsForDate(bgPrevDate, bgPrevSteps);
        }
      }

      if (bgDayDate.isNotEmpty) {
        final dayMetrics = HiveService.getOrCreateMetricsForDateKey(bgDayDate);
        final hiveBaseline = (dayMetrics['baseline_boot_steps'] as num?)?.toInt() ?? -1;
        final hiveSteps = (dayMetrics['steps'] as num?)?.toInt() ?? 0;

        if (hiveBaseline == -1 && bgDayBaseline > 0) {
          await HiveService.setBaselineBootStepsForDate(bgDayDate, bgDayBaseline);
        }
        if (bgDaySteps > hiveSteps &&
            !StepDayResolver.isSuspiciousSpike(
              calculatedSteps: bgDaySteps,
              currentSavedSteps: hiveSteps,
            )) {
          await _commitStepsForDate(bgDayDate, bgDaySteps, syncBackToPrefs: false);
        }
      }

      if (bgLastBootSteps != -1 && bgLastBootDate.isNotEmpty) {
        final hiveState = HiveService.getPedometerState();
        final hiveLastDate = hiveState['last_boot_date'] as String? ?? '';
        final hiveLastSteps = (hiveState['last_boot_steps'] as num?)?.toInt() ?? -1;

        final isNewerDate = hiveLastDate.isEmpty || bgLastBootDate.compareTo(hiveLastDate) > 0;
        final isSameDateHigher = bgLastBootDate == hiveLastDate && bgLastBootSteps > hiveLastSteps;
        if (isNewerDate || isSameDateHigher) {
          await HiveService.savePedometerState(
            lastBootSteps: bgLastBootSteps,
            lastBootDate: bgLastBootDate,
          );
        }
      }

      // Ensure today's record exists so UI listeners refresh after midnight rollover
      HiveService.getTodayMetrics();
    } catch (e) {
      debugPrint('[PedometerService] Background sync error: $e');
    }
  }

  static Future<void> _pushStateToBackground() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    final today = HiveService.todayKey;
    final todayMetrics = HiveService.getOrCreateMetricsForDateKey(today);
    final pedState = HiveService.getPedometerState();
    await BackgroundStepService.syncStateToPrefs(
      lastBootSteps: (pedState['last_boot_steps'] as num?)?.toInt() ?? -1,
      lastBootDate: pedState['last_boot_date'] as String? ?? '',
      dayDate: today,
      dayBaseline: (todayMetrics['baseline_boot_steps'] as num?)?.toInt() ?? -1,
      daySteps: (todayMetrics['steps'] as num?)?.toInt() ?? 0,
      stepGoal: HiveService.getStepGoal(),
    );
  }

  static void _onStepCount(StepCount event) {
    _eventChain = _eventChain
        .then((_) => processStepCount(event.steps, timestamp: event.timeStamp))
        .catchError((Object e) {
      debugPrint('[PedometerService] Step processing error: $e');
    });
  }

  /// Repairs corrupted daily step records caused by a raw boot-counter leak
  /// (e.g., `steps > 80,000` with `baseline_boot_steps <= 0` or matching `last_boot_steps`).
  @visibleForTesting
  static Future<bool> healCorruptedTodaySteps([DateTime? now]) async {
    final today = HiveService.dateKeyFor(now ?? DateTime.now());
    final metrics = HiveService.getOrCreateMetricsForDateKey(today);
    final steps = (metrics['steps'] as num?)?.toInt() ?? 0;
    final baseline = (metrics['baseline_boot_steps'] as num?)?.toInt() ?? -1;
    final pedState = HiveService.getPedometerState();
    final lastBoot = (pedState['last_boot_steps'] as num?)?.toInt() ?? -1;

    final matchesRawBoot = lastBoot > 0 && (steps - lastBoot).abs() < 5000;
    if (steps > 80000 && (baseline <= 0 || matchesRawBoot)) {
      await HiveService.updateStepsForDate(today, 0);
      await HiveService.setBaselineBootStepsForDate(today, lastBoot > 0 ? lastBoot : -1);
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        await _pushStateToBackground();
      }
      return true;
    }
    return false;
  }

  /// Processes a raw cumulative boot step reading through midnight-safe baseline
  /// resolution and the Anti-Shake Cadence Filter.
  @visibleForTesting
  static Future<void> processStepCount(
    int rawBootSteps, {
    DateTime? timestamp,
    DateTime? now,
  }) async {
    // Ignore bogus 0-step HAL startup readings so baseline is never anchored to 0
    if (rawBootSteps <= 0) return;

    final currentNow = now ?? DateTime.now();
    final today = HiveService.dateKeyFor(currentNow);
    _activeDate = today;

    // Reset cadence filter state if calendar day rolled over
    if (_lastRecordedDate != today) {
      _lastRecordedDate = today;
      _cadenceFilter?.reset();
    }

    final pedometerState = HiveService.getPedometerState();
    final lastBootSteps = (pedometerState['last_boot_steps'] as num?)?.toInt() ?? -1;
    final lastBootDate = pedometerState['last_boot_date'] as String? ?? '';

    final currentMetrics = HiveService.getOrCreateMetricsForDateKey(today);
    final savedSteps = (currentMetrics['steps'] as num?)?.toInt() ?? 0;
    final existingBaseline = (currentMetrics['baseline_boot_steps'] as num?)?.toInt() ?? -1;

    final isReboot = (lastBootSteps > 0 && rawBootSteps < lastBootSteps) ||
        (existingBaseline > 0 && rawBootSteps < existingBaseline);
    if (isReboot) {
      _cadenceFilter?.reset();
    }

    var resolvedBaseline = StepDayResolver.resolveBaseline(
      rawBootSteps: rawBootSteps,
      today: today,
      currentDayBaseline: existingBaseline,
      currentDaySavedSteps: savedSteps,
      lastBootSteps: lastBootSteps,
      lastBootDate: lastBootDate,
    );

    var hardwareRecordedSteps = StepDayResolver.calculateDaySteps(
      rawBootSteps: rawBootSteps,
      baseline: resolvedBaseline,
    );

    // If single jump exceeds maxSingleSyncDeltaSteps, treat as leaked boot baseline and re-anchor
    if (StepDayResolver.isSuspiciousSpike(
      calculatedSteps: hardwareRecordedSteps,
      currentSavedSteps: savedSteps,
    )) {
      resolvedBaseline = (rawBootSteps - savedSteps).clamp(0, rawBootSteps);
      hardwareRecordedSteps = savedSteps;
      _cadenceFilter?.reset();
    }

    if (resolvedBaseline != existingBaseline) {
      await HiveService.setBaselineBootStepsForDate(today, resolvedBaseline);
    }

    // Perform catch-up sync only on unseeded filter (initial event after app open/midnight/resume)
    // to prevent double-counting alongside live cadenceFilter confirmations.
    final wasFilterSeeded = cadenceFilter.isSeeded;
    if (!wasFilterSeeded && hardwareRecordedSteps > savedSteps) {
      await _commitStepsForDate(today, hardwareRecordedSteps, syncBackToPrefs: false);
    }

    // Mark sensor as active and receiving events
    if (sensorStatus.value != 'active' && !Platform.environment.containsKey('FLUTTER_TEST')) {
      sensorStatus.value = 'active';
      _isSensorAvailable = true;
    }

    // Persist last observed boot step reading across days & restarts
    await HiveService.savePedometerState(
      lastBootSteps: rawBootSteps,
      lastBootDate: today,
    );

    // Pass through Anti-Shake Cadence Filter to reject brief hand movements and violent shaking
    cadenceFilter.processHardwareStepEvent(rawBootSteps, timestamp ?? currentNow);

    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      await _pushStateToBackground();
    }
  }

  /// Commits confirmed steps to Hive and updates active notifications
  static Future<void> _commitStepsForDate(
    String dateKey,
    int calculatedSteps, {
    bool syncBackToPrefs = true,
  }) async {
    await HiveService.updateStepsForDate(dateKey, calculatedSteps);

    if (dateKey != HiveService.todayKey) {
      return;
    }

    final distanceKm = double.parse((calculatedSteps * 0.00075).toStringAsFixed(2));
    final calories = (calculatedSteps * 0.043).round();
    final goal = HiveService.getStepGoal();
    final isGoalMet = calculatedSteps >= goal;

    // Milestone 1: Celebratory notification on goal completion
    if (isGoalMet && !HiveService.isGoalNotifiedToday()) {
      await HiveService.setGoalNotifiedToday(true);
      await BackgroundStepService.notifyGoalReached(goal);
    } else if (isGoalMet) {
      // Keep celebratory victory badge active in notification drawer
      await BackgroundStepService.updateNotification(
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
        await HiveService.setLastReminderMillis(nowMillis);
        final remaining = goal - calculatedSteps;
        await BackgroundStepService.notifyStepReminder(
          remainingSteps: remaining,
          goal: goal,
          currentSteps: calculatedSteps,
        );
      } else {
        await BackgroundStepService.updateNotification(
          steps: calculatedSteps,
          km: distanceKm,
          kcal: calories,
          isGoalAchieved: false,
          goal: goal,
        );
      }
    }

    if (syncBackToPrefs && !Platform.environment.containsKey('FLUTTER_TEST')) {
      await _pushStateToBackground();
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

  /// Resets static service state between unit tests
  @visibleForTesting
  static void resetForTest() {
    _cadenceFilter?.dispose();
    _cadenceFilter = null;
    _lastRecordedDate = '';
    _activeDate = '';
    _eventChain = Future<void>.value();
  }

  /// Mandatory lifecycle disposal to prevent memory leaks (Rule 4)
  static void dispose() {
    _stepCountSubscription?.cancel();
    _stepCountSubscription = null;
    _cadenceFilter?.dispose();
    _cadenceFilter = null;
    _hydrationReminderTimer?.cancel();
    _hydrationReminderTimer = null;
    if (_taskCallbackRegistered && !Platform.environment.containsKey('FLUTTER_TEST')) {
      BackgroundStepService.removeTaskDataCallback(_onTaskData);
      _taskCallbackRegistered = false;
    }
  }
}
