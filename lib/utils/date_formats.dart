import 'package:intl/intl.dart';

final Map<String, DateFormat> _cache = {};

/// A shared [DateFormat] for [pattern].
///
/// Making a `DateFormat` parses its pattern and looks up the locale, which adds
/// up when a list makes one per row on every build. Use this inside `build`
/// methods, item builders and the helpers they call.
///
/// Shared, so never call `addPattern` on the result.
DateFormat dateFormat(String pattern) =>
    _cache['${Intl.getCurrentLocale()}|$pattern'] ??= DateFormat(pattern);
