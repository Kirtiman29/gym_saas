import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

/// Offline-First Local Storage Engine adhering to ARCHITECTURE_RULES_100K.md
/// - 0 Cloud API Calls for free users
/// - Daily aggregated rollup format ({date: YYYY-MM-DD, steps: int, water_ml: int})
/// - O(1) instantaneous lookup by ISO date key
class HiveService {
  HiveService._();

  static const String boxDailyMetrics = 'daily_metrics_box';
  static const String boxUserProfile = 'user_profile_box';
  static const String boxWorkoutHistory = 'workout_history_box';
  static const String boxCustomWorkouts = 'custom_workouts_box';
  static const String boxRunHistory = 'run_history_box';

  static bool _isInitialized = false;

  /// Initializes Hive for Flutter and opens required boxes
  static Future<void> init({String? subDir}) async {
    if (_isInitialized &&
        Hive.isBoxOpen(boxDailyMetrics) &&
        Hive.isBoxOpen(boxUserProfile) &&
        Hive.isBoxOpen(boxWorkoutHistory) &&
        Hive.isBoxOpen(boxCustomWorkouts) &&
        Hive.isBoxOpen(boxRunHistory)) {
      return;
    }

    _isInitialized = false;

    if (subDir != null) {
      Hive.init(subDir);
    } else {
      await Hive.initFlutter();
    }

    await Future.wait([
      Hive.openBox<Map>(boxDailyMetrics),
      Hive.openBox<Map>(boxUserProfile),
      Hive.openBox<Map>(boxWorkoutHistory),
      Hive.openBox<Map>(boxCustomWorkouts),
      Hive.openBox<Map>(boxRunHistory),
    ]);

    _isInitialized = true;
  }

  /// Closes all open Hive boxes and resets initialization flag
  static Future<void> close() async {
    await Hive.close();
    _isInitialized = false;
  }

  /// Helper to format a date as ISO date key (e.g. '2026-11-04')
  static String dateKeyFor(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  /// Helper to get current day's ISO date string (e.g. '2026-11-04')
  static String get todayKey => dateKeyFor(DateTime.now());

  // ------------------ DAILY METRICS (STEPS & WATER) ------------------

  /// Returns today's aggregated metrics or initializes a clean default record
  static Map<String, dynamic> getTodayMetrics() => getOrCreateMetricsForDateKey(todayKey);

  /// Returns aggregated metrics for [dateKey] or initializes a clean default record
  static Map<String, dynamic> getOrCreateMetricsForDateKey(String dateKey) {
    final box = Hive.box<Map>(boxDailyMetrics);
    final existing = box.get(dateKey);

    if (existing != null) {
      return Map<String, dynamic>.from(existing);
    }

    // Default clean rollup record
    final defaultMetrics = <String, dynamic>{
      'date': dateKey,
      'steps': 0,
      'distance_km': 0.0,
      'calories_kcal': 0,
      'water_ml': 0,
      'baseline_boot_steps': -1,
      'goal_notified': false,
      'last_reminder_millis': 0,
      'last_water_drink_millis': 0,
      'last_water_reminder_millis': 0,
    };

    box.put(dateKey, defaultMetrics);
    return defaultMetrics;
  }

  /// Returns the hardware boot steps baseline stored in Hive for today (-1 if not yet set)
  static int getTodayBaselineBootSteps() => getBaselineBootStepsForDate(todayKey);

  /// Returns the hardware boot steps baseline stored in Hive for [dateKey] (-1 if unset)
  static int getBaselineBootStepsForDate(String dateKey) {
    final metrics = getOrCreateMetricsForDateKey(dateKey);
    return (metrics['baseline_boot_steps'] as num?)?.toInt() ?? -1;
  }

  /// Persists the day's hardware boot steps baseline in Hive
  static Future<void> setTodayBaselineBootSteps(int baseline) =>
      setBaselineBootStepsForDate(todayKey, baseline);

  /// Persists [baseline] for [dateKey] in Hive
  static Future<void> setBaselineBootStepsForDate(String dateKey, int baseline) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final current = getOrCreateMetricsForDateKey(dateKey);
    current['baseline_boot_steps'] = baseline;
    await box.put(dateKey, current);
  }

  /// Increments baseline to absorb and discard rejected noise / false hand shakes
  static Future<void> incrementTodayBaseline(int rejectedSteps) =>
      incrementBaselineForDate(todayKey, rejectedSteps);

  /// Increments [dateKey]'s baseline to absorb rejected noise
  static Future<void> incrementBaselineForDate(String dateKey, int rejectedSteps) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final current = getOrCreateMetricsForDateKey(dateKey);
    final currentBaseline = (current['baseline_boot_steps'] as num?)?.toInt() ?? 0;
    current['baseline_boot_steps'] = currentBaseline + rejectedSteps;
    await box.put(dateKey, current);
  }

  /// Updates live step count and calculates estimated distance and calories
  /// Rule: Stores 1 aggregated record per day, avoiding raw sensor pulse bloat
  static Future<void> updateTodaySteps(int steps) => updateStepsForDate(todayKey, steps);

  /// Updates step count, distance, and calories for [dateKey]
  static Future<void> updateStepsForDate(String dateKey, int steps) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final current = getOrCreateMetricsForDateKey(dateKey);

    // Approximate biomechanics formulas:
    // Average step length = ~0.76m (0.00075 km per step)
    // Average burn = ~0.04 kcal per step
    final distanceKm = double.parse((steps * 0.00075).toStringAsFixed(2));
    final calories = (steps * 0.043).round();

    current['steps'] = steps;
    current['distance_km'] = distanceKm;
    current['calories_kcal'] = calories;

    await box.put(dateKey, current);
  }

  // ------------------ CROSS-DAY PEDOMETER STATE ------------------

  static const String _pedometerStateKey = 'pedometer_state';

  /// Returns persistent cross-day pedometer state (`last_boot_steps`, `last_boot_date`)
  static Map<String, dynamic> getPedometerState() {
    final box = Hive.box<Map>(boxUserProfile);
    final raw = box.get(_pedometerStateKey);
    if (raw != null) {
      return Map<String, dynamic>.from(raw);
    }
    return <String, dynamic>{
      'last_boot_steps': -1,
      'last_boot_date': '',
      'battery_opt_prompted': false,
    };
  }

  /// Persists the last observed hardware boot step count and date across days/restarts
  static Future<void> savePedometerState({
    required int lastBootSteps,
    required String lastBootDate,
    bool? batteryOptPrompted,
  }) async {
    final box = Hive.box<Map>(boxUserProfile);
    final state = getPedometerState();
    state['last_boot_steps'] = lastBootSteps;
    state['last_boot_date'] = lastBootDate;
    if (batteryOptPrompted != null) {
      state['battery_opt_prompted'] = batteryOptPrompted;
    }
    await box.put(_pedometerStateKey, state);
  }

  /// Marks whether the battery optimization exemption prompt has already been shown
  static Future<void> setBatteryOptPrompted(bool prompted) async {
    final box = Hive.box<Map>(boxUserProfile);
    final state = getPedometerState();
    state['battery_opt_prompted'] = prompted;
    await box.put(_pedometerStateKey, state);
  }

  /// Calculates dynamic active minutes for today from:
  /// - Step cadence (~100 steps/min) or today's logged run duration (whichever is greater)
  /// - Plus today's logged gym workout session duration
  static int getTodayActiveMinutes() {
    final metrics = getTodayMetrics();
    final steps = (metrics['steps'] as num?)?.toInt() ?? 0;
    final stepMinutes = (steps / 100).round();

    final todayPrefix = todayKey; // yyyy-MM-dd
    int runSecondsToday = 0;
    for (final run in getRunHistory()) {
      final startTime = run['start_time'] as String? ?? '';
      if (startTime.startsWith(todayPrefix)) {
        runSecondsToday += (run['duration_seconds'] as num?)?.toInt() ?? 0;
      }
    }
    final runMinutes = (runSecondsToday / 60).round();

    int workoutSecondsToday = 0;
    for (final session in getCompletedWorkouts()) {
      final startTime = session['start_time'] as String? ?? '';
      if (startTime.startsWith(todayPrefix)) {
        workoutSecondsToday += (session['duration_seconds'] as num?)?.toInt() ?? 0;
      }
    }
    final workoutMinutes = (workoutSecondsToday / 60).round();

    final movementMinutes = stepMinutes > runMinutes ? stepMinutes : runMinutes;
    return movementMinutes + workoutMinutes;
  }

  /// Increments daily water intake (e.g. +250 ml tap) and resets reminder timer
  static Future<int> addTodayWater(int ml) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final current = getTodayMetrics();

    final currentMl = (current['water_ml'] as num?)?.toInt() ?? 0;
    final newMl = currentMl + ml;
    current['water_ml'] = newMl;
    current['last_water_drink_millis'] = DateTime.now().millisecondsSinceEpoch;

    await box.put(todayKey, current);
    return newMl;
  }

  /// Reduces daily water intake (e.g. undo tap, minimum 0)
  static Future<int> removeTodayWater(int ml) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final current = getTodayMetrics();

    final currentMl = (current['water_ml'] as num?)?.toInt() ?? 0;
    final newMl = (currentMl - ml).clamp(0, 15000);
    current['water_ml'] = newMl;

    await box.put(todayKey, current);
    return newMl;
  }

  /// Sets daily water intake directly to a milestone and resets reminder timer
  static Future<int> setTodayWater(int ml) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final current = getTodayMetrics();

    final newMl = ml.clamp(0, 15000);
    current['water_ml'] = newMl;
    current['last_water_drink_millis'] = DateTime.now().millisecondsSinceEpoch;

    await box.put(todayKey, current);
    return newMl;
  }

  /// Returns last 7 days of aggregated metrics for the weekly activity chart
  static List<Map<String, dynamic>> getLast7DaysMetrics() {
    final box = Hive.box<Map>(boxDailyMetrics);
    final now = DateTime.now();
    final results = <Map<String, dynamic>>[];

    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dateKey = DateFormat('yyyy-MM-dd').format(date);
      final dayOfWeek = DateFormat('E').format(date); // Mon, Tue, etc.

      final record = box.get(dateKey);
      if (record != null) {
        final map = Map<String, dynamic>.from(record);
        map['day_label'] = dayOfWeek.substring(0, 1);
        results.add(map);
      } else {
        results.add({
          'date': dateKey,
          'day_label': dayOfWeek.substring(0, 1),
          'steps': 0,
          'distance_km': 0.0,
          'calories_kcal': 0,
          'water_ml': 0,
        });
      }
    }

    return results;
  }

  /// Returns yesterday's recorded metrics or empty metrics if none recorded
  static Map<String, dynamic> getYesterdayMetrics() {
    final box = Hive.box<Map>(boxDailyMetrics);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yesterdayKey = DateFormat('yyyy-MM-dd').format(yesterday);
    final record = box.get(yesterdayKey);
    if (record != null) {
      return Map<String, dynamic>.from(record);
    }
    return {
      'date': yesterdayKey,
      'steps': 0,
      'distance_km': 0.0,
      'calories_kcal': 0,
      'water_ml': 0,
    };
  }

  /// Calculates weekly aggregated summary for history analytics
  static Map<String, dynamic> getWeeklyStepSummary() {
    final metrics = getLast7DaysMetrics();
    int totalSteps = 0;
    double totalDistanceKm = 0.0;
    int totalCalories = 0;
    int bestSteps = 0;
    String bestDay = '';
    final goal = getStepGoal();
    int daysMetGoal = 0;

    for (final day in metrics) {
      final steps = (day['steps'] as num?)?.toInt() ?? 0;
      final km = (day['distance_km'] as num?)?.toDouble() ?? 0.0;
      final kcal = (day['calories_kcal'] as num?)?.toInt() ?? 0;

      totalSteps += steps;
      totalDistanceKm += km;
      totalCalories += kcal;

      if (steps >= goal) daysMetGoal++;
      if (steps > bestSteps) {
        bestSteps = steps;
        bestDay = day['date'] as String? ?? '';
      }
    }

    final dailyAvg = (totalSteps / 7).round();

    return {
      'total_steps': totalSteps,
      'daily_average': dailyAvg,
      'total_distance_km': double.parse(totalDistanceKm.toStringAsFixed(1)),
      'total_calories_kcal': totalCalories,
      'best_steps': bestSteps,
      'best_day': bestDay,
      'days_met_goal': daysMetGoal,
      'target_goal': goal,
    };
  }

  /// Returns metrics for a specific date (for custom date selector)
  static Map<String, dynamic> getMetricsForDate(DateTime date) {
    final box = Hive.box<Map>(boxDailyMetrics);
    final dateKey = DateFormat('yyyy-MM-dd').format(date);
    final record = box.get(dateKey);
    if (record != null) {
      return Map<String, dynamic>.from(record);
    }
    return {
      'date': dateKey,
      'steps': 0,
      'distance_km': 0.0,
      'calories_kcal': 0,
      'water_ml': 0,
    };
  }

  /// Returns last 30 days of aggregated metrics for monthly history
  static List<Map<String, dynamic>> getLast30DaysMetrics() {
    final box = Hive.box<Map>(boxDailyMetrics);
    final now = DateTime.now();
    final results = <Map<String, dynamic>>[];

    for (int i = 29; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dateKey = DateFormat('yyyy-MM-dd').format(date);
      final dayOfWeek = DateFormat('E').format(date);

      final record = box.get(dateKey);
      if (record != null) {
        final map = Map<String, dynamic>.from(record);
        map['day_label'] = dayOfWeek.substring(0, 1);
        results.add(map);
      } else {
        results.add({
          'date': dateKey,
          'day_label': dayOfWeek.substring(0, 1),
          'steps': 0,
          'distance_km': 0.0,
          'calories_kcal': 0,
          'water_ml': 0,
        });
      }
    }

    return results;
  }

  /// Calculates monthly aggregated summary (Last 30 Days)
  static Map<String, dynamic> getMonthlyStepSummary() {
    final metrics = getLast30DaysMetrics();
    int totalSteps = 0;
    double totalDistanceKm = 0.0;
    int totalCalories = 0;
    int bestSteps = 0;
    String bestDay = '';
    final goal = getStepGoal();
    int daysMetGoal = 0;

    for (final day in metrics) {
      final steps = (day['steps'] as num?)?.toInt() ?? 0;
      final km = (day['distance_km'] as num?)?.toDouble() ?? 0.0;
      final kcal = (day['calories_kcal'] as num?)?.toInt() ?? 0;

      totalSteps += steps;
      totalDistanceKm += km;
      totalCalories += kcal;

      if (steps >= goal) daysMetGoal++;
      if (steps > bestSteps) {
        bestSteps = steps;
        bestDay = day['date'] as String? ?? '';
      }
    }

    final dailyAvg = (totalSteps / 30).round();

    return {
      'total_steps': totalSteps,
      'daily_average': dailyAvg,
      'total_distance_km': double.parse(totalDistanceKm.toStringAsFixed(1)),
      'total_calories_kcal': totalCalories,
      'best_steps': bestSteps,
      'best_day': bestDay,
      'days_met_goal': daysMetGoal,
      'target_goal': goal,
    };
  }

  /// Goal achievement notification check
  static bool isGoalNotifiedToday() {
    final m = getTodayMetrics();
    return (m['goal_notified'] as bool?) ?? false;
  }

  static Future<void> setGoalNotifiedToday(bool notified) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final m = getTodayMetrics();
    m['goal_notified'] = notified;
    await box.put(todayKey, m);
  }

  static int getLastReminderMillis() {
    final m = getTodayMetrics();
    return (m['last_reminder_millis'] as num?)?.toInt() ?? 0;
  }

  static Future<void> setLastReminderMillis(int millis) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final m = getTodayMetrics();
    m['last_reminder_millis'] = millis;
    await box.put(todayKey, m);
  }

  // ------------------ USER PROFILE & GOALS ------------------

  /// Returns current user daily step goal (default 10000)
  static int getStepGoal() {
    final profile = getUserProfile();
    return (profile['step_goal'] as num?)?.toInt() ?? 10000;
  }

  /// Updates user daily step goal and notifies listeners
  static Future<void> setStepGoal(int goal) async {
    final profile = getUserProfile();
    profile['step_goal'] = goal;
    await saveUserProfile(profile);

    // Re-arm milestone notification if new goal is higher than today's current steps
    final currentSteps = (getTodayMetrics()['steps'] as num?)?.toInt() ?? 0;
    if (currentSteps < goal) {
      await setGoalNotifiedToday(false);
    }
  }

  /// Returns current user daily water goal in ml (default 3000)
  static int getWaterGoal() {
    final profile = getUserProfile();
    return (profile['water_goal_ml'] as num?)?.toInt() ?? 3000;
  }

  /// Updates user daily water goal in ml
  static Future<void> setWaterGoal(int goalMl) async {
    final profile = getUserProfile();
    profile['water_goal_ml'] = goalMl;
    await saveUserProfile(profile);
  }

  /// Returns whether smart water reminders are enabled (default true)
  static bool isWaterReminderEnabled() {
    final profile = getUserProfile();
    return (profile['water_reminders_enabled'] as bool?) ?? true;
  }

  /// Sets whether smart water reminders are enabled
  static Future<void> setWaterReminderEnabled(bool enabled) async {
    final profile = getUserProfile();
    profile['water_reminders_enabled'] = enabled;
    await saveUserProfile(profile);
  }

  /// Returns user's water reminder interval in hours (default 2)
  static int getWaterReminderIntervalHours() {
    final profile = getUserProfile();
    return (profile['water_reminder_interval_hours'] as num?)?.toInt() ?? 2;
  }

  /// Sets user's water reminder interval in hours
  static Future<void> setWaterReminderIntervalHours(int hours) async {
    final profile = getUserProfile();
    profile['water_reminder_interval_hours'] = hours.clamp(1, 12);
    await saveUserProfile(profile);
  }

  /// Returns timestamp in millis when water was last drank / logged today
  static int getLastWaterDrinkMillis() {
    final m = getTodayMetrics();
    return (m['last_water_drink_millis'] as num?)?.toInt() ?? 0;
  }

  /// Sets timestamp in millis when water was last drank / logged today
  static Future<void> setLastWaterDrinkMillis(int millis) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final m = getTodayMetrics();
    m['last_water_drink_millis'] = millis;
    await box.put(todayKey, m);
  }

  /// Returns timestamp in millis when water reminder was last sent today
  static int getLastWaterReminderMillis() {
    final m = getTodayMetrics();
    return (m['last_water_reminder_millis'] as num?)?.toInt() ?? 0;
  }

  /// Sets timestamp in millis when water reminder was last sent today
  static Future<void> setLastWaterReminderMillis(int millis) async {
    final box = Hive.box<Map>(boxDailyMetrics);
    final m = getTodayMetrics();
    m['last_water_reminder_millis'] = millis;
    await box.put(todayKey, m);
  }

  /// Returns user profile or default independent athlete profile
  static Map<String, dynamic> getUserProfile() {
    final box = Hive.box<Map>(boxUserProfile);
    final profile = box.get('profile');

    if (profile != null) {
      return Map<String, dynamic>.from(profile);
    }

    final defaultProfile = <String, dynamic>{
      'name': 'Alex Morgan',
      'tier': 'Independent Athlete • Prime Tier',
      'step_goal': 10000,
      'water_goal_ml': 3000,
      'water_reminders_enabled': true,
      'water_reminder_interval_hours': 2,
      'height_cm': 178,
      'weight_kg': 72.0,
      'is_gym_linked': false,
      'linked_gym_name': null,
      'linked_gym_code': null,
    };

    return defaultProfile;
  }

  /// Updates user profile
  static Future<void> saveUserProfile(Map<String, dynamic> profile) async {
    final box = Hive.box<Map>(boxUserProfile);
    await box.put('profile', profile);
  }

  /// Returns the user's connected music app (`package_name`, `app_name`), or null
  static Map<String, String>? getPreferredMusicApp() {
    final profile = getUserProfile();
    final pkg = profile['preferred_music_package'] as String?;
    final name = profile['preferred_music_app_name'] as String?;
    if (pkg == null || pkg.isEmpty) return null;
    return {
      'package_name': pkg,
      'app_name': (name != null && name.isNotEmpty) ? name : pkg,
    };
  }

  /// Saves the user's preferred music app for Run mode
  static Future<void> setPreferredMusicApp({
    required String packageName,
    required String appName,
  }) async {
    final profile = getUserProfile();
    profile['preferred_music_package'] = packageName;
    profile['preferred_music_app_name'] = appName;
    await saveUserProfile(profile);
  }

  /// Clears the connected music app preference
  static Future<void> clearPreferredMusicApp() async {
    final profile = getUserProfile();
    profile.remove('preferred_music_package');
    profile.remove('preferred_music_app_name');
    await saveUserProfile(profile);
  }

  /// Whether connected music should auto-play when starting a run (default true)
  static bool isAutoPlayMusicOnRun() {
    final profile = getUserProfile();
    return (profile['auto_play_music_on_run'] as bool?) ?? true;
  }

  /// Updates the auto-play music on run start preference
  static Future<void> setAutoPlayMusicOnRun(bool enabled) async {
    final profile = getUserProfile();
    profile['auto_play_music_on_run'] = enabled;
    await saveUserProfile(profile);
  }

  // ------------------ WORKOUT SESSIONS & HISTORY ------------------

  /// Saves a completed live workout session into local Hive history
  static Future<void> saveCompletedWorkout(Map<String, dynamic> sessionJson) async {
    final box = Hive.box<Map>(boxWorkoutHistory);
    final id = sessionJson['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString();
    await box.put(id, sessionJson);
  }

  /// Returns all completed workouts sorted by date descending (newest first)
  static List<Map<String, dynamic>> getCompletedWorkouts() {
    final box = Hive.box<Map>(boxWorkoutHistory);
    final list = <Map<String, dynamic>>[];

    for (final key in box.keys) {
      final item = box.get(key);
      if (item != null) {
        list.add(Map<String, dynamic>.from(item));
      }
    }

    list.sort((a, b) {
      final aTime = a['start_time'] as String? ?? '';
      final bTime = b['start_time'] as String? ?? '';
      return bTime.compareTo(aTime);
    });

    return list;
  }

  /// Returns total number of completed workouts logged in the last 7 days
  static int getWeeklyWorkoutCount() {
    final workouts = getCompletedWorkouts();
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));

    return workouts.where((w) {
      final startTimeStr = w['start_time'] as String? ?? '';
      final startTime = DateTime.tryParse(startTimeStr);
      return startTime != null && startTime.isAfter(sevenDaysAgo);
    }).length;
  }

  /// Returns previous performance for an exercise (for progressive overload auto-fill)
  static Map<String, dynamic>? getLastExerciseRecord(String exerciseName) {
    final workouts = getCompletedWorkouts();
    for (final session in workouts) {
      final summaries = session['exercise_summaries'] as List<dynamic>?;
      if (summaries != null) {
        for (final ex in summaries) {
          final map = Map<String, dynamic>.from(ex as Map);
          if (map['name'] == exerciseName) {
            return map;
          }
        }
      }
    }
    return null;
  }

  /// Computes Personal Records (PRs) per exercise across all completed workouts.
  /// Ranks by heaviest weight lifted (tie-broken by highest reps and newest date).
  static List<Map<String, dynamic>> getExercisePRs() {
    final workouts = getCompletedWorkouts();
    final Map<String, Map<String, dynamic>> prsByExercise = {};

    for (final session in workouts) {
      final startTime = session['start_time'] as String? ?? '';
      final summaries = session['exercise_summaries'] as List<dynamic>?;
      if (summaries == null) continue;

      for (final ex in summaries) {
        final exMap = Map<String, dynamic>.from(ex as Map);
        final name = exMap['name'] as String? ?? '';
        if (name.isEmpty) continue;

        final sets = exMap['sets'] as List<dynamic>? ?? const [];
        for (final s in sets) {
          final setMap = Map<String, dynamic>.from(s as Map);
          final isCompleted = (setMap['is_completed'] as bool?) ?? true;
          if (!isCompleted) continue;

          final weight = (setMap['weight_kg'] as num?)?.toDouble() ?? 0.0;
          final reps = (setMap['reps'] as num?)?.toInt() ?? 0;
          if (reps <= 0 && weight <= 0) continue;

          // Epley estimated 1RM formula
          final est1rm = weight > 0
              ? double.parse((weight * (1 + reps / 30.0)).toStringAsFixed(1))
              : 0.0;

          final existing = prsByExercise[name];
          final existingWeight = (existing?['max_weight_kg'] as num?)?.toDouble() ?? -1.0;
          final existingReps = (existing?['best_reps'] as num?)?.toInt() ?? -1;

          final isNewBest = existing == null ||
              weight > existingWeight ||
              (weight == existingWeight && reps > existingReps);

          if (isNewBest) {
            prsByExercise[name] = {
              'name': name,
              'target_muscle': exMap['target_muscle'] as String? ?? 'Full Body',
              'equipment': exMap['equipment'] as String? ?? 'Custom',
              'max_weight_kg': weight,
              'best_reps': reps,
              'estimated_1rm': est1rm,
              'achieved_at': startTime,
            };
          }
        }
      }
    }

    final list = prsByExercise.values.toList();
    list.sort((a, b) {
      final bW = (b['max_weight_kg'] as num?)?.toDouble() ?? 0.0;
      final aW = (a['max_weight_kg'] as num?)?.toDouble() ?? 0.0;
      final cmp = bW.compareTo(aW);
      if (cmp != 0) return cmp;
      return (b['best_reps'] as num? ?? 0).compareTo(a['best_reps'] as num? ?? 0);
    });
    return list;
  }

  // ------------------ CUSTOM WORKOUT TEMPLATES ------------------

  /// Saves or updates a user-created custom workout template in Hive
  static Future<void> saveCustomWorkout(Map<String, dynamic> workoutJson) async {
    final box = Hive.box<Map>(boxCustomWorkouts);
    final id = workoutJson['id'] as String? ?? 'custom_${DateTime.now().millisecondsSinceEpoch}';
    await box.put(id, workoutJson);
  }

  /// Returns all saved custom workouts sorted by newest first
  static List<Map<String, dynamic>> getCustomWorkouts() {
    final box = Hive.box<Map>(boxCustomWorkouts);
    final list = <Map<String, dynamic>>[];

    for (final key in box.keys) {
      final item = box.get(key);
      if (item != null) {
        list.add(Map<String, dynamic>.from(item));
      }
    }

    list.sort((a, b) {
      final aTime = a['created_at'] as String? ?? '';
      final bTime = b['created_at'] as String? ?? '';
      return bTime.compareTo(aTime);
    });

    return list;
  }

  /// Deletes a saved custom workout template by id
  static Future<void> deleteCustomWorkout(String id) async {
    final box = Hive.box<Map>(boxCustomWorkouts);
    await box.delete(id);
  }

  // ------------------ RUNNING SESSIONS & HISTORY ------------------

  static const String _activeRunSnapshotKey = 'active_run_snapshot';

  /// Returns the currently active/paused run session snapshot across background restarts, or null
  static Map<String, dynamic>? getActiveRunSnapshot() {
    final box = Hive.box<Map>(boxUserProfile);
    final raw = box.get(_activeRunSnapshotKey);
    if (raw == null) return null;
    return Map<String, dynamic>.from(raw);
  }

  /// Persists the live run session state to Hive so background/lock-screen restarts never lose progress
  static Future<void> saveActiveRunSnapshot(Map<String, dynamic> snapshot) async {
    final box = Hive.box<Map>(boxUserProfile);
    await box.put(_activeRunSnapshotKey, snapshot);
  }

  /// Clears the active run snapshot after the run is finished or discarded
  static Future<void> clearActiveRunSnapshot() async {
    final box = Hive.box<Map>(boxUserProfile);
    await box.delete(_activeRunSnapshotKey);
  }

  /// Saves a completed run/walk session into local Hive history
  static Future<void> saveRunSession(Map<String, dynamic> runJson) async {
    final box = Hive.box<Map>(boxRunHistory);
    final id = runJson['id'] as String? ?? 'run_${DateTime.now().millisecondsSinceEpoch}';
    await box.put(id, runJson);
  }

  /// Returns all completed run sessions sorted newest first
  static List<Map<String, dynamic>> getRunHistory() {
    final box = Hive.box<Map>(boxRunHistory);
    final list = <Map<String, dynamic>>[];

    for (final key in box.keys) {
      final item = box.get(key);
      if (item != null) {
        list.add(Map<String, dynamic>.from(item));
      }
    }

    list.sort((a, b) {
      final aTime = a['start_time'] as String? ?? '';
      final bTime = b['start_time'] as String? ?? '';
      return bTime.compareTo(aTime);
    });

    return list;
  }

  /// Returns weekly running summary (last 7 days)
  static Map<String, dynamic> getWeeklyRunSummary() {
    final runs = getRunHistory();
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
    double totalKm = 0.0;
    int totalSeconds = 0;
    int totalRuns = 0;
    int totalCalories = 0;

    for (final r in runs) {
      final startStr = r['start_time'] as String? ?? '';
      final start = DateTime.tryParse(startStr);
      if (start != null && start.isAfter(sevenDaysAgo)) {
        totalRuns++;
        totalKm += (r['distance_km'] as num?)?.toDouble() ?? 0.0;
        totalSeconds += (r['duration_seconds'] as num?)?.toInt() ?? 0;
        totalCalories += (r['calories_kcal'] as num?)?.toInt() ?? 0;
      }
    }

    return {
      'total_runs': totalRuns,
      'total_km': double.parse(totalKm.toStringAsFixed(2)),
      'total_seconds': totalSeconds,
      'total_calories': totalCalories,
    };
  }

  /// ValueNotifier / Listenables for reactive UI updates without full screen rebuilds
  static ValueListenable<Box<Map>> get dailyMetricsListenable =>
      Hive.box<Map>(boxDailyMetrics).listenable();

  static ValueListenable<Box<Map>> get userProfileListenable =>
      Hive.box<Map>(boxUserProfile).listenable();

  static ValueListenable<Box<Map>> get workoutHistoryListenable =>
      Hive.box<Map>(boxWorkoutHistory).listenable();

  static ValueListenable<Box<Map>> get customWorkoutsListenable =>
      Hive.box<Map>(boxCustomWorkouts).listenable();

  static ValueListenable<Box<Map>> get runHistoryListenable =>
      Hive.box<Map>(boxRunHistory).listenable();
}
