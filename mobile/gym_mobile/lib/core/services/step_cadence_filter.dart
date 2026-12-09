import 'dart:async';
import 'package:flutter/foundation.dart';

/// Anti-Shake Cadence Gating Filter based on human gait biomechanics
/// Solves accidental false step triggers caused by:
/// 1. Hand gesturing / fidgeting while sitting (1-5 brief shakes)
/// 2. Violent rapid phone shaking (cadence > 3.6 Hz)
/// 3. Vehicle / desk vibrations
///
/// Algorithm Mechanics:
/// - K-Step Buffer Window (Default: 7 steps): When stationary, initial candidate steps
///   are held in a pending buffer until a continuous cadence of 7+ steps is confirmed.
/// - Cadence Velocity Gate: Maximum human walking/sprint limit is ~3.6 steps/sec.
///   Frequencies above this threshold are discarded as unnatural vibration.
/// - Paused Gait Timeout (2.2s): If no steps occur within 2.2 seconds, the gait bout
///   is considered ended; any unconfirmed pending steps (< K) are dropped as noise.
class StepCadenceFilter {
  final int kThreshold;
  final double maxCadenceHz;
  final Duration timeoutDuration;
  final int batchThreshold;

  final void Function(int confirmedSteps) onStepsConfirmed;
  final void Function(int discardedSteps)? onStepsDiscarded;

  int _pendingBuffer = 0;
  bool _isGaitConfirmed = false;
  DateTime? _lastStepTime;
  int _lastRawBootSteps = -1;
  int _totalDiscardedNoise = 0;
  Timer? _timeoutTimer;

  StepCadenceFilter({
    this.kThreshold = 7,
    this.maxCadenceHz = 3.6,
    this.timeoutDuration = const Duration(milliseconds: 2200),
    this.batchThreshold = 15,
    required this.onStepsConfirmed,
    this.onStepsDiscarded,
  });

  bool get isGaitConfirmed => _isGaitConfirmed;
  bool get isSeeded => _lastRawBootSteps != -1;
  int get pendingBuffer => _pendingBuffer;
  int get totalDiscardedNoise => _totalDiscardedNoise;

  /// Injects a hardware cumulative boot steps event for filtering
  void processHardwareStepEvent(int currentRawBootSteps, [DateTime? timestamp]) {
    final now = timestamp ?? DateTime.now();

    // First event initialization
    if (_lastRawBootSteps == -1) {
      _lastRawBootSteps = currentRawBootSteps;
      _lastStepTime = now;
      return;
    }

    final dtMs = _lastStepTime != null
        ? now.difference(_lastStepTime!).inMilliseconds
        : 1000;

    // 1. Cadence continuity / pause timeout: Did user pause/stop walking?
    if (dtMs > timeoutDuration.inMilliseconds) {
      if (_pendingBuffer > 0) {
        debugPrint('[StepCadenceFilter] Discarded brief hand gesture ($_pendingBuffer steps)');
        _totalDiscardedNoise += _pendingBuffer;
        onStepsDiscarded?.call(_pendingBuffer);
        _pendingBuffer = 0;
      }
      _isGaitConfirmed = false;
    }

    final rawDelta = currentRawBootSteps - _lastRawBootSteps;
    _lastRawBootSteps = currentRawBootSteps;

    // Reject non-positive deltas (no new step movement)
    if (rawDelta <= 0) return;

    _lastStepTime = now;

    // 2. Hardware batch catch-up (device in pocket / screen was off / HAL batching)
    if (rawDelta >= batchThreshold) {
      _isGaitConfirmed = true;
      _pendingBuffer = 0;
      _startTimeoutTimer();
      onStepsConfirmed(rawDelta);
      return;
    }

    // 3. High-frequency rate limit check (violent hand shaking or vehicle vibration)
    if (dtMs > 0 && (rawDelta * 1000.0 / dtMs) > maxCadenceHz) {
      debugPrint('[StepCadenceFilter] Discarded high-frequency shake ($rawDelta steps in ${dtMs}ms)');
      _totalDiscardedNoise += rawDelta;
      onStepsDiscarded?.call(rawDelta);
      return;
    }

    _timeoutTimer?.cancel();

    // 4. If user is in an active, confirmed walking session: commit immediately
    if (_isGaitConfirmed) {
      _startTimeoutTimer();
      onStepsConfirmed(rawDelta);
      return;
    }

    // 5. Accumulate candidate steps in the verification buffer
    _pendingBuffer += rawDelta;
    if (_pendingBuffer >= kThreshold) {
      // Gait pattern confirmed as genuine continuous walking!
      _isGaitConfirmed = true;
      final bufferToCommit = _pendingBuffer;
      _pendingBuffer = 0;
      _startTimeoutTimer();
      onStepsConfirmed(bufferToCommit);
    } else {
      _startTimeoutTimer();
    }
  }

  void _startTimeoutTimer() {
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(timeoutDuration, () {
      if (_pendingBuffer > 0) {
        debugPrint('[StepCadenceFilter] Timeout: Dropping unconfirmed gesture ($_pendingBuffer steps)');
        _totalDiscardedNoise += _pendingBuffer;
        onStepsDiscarded?.call(_pendingBuffer);
        _pendingBuffer = 0;
      }
      _isGaitConfirmed = false;
    });
  }

  /// Resets internal buffer state (e.g. at midnight or manual reset)
  void reset() {
    _timeoutTimer?.cancel();
    _pendingBuffer = 0;
    _isGaitConfirmed = false;
    _lastStepTime = null;
    _lastRawBootSteps = -1;
  }

  /// Clean disposal to prevent timer leaks
  void dispose() {
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
  }
}
