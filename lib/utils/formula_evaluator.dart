import 'dart:math' as math;

/// Why a formula cannot be worked out.
class FormulaException implements Exception {
  final String message;

  const FormulaException(this.message);

  @override
  String toString() => message;
}

/// An algebraic formula in a few named variables, such as `x / item_weight`,
/// read and worked out as the ERP does it (`uom_formula.py`), so a preview
/// agrees with what the server will compute. Nothing is ever executed as code.
///
/// Numbers, the given variables, `+ - * / // % **`, a leading `+` or `-`,
/// brackets and `min`, `max`, `abs`, `round`. As on the server, `//` and `%`
/// round towards zero, `round` goes to the even neighbour, and an exponent must
/// be a plain number.
class Formula {
  static const functions = {'min', 'max', 'abs', 'round'};

  /// The server's limits.
  static const maxExponent = 100;
  static const maxNodes = 200;

  final _Node _root;

  /// The variables the formula names.
  final Set<String> used;

  const Formula._(this._root, this.used);

  /// Reads [text], which may name only [variables].
  factory Formula.parse(String text, {required Set<String> variables}) {
    final parser = _Parser(_tokens(text), variables);
    if (parser.atEnd) throw const FormulaException('The formula is empty.');
    final root = parser.expression();
    if (!parser.atEnd) {
      throw FormulaException('Unexpected "${parser.peek}" in the formula.');
    }
    return Formula._(root, parser.used);
  }

  /// The result with [values] for the variables. Throws when one is missing, on
  /// a division by zero, or when the result is not a number.
  double evaluate(Map<String, double> values) {
    final result = _root(values);
    if (!result.isFinite) {
      throw const FormulaException('The result is not a number.');
    }
    return result;
  }

  /// One part of a formula with the space before it. The groups: a number, a
  /// word, or a sign.
  static final token = RegExp(
    r'\s*(?:'
    r'((?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)'
    r'|([A-Za-z_]\w*)'
    r'|(\*\*|//|[-+*/%(),])'
    r')',
  );

  static List<String> _tokens(String text) {
    final source = text.trimRight();
    final tokens = <String>[];
    var at = 0;
    while (at < source.length) {
      final match = token.matchAsPrefix(source, at);
      if (match == null) {
        final bad = source.substring(at).trimLeft();
        throw FormulaException('"${bad[0]}" cannot be used in a formula.');
      }
      tokens.add(match.group(1) ?? match.group(2) ?? match.group(3)!);
      at = match.end;
    }
    return tokens;
  }
}

typedef _Node = double Function(Map<String, double> values);

class _Parser {
  final List<String> _tokens;
  final Set<String> _variables;
  final used = <String>{};
  int _at = 0;
  int _nodes = 0;

  _Parser(this._tokens, this._variables);

  bool get atEnd => _at >= _tokens.length;
  String? get peek => atEnd ? null : _tokens[_at];

  String _take() {
    if (atEnd) throw const FormulaException('The formula is incomplete.');
    return _tokens[_at++];
  }

  bool _takeIf(String token) {
    if (peek != token) return false;
    _at++;
    return true;
  }

  void _expect(String token) {
    if (!_takeIf(token)) throw FormulaException('"$token" is missing.');
  }

  /// Counted so that a huge formula is refused, as the server refuses it.
  _Node _node(_Node node) {
    if (++_nodes > Formula.maxNodes) {
      throw const FormulaException('The formula is too complex.');
    }
    return node;
  }

  _Node expression() {
    var left = _product();
    while (peek == '+' || peek == '-') {
      final add = _take() == '+';
      final a = left;
      final b = _product();
      left = _node(add ? (v) => a(v) + b(v) : (v) => a(v) - b(v));
    }
    return left;
  }

  _Node _product() {
    var left = _signed();
    while (const {'*', '/', '//', '%'}.contains(peek)) {
      final operator = _take();
      final a = left;
      final b = _signed();
      left = _node(switch (operator) {
        '*' => (v) => a(v) * b(v),
        '/' => (v) => a(v) / _divisor(b(v)),
        '//' => (v) => (a(v) / _divisor(b(v))).truncateToDouble(),
        _ => (v) => a(v).remainder(_divisor(b(v))),
      });
    }
    return left;
  }

  static double _divisor(double value) {
    if (value == 0) throw const FormulaException('Division by zero.');
    return value;
  }

  /// A leading sign binds more loosely than `**`: `-2 ** 2` is -4.
  _Node _signed() {
    if (_takeIf('-')) {
      final operand = _signed();
      return _node((v) => -operand(v));
    }
    if (_takeIf('+')) return _signed();
    return _power();
  }

  _Node _power() {
    final base = _primary();
    if (!_takeIf('**')) return base;
    final exponent = double.tryParse(_take());
    if (exponent == null || peek == '**') {
      throw const FormulaException('An exponent must be a plain number.');
    }
    if (exponent.abs() > Formula.maxExponent) {
      throw const FormulaException('An exponent may not exceed 100.');
    }
    return _node((v) => _raise(base(v), exponent));
  }

  static double _raise(double base, double exponent) {
    if (base == 0 && exponent < 0) {
      throw const FormulaException('Division by zero.');
    }
    var result = 1.0;
    if (exponent == exponent.truncateToDouble()) {
      for (var i = 0; i < exponent.abs(); i++) {
        result *= base;
      }
      return exponent < 0 ? 1 / result : result;
    }
    if (base < 0) {
      throw const FormulaException('The result is not a number.');
    }
    return math.pow(base, exponent).toDouble();
  }

  _Node _primary() {
    final token = _take();
    if (token == '(') {
      final inner = expression();
      _expect(')');
      return inner;
    }
    final number = double.tryParse(token);
    if (number != null && RegExp(r'^[\d.]').hasMatch(token)) {
      return _node((_) => number);
    }
    if (RegExp(r'^[A-Za-z_]').hasMatch(token)) {
      if (peek == '(') return _call(token);
      return _variable(token);
    }
    throw FormulaException('Unexpected "$token" in the formula.');
  }

  _Node _variable(String name) {
    if (!_variables.contains(name)) {
      throw FormulaException('"$name" is not a variable.');
    }
    used.add(name);
    return _node(
      (values) =>
          values[name] ?? (throw FormulaException('"$name" has no value.')),
    );
  }

  _Node _call(String name) {
    if (!Formula.functions.contains(name)) {
      throw const FormulaException(
        'Only min, max, abs and round may be called.',
      );
    }
    _expect('(');
    final args = <_Node>[];
    while (peek != ')') {
      args.add(expression());
      if (!_takeIf(',')) break;
    }
    _expect(')');
    if (name == 'min' || name == 'max') {
      if (args.length < 2) {
        throw FormulaException('$name() needs at least two values.');
      }
      final smallest = name == 'min';
      return _node((v) {
        var result = args.first(v);
        for (final arg in args.skip(1)) {
          final value = arg(v);
          result = smallest ? math.min(result, value) : math.max(result, value);
        }
        return result;
      });
    }
    // The server computes in decimals, which cannot be given a number of
    // places as a second value: it refuses such a formula.
    if (args.length != 1) {
      throw FormulaException('$name() takes one value.');
    }
    final arg = args.single;
    return _node(
      name == 'abs' ? (v) => arg(v).abs() : (v) => _roundToEven(arg(v)),
    );
  }

  static double _roundToEven(double value) {
    final down = value.floorToDouble();
    final fraction = value - down;
    if (fraction != 0.5) return value.roundToDouble();
    return down.remainder(2) == 0 ? down : down + 1;
  }
}
