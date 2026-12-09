/// Pure date-key and hardware boot-step baseline resolver shared by both
/// the main UI isolate ([PedometerService]) and the background isolate ([StepTaskHandler]).
///
/// Ensures steps walked after midnight (before opening the app) are never wiped
/// into a new baseline, while also handling device reboots and HAL glitches safely.
class StepDayResolver {
  StepDayResolver._();

  /// Maximum plausible step jump in a single un-synced gap before treating
  /// the delta as a raw boot-counter leak / baseline mismatch and re-anchoring.
  static const int maxSingleSyncDeltaSteps = 50000;

  /// Formats a [DateTime] as `yyyy-MM-dd` without requiring locale initialization.
  static String formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Returns true when a single jump exceeds [maxSingleSyncDeltaSteps], indicating
  /// a raw cumulative boot count leaked through a missing/zero baseline.
  static bool isSuspiciousSpike({
    required int calculatedSteps,
    required int currentSavedSteps,
  }) {
    return (calculatedSteps - currentSavedSteps) > maxSingleSyncDeltaSteps;
  }

  /// Resolves the hardware cumulative boot-step baseline for [today].
  ///
  /// - On a fresh install ([lastBootSteps] == `-1`), anchors baseline to current
  ///   [rawBootSteps] minus [currentDaySavedSteps] so historical pre-install boot
  ///   steps are not counted.
  /// - Across a midnight boundary ([lastBootDate] != [today]) without reboot,
  ///   uses yesterday's last observed [lastBootSteps] as today's baseline so any
  ///   steps walked between 12:00 AM and app open are preserved.
  /// - On device reboot ([rawBootSteps] < [lastBootSteps] or `< currentDayBaseline`),
  ///   anchors baseline to `-currentDaySavedSteps` so steps already saved today
  ///   before the reboot are preserved alongside post-reboot steps.
  static int resolveBaseline({
    required int rawBootSteps,
    required String today,
    required int currentDayBaseline,
    required int currentDaySavedSteps,
    required int lastBootSteps,
    required String lastBootDate,
  }) {
    if (lastBootSteps > 0 && rawBootSteps < lastBootSteps) {
      return -currentDaySavedSteps;
    }

    if (currentDayBaseline == -1) {
      if (lastBootSteps <= 0) {
        return (rawBootSteps - currentDaySavedSteps).clamp(0, rawBootSteps);
      }

      if (lastBootDate.isNotEmpty && lastBootDate != today) {
        return lastBootSteps;
      }

      return (rawBootSteps - currentDaySavedSteps).clamp(0, rawBootSteps);
    }

    if (rawBootSteps < currentDayBaseline) {
      return -currentDaySavedSteps;
    }

    return currentDayBaseline;
  }

  /// Calculates daily steps from [rawBootSteps] and [baseline], clamped at 0.
  static int calculateDaySteps({
    required int rawBootSteps,
    required int baseline,
  }) {
    final diff = rawBootSteps - baseline;
    return diff < 0 ? 0 : diff;
  }
}
