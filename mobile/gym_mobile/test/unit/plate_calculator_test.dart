import 'package:flutter_test/flutter_test.dart';
import 'package:gym_mobile/features/workouts/widgets/plate_calculator_sheet.dart';

void main() {
  group('Barbell Plate Calculator Unit Tests', () {
    test('calculates correct plates for standard 60kg benchmark (1x 20kg per side)', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 60.0);
      expect(plates, [20.0]);
    });

    test('calculates correct plates for 100kg milestone (1x 25kg + 1x 15kg per side)', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 100.0);
      expect(plates, [25.0, 15.0]);
    });

    test('calculates correct plates for fractional weight 72.5kg (1x 25kg + 1x 1.25kg per side)', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 72.5);
      expect(plates, [25.0, 1.25]);
    });

    test('calculates correct plates for 85kg (1x 25kg + 1x 5kg + 1x 2.5kg per side)', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 85.0);
      expect(plates, [25.0, 5.0, 2.5]);
    });

    test('calculates heavy multi-plate stack for 142.5kg (2x 25kg + 1x 10kg + 1x 1.25kg per side)', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 142.5);
      expect(plates, [25.0, 25.0, 10.0, 1.25]);
    });

    test('returns empty plate list when target weight equals bar weight (20kg)', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 20.0);
      expect(plates, isEmpty);
    });

    test('returns empty plate list when target weight is below bar weight', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 15.0);
      expect(plates, isEmpty);
    });

    test('supports custom bar weight (e.g. 15kg Olympic women bar or EZ curl bar)', () {
      final plates = PlateCalculatorSheet.calculatePlates(targetWeight: 35.0, barWeight: 15.0);
      // (35 - 15) / 2 = 10kg per side
      expect(plates, [10.0]);
    });
  });
}
