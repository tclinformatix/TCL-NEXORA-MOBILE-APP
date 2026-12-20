final RegExp _trailingZeros = RegExp(r'\.?0+$');

/// [value] with at most [decimals] decimals and no trailing zeros:
/// `4`, `2.5`, `3.25`, `100`.
String trimTrailingZeros(num value, {int decimals = 2}) {
  final text = value.toStringAsFixed(decimals);
  final trimmed = text.contains('.')
      ? text.replaceFirst(_trailingZeros, '')
      : text;
  return trimmed == '-0' ? '0' : trimmed;
}
