import 'package:flutter_test/flutter_test.dart';

import 'package:baristrator/utils/format_quantity.dart';

void main() {
  group('formatQuantity', () {
    const cases = <({double input, String expected})>[
      // The reported bug: 0.65 must not be rounded to 0.7.
      (input: 0.65, expected: '0.65'),
      (input: 0.7, expected: '0.7'),
      (input: 12.0, expected: '12'),
      (input: 1.333, expected: '1.33'),
      (input: 0.0, expected: '0'),
      (input: -0.65, expected: '-0.65'),
      // Trailing zeros are trimmed rather than padded out to 2 decimals.
      (input: 0.5, expected: '0.5'),
      (input: 20.5, expected: '20.5'),
      (input: 0.05, expected: '0.05'),
      // Rounds below display precision down to a bare zero, not "0.0".
      (input: 0.001, expected: '0'),
    ];

    for (final c in cases) {
      test('formats ${c.input} as "${c.expected}"', () {
        expect(formatQuantity(c.input), c.expected);
      });
    }

    test('asserts on non-finite input', () {
      expect(() => formatQuantity(double.infinity), throwsA(isA<AssertionError>()));
    });
  });
}
