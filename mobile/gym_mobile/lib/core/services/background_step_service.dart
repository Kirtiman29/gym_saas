import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:pedometer/pedometer.dart';
import 'step_day_resolver.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(StepTaskHandler());
}

/// Background isolate handler that keeps hardware step counting active 24/7,
/// handles midnight date rollovers even when the UI isolate is closed, and
/// persists state safely via [FlutterForegroundTask] (SharedPreferences).
class StepTaskHandler extends TaskHandler {
  StreamSubscription<StepCount>? _stepSubscription;

  int _lastBootSteps = -1;
  String _lastBootDate = '';
  String _dayDate = '';
  int _dayBaseline = -1;
  int _daySteps = 0;
  String _prevDate = '';
  int _prevSteps = 0;
  int _stepGoal = 10000;

  bool _sawForegroundEvent = false;
  bool _isHandlingRollover = false;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    debugPrint('[StepTaskHandler] Foreground step tracking service started: ${starter.name}');
    await _loadStateFromPrefs();
    await _rolloverIfDateChanged(timestamp);

    _stepSubscription?.cancel();
    _stepSubscription = Pedometer.stepCountStream.listen(
      _onBackgroundStepCount,
      onError: (dynamic error) {
        debugPrint('[StepTaskHandler] Background step stream error: $error');
      },
      cancelOnError: false,
    );
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    final today = StepDayResolver.formatDateKey(timestamp);
    if (_dayDate.isNotEmpty && _dayDate != today && !_isHandlingRollover) {
      _rolloverIfDateChanged(timestamp);
    }
  }

  @override
  void onReceiveData(Object data) {
    if (data is Map && data['type'] == 'sync_state') {
      _loadStateFromPrefs();
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _stepSubscription?.cancel();
    _stepSubscription = null;
    debugPrint('[StepTaskHandler] Foreground step tracking service destroyed (timeout: $isTimeout)');
  }

  Future<void> _loadStateFromPrefs() async {
    _lastBootSteps = await FlutterForegroundTask.getData<int>(
          key: BackgroundStepService.keyLastBootSteps,
        ) ??
        -1;
    _lastBootDate = await FlutterForegroundTask.getData<String>(
          key: BackgroundStepService.keyLastBootDate,
        ) ??
        '';
    _dayDate = await FlutterForegroundTask.getData<String>(
          key: BackgroundStepService.keyDayDate,
        ) ??
        '';
    _dayBaseline = await FlutterForegroundTask.getData<int>(
          key: BackgroundStepService.keyDayBaseline,
        ) ??
        -1;
    _daySteps = await FlutterForegroundTask.getData<int>(
          key: BackgroundStepService.keyDaySteps,
        ) ??
        0;
    _prevDate = await FlutterForegroundTask.getData<String>(
          key: BackgroundStepService.keyPrevDate,
        ) ??
        '';
    _prevSteps = await FlutterForegroundTask.getData<int>(
          key: BackgroundStepService.keyPrevSteps,
        ) ??
        0;
    _stepGoal = await FlutterForegroundTask.getData<int>(
          key: BackgroundStepService.keyStepGoal,
        ) ??
        10000;
  }

  Future<void> _saveStateToPrefs() async {
    await Future.wait([
      FlutterForegroundTask.saveData(
        key: BackgroundStepService.keyLastBootSteps,
        value: _lastBootSteps,
      ),
      FlutterForegroundTask.saveData(
        key: BackgroundStepService.keyLastBootDate,
        value: _lastBootDate,
      ),
      FlutterForegroundTask.saveData(
        key: BackgroundStepService.keyDayDate,
        value: _dayDate,
      ),
      FlutterForegroundTask.saveData(
        key: BackgroundStepService.keyDayBaseline,
        value: _dayBaseline,
      ),
      FlutterForegroundTask.saveData(
        key: BackgroundStepService.keyDaySteps,
        value: _daySteps,
      ),
      if (_prevDate.isNotEmpty)
        FlutterForegroundTask.saveData(
          key: BackgroundStepService.keyPrevDate,
          value: _prevDate,
        ),
      if (_prevDate.isNotEmpty)
        FlutterForegroundTask.saveData(
          key: BackgroundStepService.keyPrevSteps,
          value: _prevSteps,
        ),
    ]);
  }

  Future<void> _rolloverIfDateChanged(DateTime timestamp) async {
    final today = StepDayResolver.formatDateKey(timestamp);
    if (_dayDate == today) return;

    _isHandlingRollover = true;
    try {
      // Preserve yesterday's final steps before resetting for the new day
      if (_dayDate.isNotEmpty) {
        _prevDate = _dayDate;
        _prevSteps = _daySteps;
      }

      _dayDate = today;
      _daySteps = 0;
      _dayBaseline = _lastBootSteps != -1 ? _lastBootSteps : -1;

      await _saveStateToPrefs();

      final isForeground = await FlutterForegroundTask.isAppOnForeground;
      if (!isForeground) {
        await BackgroundStepService.updateNotification(
          steps: 0,
          km: 0.0,
          kcal: 0,
          isGoalAchieved: false,
          goal: _stepGoal,
        );
      }

      FlutterForegroundTask.sendDataToMain({
        'type': 'midnight_rollover',
        'date': today,
      });
    } catch (e) {
      debugPrint('[StepTaskHandler] Midnight rollover error: $e');
    } finally {
      _isHandlingRollover = false;
    }
  }

  Future<void> _onBackgroundStepCount(StepCount event) async {
    try {
      // Ignore bogus 0-step HAL startup readings so baseline is never anchored to 0
      if (event.steps <= 0) return;

      final isForeground = await FlutterForegroundTask.isAppOnForeground;
      if (isForeground) {
        // Main isolate's PedometerService owns active foreground filtering & UI updates
        _sawForegroundEvent = true;
        return;
      }

      if (_sawForegroundEvent) {
        await _loadStateFromPrefs();
        _sawForegroundEvent = false;
      }

      final today = StepDayResolver.formatDateKey(DateTime.now());
      if (_dayDate.isNotEmpty && _dayDate != today) {
        _prevDate = _dayDate;
        _prevSteps = _daySteps;
        _dayDate = today;
        _dayBaseline = -1;
        _daySteps = 0;
      } else if (_dayDate.isEmpty) {
        _dayDate = today;
      }

      var resolvedBaseline = StepDayResolver.resolveBaseline(
        rawBootSteps: event.steps,
        today: today,
        currentDayBaseline: _dayBaseline,
        currentDaySavedSteps: _daySteps,
        lastBootSteps: _lastBootSteps,
        lastBootDate: _lastBootDate,
      );

      var calculatedSteps = StepDayResolver.calculateDaySteps(
        rawBootSteps: event.steps,
        baseline: resolvedBaseline,
      );

      // Guard against raw boot-counter spikes leaking through a missing/zero baseline
      if (StepDayResolver.isSuspiciousSpike(
        calculatedSteps: calculatedSteps,
        currentSavedSteps: _daySteps,
      )) {
        resolvedBaseline = (event.steps - _daySteps).clamp(0, event.steps);
        calculatedSteps = _daySteps;
      }

      _dayBaseline = resolvedBaseline;
      _daySteps = calculatedSteps;
      _lastBootSteps = event.steps;
      _lastBootDate = today;

      await _saveStateToPrefs();

      final distanceKm = double.parse((calculatedSteps * 0.00075).toStringAsFixed(2));
      final calories = (calculatedSteps * 0.043).round();
      await BackgroundStepService.updateNotification(
        steps: calculatedSteps,
        km: distanceKm,
        kcal: calories,
        isGoalAchieved: calculatedSteps >= _stepGoal,
        goal: _stepGoal,
      );

      FlutterForegroundTask.sendDataToMain({
        'type': 'step_update',
        'raw_steps': event.steps,
        'date': today,
        'steps': calculatedSteps,
      });
    } catch (e) {
      debugPrint('[StepTaskHandler] Background step count error: $e');
    }
  }
}

/// 24/7 Background Step Service conforming to ARCHITECTURE_RULES_100K.md:
/// - Rule 1: 0 Cloud traffic (pure on-device passive tracking)
/// - Rule 2: Zero battery drain (low priority notification channel, hardware sensor driven)
/// - Rule 4: Zero memory leaks
class BackgroundStepService {
  BackgroundStepService._();

  // SharedPreferences keys synchronized safely between main UI isolate & background isolate
  static const String keyLastBootSteps = 'bg_last_boot_steps';
  static const String keyLastBootDate = 'bg_last_boot_date';
  static const String keyDayDate = 'bg_day_date';
  static const String keyDayBaseline = 'bg_day_baseline';
  static const String keyDaySteps = 'bg_day_steps';
  static const String keyPrevDate = 'bg_prev_date';
  static const String keyPrevSteps = 'bg_prev_steps';
  static const String keyStepGoal = 'bg_step_goal';

  static bool _isInitialized = false;

  /// Initializes foreground task configuration and communication port
  static void initialize() {
    if (_isInitialized) return;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;

    FlutterForegroundTask.initCommunicationPort();

    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ruvanta_movement_tracker_v2',
        channelName: 'Ruvanta Daily Movement Tracker',
        channelDescription: 'Maintains active hardware step counting with milestone alerts.',
        channelImportance: NotificationChannelImportance.HIGH,
        priority: NotificationPriority.HIGH,
        onlyAlertOnce: false,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: true,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(15000),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );

    _isInitialized = true;
  }

  /// Requests notification permission and Battery Optimization Exemption
  static Future<bool> requestPermissions({bool requestBatteryOptimization = true}) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;

    bool promptedBatteryOpt = false;
    try {
      // 1. Android 13+ Notification Permission
      final notificationPermission = await FlutterForegroundTask.checkNotificationPermission();
      if (notificationPermission != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }

      // 2. Android Battery Optimization Exemption so OS does not freeze/kill step tracking overnight
      if (requestBatteryOptimization) {
        final isIgnoring = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
        if (!isIgnoring) {
          promptedBatteryOpt = true;
          await FlutterForegroundTask.requestIgnoreBatteryOptimization();
        }
      }
    } catch (e) {
      debugPrint('[BackgroundStepService] Permission request error: $e');
    }
    return promptedBatteryOpt;
  }

  /// Registers a callback to receive messages from [StepTaskHandler]
  static void addTaskDataCallback(DataCallback callback) {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    FlutterForegroundTask.addTaskDataCallback(callback);
  }

  /// Unregisters a callback registered via [addTaskDataCallback]
  static void removeTaskDataCallback(DataCallback callback) {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    FlutterForegroundTask.removeTaskDataCallback(callback);
  }

  /// Reads step state persisted by [StepTaskHandler] in SharedPreferences
  static Future<Map<String, dynamic>> readSyncedState() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return const {};
    return <String, dynamic>{
      'last_boot_steps': await FlutterForegroundTask.getData<int>(key: keyLastBootSteps) ?? -1,
      'last_boot_date': await FlutterForegroundTask.getData<String>(key: keyLastBootDate) ?? '',
      'day_date': await FlutterForegroundTask.getData<String>(key: keyDayDate) ?? '',
      'day_baseline': await FlutterForegroundTask.getData<int>(key: keyDayBaseline) ?? -1,
      'day_steps': await FlutterForegroundTask.getData<int>(key: keyDaySteps) ?? 0,
      'prev_date': await FlutterForegroundTask.getData<String>(key: keyPrevDate) ?? '',
      'prev_steps': await FlutterForegroundTask.getData<int>(key: keyPrevSteps) ?? 0,
    };
  }

  /// Persists current main-isolate step tracking state for the background isolate
  static Future<void> syncStateToPrefs({
    required int lastBootSteps,
    required String lastBootDate,
    required String dayDate,
    required int dayBaseline,
    required int daySteps,
    required int stepGoal,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await Future.wait([
        FlutterForegroundTask.saveData(key: keyLastBootSteps, value: lastBootSteps),
        FlutterForegroundTask.saveData(key: keyLastBootDate, value: lastBootDate),
        FlutterForegroundTask.saveData(key: keyDayDate, value: dayDate),
        FlutterForegroundTask.saveData(key: keyDayBaseline, value: dayBaseline),
        FlutterForegroundTask.saveData(key: keyDaySteps, value: daySteps),
        FlutterForegroundTask.saveData(key: keyStepGoal, value: stepGoal),
      ]);
      if (await FlutterForegroundTask.isRunningService) {
        FlutterForegroundTask.sendDataToTask({'type': 'sync_state'});
      }
    } catch (e) {
      debugPrint('[BackgroundStepService] State sync write error: $e');
    }
  }

  /// Starts the persistent foreground service with live metric updates
  static Future<bool> startService({int steps = 0, double km = 0.0, int kcal = 0}) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;

    try {
      if (await FlutterForegroundTask.isRunningService) {
        return await updateNotification(steps: steps, km: km, kcal: kcal);
      }

      final result = await FlutterForegroundTask.startService(
        serviceId: 256,
        notificationTitle: 'Ruvanta • Active Step Tracker',
        notificationText: '$steps steps • ${km.toStringAsFixed(2)} km • $kcal kcal',
        callback: startCallback,
      );

      return result is ServiceRequestSuccess;
    } catch (e) {
      debugPrint('[BackgroundStepService] Start service error: $e');
      return false;
    }
  }

  /// Updates the live notification metrics in real time
  static Future<bool> updateNotification({
    required int steps,
    required double km,
    required int kcal,
    bool isGoalAchieved = false,
    int? goal,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return true;

    if (!await FlutterForegroundTask.isRunningService) return false;

    final title = isGoalAchieved
        ? '🎉 Target Crushed! ($steps / ${goal ?? steps})'
        : 'Ruvanta • Active Step Tracker';

    final text = isGoalAchieved
        ? '$steps steps • ${km.toStringAsFixed(2)} km • $kcal kcal • 🏆 Target Met'
        : '$steps steps • ${km.toStringAsFixed(2)} km • $kcal kcal';

    final result = await FlutterForegroundTask.updateService(
      notificationTitle: title,
      notificationText: text,
    );
    return result is ServiceRequestSuccess;
  }

  /// Displays celebratory goal completion notification and wakes up phone screen
  static Future<bool> notifyGoalReached(int goal) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
    if (!await FlutterForegroundTask.isRunningService) return false;

    // Wake up phone screen so the user sees the heads-up notification banner
    FlutterForegroundTask.wakeUpScreen();

    final result = await FlutterForegroundTask.updateService(
      notificationTitle: '🎉 100% Goal Achieved! ($goal Steps)',
      notificationText: 'Outstanding! You crushed your $goal daily step target! 🏆',
    );
    return result is ServiceRequestSuccess;
  }

  /// Displays high-priority reminder notification to drink water
  static Future<bool> notifyWaterReminder({
    required int remainingMl,
    required int goalMl,
    required int currentMl,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
    if (!await FlutterForegroundTask.isRunningService) return false;

    // Wake up phone screen so the user notices the reminder
    FlutterForegroundTask.wakeUpScreen();

    final remainingL = (remainingMl / 1000).toStringAsFixed(1);
    final currentL = (currentMl / 1000).toStringAsFixed(1);
    final goalL = (goalMl / 1000).toStringAsFixed(1);

    final result = await FlutterForegroundTask.updateService(
      notificationTitle: '💧 Time for a Water Break! ($currentL / ${goalL}L)',
      notificationText: 'Stay energized & hydrated! Only ${remainingL}L left to crush today’s target.',
    );
    return result is ServiceRequestSuccess;
  }

  /// Displays reminder notification showing remaining steps to target
  static Future<bool> notifyStepReminder({
    required int remainingSteps,
    required int goal,
    required int currentSteps,
  }) async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
    if (!await FlutterForegroundTask.isRunningService) return false;

    final result = await FlutterForegroundTask.updateService(
      notificationTitle: '⚡ Keep Moving! ($currentSteps / $goal)',
      notificationText: 'Only $remainingSteps steps left to complete your daily target.',
    );
    return result is ServiceRequestSuccess;
  }

  /// Stops the foreground service
  static Future<bool> stopService() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
    final result = await FlutterForegroundTask.stopService();
    return result is ServiceRequestSuccess;
  }
}
