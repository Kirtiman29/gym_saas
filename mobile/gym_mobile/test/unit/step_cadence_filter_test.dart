import 'package:flutter_test/flutter_test.dart';
import 'package:gym_mobile/core/services/step_cadence_filter.dart';

void main() {
  group('StepCadenceFilter Anti-Shake & Biomechanics Unit Tests', () {
    test('filters out brief hand shakes (1-4 steps) followed by pause', () {
      int confirmedSteps = 0;
      int discardedSteps = 0;

      final filter = StepCadenceFilter(
        kThreshold: 7,
        maxCadenceHz: 3.6,
        timeoutDuration: const Duration(milliseconds: 2000),
        onStepsConfirmed: (steps) => confirmedSteps += steps,
        onStepsDiscarded: (steps) => discardedSteps += steps,
      );

      var time = DateTime(2026, 11, 4, 10, 0, 0);

      // Initial event: baseline 1000 boot steps
      filter.processHardwareStepEvent(1000, time);
      expect(confirmedSteps, 0);

      // User shakes hand 4 times at 450ms intervals
      for (int i = 1; i <= 4; i++) {
        time = time.add(const Duration(milliseconds: 450));
        filter.processHardwareStepEvent(1000 + i, time);
      }

      // Steps are in pending buffer, not yet confirmed
      expect(confirmedSteps, 0);
      expect(filter.pendingBuffer, 4);

      // User stops shaking hand for 3 seconds (timeout exceeded)
      time = time.add(const Duration(milliseconds: 3000));
      filter.processHardwareStepEvent(1004, time);

      // 4 steps must be discarded as false hand gestures!
      expect(confirmedSteps, 0);
      expect(filter.pendingBuffer, 0);
      expect(filter.totalDiscardedNoise, 4);

      filter.dispose();
    });

    test('confirms continuous walking of 7+ steps and commits all buffer steps', () {
      int confirmedSteps = 0;
      int discardedSteps = 0;

      final filter = StepCadenceFilter(
        kThreshold: 7,
        maxCadenceHz: 3.6,
        timeoutDuration: const Duration(milliseconds: 2000),
        onStepsConfirmed: (steps) => confirmedSteps += steps,
        onStepsDiscarded: (steps) => discardedSteps += steps,
      );

      var time = DateTime(2026, 11, 4, 10, 0, 0);
      filter.processHardwareStepEvent(2000, time);

      // User takes 10 real walking steps at 500ms intervals (2.0 Hz regular cadence)
      for (int i = 1; i <= 10; i++) {
        time = time.add(const Duration(milliseconds: 500));
        filter.processHardwareStepEvent(2000 + i, time);
      }

      // Gait must be confirmed and all 10 steps committed
      expect(filter.isGaitConfirmed, isTrue);
      expect(confirmedSteps, 10);
      expect(discardedSteps, 0);
      expect(filter.pendingBuffer, 0);

      filter.dispose();
    });

    test('rejects unnatural high-frequency violent shaking (> 3.6 Hz)', () {
      int confirmedSteps = 0;
      int discardedSteps = 0;

      final filter = StepCadenceFilter(
        kThreshold: 7,
        maxCadenceHz: 3.6,
        timeoutDuration: const Duration(milliseconds: 2000),
        onStepsConfirmed: (steps) => confirmedSteps += steps,
        onStepsDiscarded: (steps) => discardedSteps += steps,
      );

      var time = DateTime(2026, 11, 4, 10, 0, 0);
      filter.processHardwareStepEvent(3000, time);

      // Violently shaking phone: 6 steps in 150ms (rate = 40 Hz >> 3.6 Hz)
      time = time.add(const Duration(milliseconds: 150));
      filter.processHardwareStepEvent(3006, time);

      expect(confirmedSteps, 0);
      expect(discardedSteps, 6);
      expect(filter.totalDiscardedNoise, 6);

      filter.dispose();
    });

    test('accepts large background walking batch (>= 15 steps) immediately', () {
      int confirmedSteps = 0;

      final filter = StepCadenceFilter(
        kThreshold: 7,
        maxCadenceHz: 3.6,
        timeoutDuration: const Duration(milliseconds: 2000),
        onStepsConfirmed: (steps) => confirmedSteps += steps,
      );

      var time = DateTime(2026, 11, 4, 10, 0, 0);
      filter.processHardwareStepEvent(4000, time);

      // Large jump: 150 steps walked with screen locked in pocket
      time = time.add(const Duration(minutes: 5));
      filter.processHardwareStepEvent(4150, time);

      expect(confirmedSteps, 150);
      expect(filter.isGaitConfirmed, isTrue);

      filter.dispose();
    });

    test('accepts realistic Android HAL batched sensor events with custom batchThreshold', () {
      int confirmedSteps = 0;

      final filter = StepCadenceFilter(
        kThreshold: 4,
        maxCadenceHz: 4.5,
        timeoutDuration: const Duration(milliseconds: 6000),
        batchThreshold: 3,
        onStepsConfirmed: (steps) => confirmedSteps += steps,
      );

      var time = DateTime(2026, 11, 4, 10, 0, 0);
      filter.processHardwareStepEvent(5000, time);

      // Android sensor delivers 5 steps after 3.5 seconds of batching delay
      time = time.add(const Duration(milliseconds: 3500));
      filter.processHardwareStepEvent(5005, time);

      // Must be immediately accepted and gait confirmed
      expect(confirmedSteps, 5);
      expect(filter.isGaitConfirmed, isTrue);

      // Next batch of 4 steps arrives 2.8 seconds later
      time = time.add(const Duration(milliseconds: 2800));
      filter.processHardwareStepEvent(5009, time);

      expect(confirmedSteps, 9);
      expect(filter.isGaitConfirmed, isTrue);

      filter.dispose();
    });
  });
}
