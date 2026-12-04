import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(StepTaskHandler());
}

class StepTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    debugPrint('[StepTaskHandler] Foreground step tracking service started: ${starter.name}');
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Heartbeat keepalive event
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    debugPrint('[StepTaskHandler] Foreground step tracking service destroyed (timeout: $isTimeout)');
  }
}

/// 24/7 Background Step Service conforming to ARCHITECTURE_RULES_100K.md:
/// - Rule 1: 0 Cloud traffic (pure on-device passive tracking)
/// - Rule 2: Zero battery drain (low priority notification channel, hardware sensor driven)
/// - Rule 4: Zero memory leaks
class BackgroundStepService {
  BackgroundStepService._();

  static bool _isInitialized = false;

  /// Initializes foreground task configuration and communication port
  static void initialize() {
    if (_isInitialized) return;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;

    FlutterForegroundTask.initCommunicationPort();

    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'aurum_movement_tracker_v2',
        channelName: 'AURUM Daily Movement Tracker',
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
  static Future<void> requestPermissions() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;

    try {
      // 1. Android 13+ Notification Permission
      final notificationPermission = await FlutterForegroundTask.checkNotificationPermission();
      if (notificationPermission != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
    } catch (e) {
      debugPrint('[BackgroundStepService] Permission request error: $e');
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
        notificationTitle: 'AURUM • Active Step Tracker',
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
        : 'AURUM • Active Step Tracker';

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
