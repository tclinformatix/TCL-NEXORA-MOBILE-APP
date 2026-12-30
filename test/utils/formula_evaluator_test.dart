// The formula reader mirrors the ERP's `uom_formula.py`: what it accepts, what
// it refuses, and how it rounds and divides.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/formula_evaluator.dart';

const _variables = {'x', 'qty', 'item_weight', 'item_length'};

double _run(String formula, [Map<String, double> values = const {'x': 10}]) =>
    Formula.parse(formula, variables: _variables).evaluate(values);

Matcher _refuses(String message) => throwsA(
  isA<FormulaException>().having((e) => e.message, 'message', message),
);

void main() {
  group('works out', () {
    for (final (formula, result) in const [
      ('x', 10.0),
      ('42', 42.0),
      ('1.5', 1.5),
      ('.5', 0.5),
      ('5.', 5.0),
      ('1e3', 1000.0),
      ('2.5E-1', 0.25),
      ('x + 2 * 3', 16.0),
      ('(x + 2) * 3', 36.0),
      ('x - 4 - 3', 3.0),
      ('x / 4', 2.5),
      ('x / 2 / 5', 1.0),
      ('-x', -10.0),
      ('+x', 10.0),
      ('--x', 10.0),
      ('2 - -3', 5.0),
      // A sign binds more loosely than a power.
      ('-2 ** 2', -4.0),
      ('(-2) ** 2', 4.0),
      ('x ** 2', 100.0),
      ('x ** 0', 1.0),
      ('2 ** 10', 1024.0),
      ('16 ** 0.5', 4.0),
      ('3 * x ** 2', 300.0),
      // As the server's decimals: towards zero.
      ('7 // 2', 3.0),
      ('-7 // 2', -3.0),
      ('7 % 3', 1.0),
      ('-7 % 2', -1.0),
      ('abs(-x)', 10.0),
      // Halves go to the even neighbour.
      ('round(2.5)', 2.0),
      ('round(3.5)', 4.0),
      ('round(-2.5)', -2.0),
      ('round(2.4)', 2.0),
      ('round(2.6)', 3.0),
      ('min(x, 3)', 3.0),
      ('max(x, 3, 40)', 40.0),
      ('max(min(x, 5), 1)', 5.0),
      ('min(x, 3,)', 3.0),
      ('  x   *   2  ', 20.0),
    ]) {
      test('$formula = $result', () => expect(_run(formula), result));
    }

    test('the item measurements', () {
      expect(
        _run('x * item_weight / item_length', {
          'x': 3,
          'item_weight': 4,
          'item_length': 2,
        }),
        6,
      );
      expect(_run('qty * 2', {'qty': 5}), 10);
    });

    test('and names the variables it uses', () {
      final formula = Formula.parse(
        'max(x, item_weight) + x',
        variables: _variables,
      );
      expect(formula.used, {'x', 'item_weight'});
    });
  });

  group('refuses', () {
    for (final (formula, message) in const [
      ('', 'The formula is empty.'),
      ('   ', 'The formula is empty.'),
      ('x +', 'The formula is incomplete.'),
      ('(x + 1', '")" is missing.'),
      ('x)', 'Unexpected ")" in the formula.'),
      ('x x', 'Unexpected "x" in the formula.'),
      ('2x', 'Unexpected "x" in the formula.'),
      ('* x', 'Unexpected "*" in the formula.'),
      ('x ^ 2', '"^" cannot be used in a formula.'),
      ('x = 2', '"=" cannot be used in a formula.'),
      ('x > 2', '">" cannot be used in a formula.'),
      ('x.value', '"." cannot be used in a formula.'),
      ('"x"', '""" cannot be used in a formula.'),
      ('volume * 2', '"volume" is not a variable.'),
      ('X * 2', '"X" is not a variable.'),
      ('pow(x, 2)', 'Only min, max, abs and round may be called.'),
      ('__import__(1)', 'Only min, max, abs and round may be called.'),
      ('min(x)', 'min() needs at least two values.'),
      ('max()', 'max() needs at least two values.'),
      ('abs()', 'abs() takes one value.'),
      ('abs(x, 2)', 'abs() takes one value.'),
      // The server cannot round to places, and refuses such a formula.
      ('round(x, 2)', 'round() takes one value.'),
      ('x ** x', 'An exponent must be a plain number.'),
      ('x ** -1', 'An exponent must be a plain number.'),
      ('x ** (2)', 'An exponent must be a plain number.'),
      ('x ** 2 ** 2', 'An exponent must be a plain number.'),
      ('x ** 101', 'An exponent may not exceed 100.'),
    ]) {
      test('"$formula"', () {
        expect(
          () => Formula.parse(formula, variables: _variables),
          _refuses(message),
        );
      });
    }

    test('a formula too large for the server', () {
      final long = List.filled(150, 'x').join('+');
      expect(
        () => Formula.parse(long, variables: _variables),
        _refuses('The formula is too complex.'),
      );
    });
  });

  group('cannot be worked out', () {
    for (final (formula, message) in const [
      ('x / 0', 'Division by zero.'),
      ('x // (x - 10)', 'Division by zero.'),
      ('x % 0', 'Division by zero.'),
      ('(x - 10) ** -0', 'An exponent must be a plain number.'),
      ('(-4) ** 0.5', 'The result is not a number.'),
      ('1e308 * x', 'The result is not a number.'),
    ]) {
      test('"$formula"', () => expect(() => _run(formula), _refuses(message)));
    }

    test('without a value for a variable it names', () {
      expect(
        () => _run('x * item_weight'),
        _refuses('"item_weight" has no value.'),
      );
    });
  });
}
