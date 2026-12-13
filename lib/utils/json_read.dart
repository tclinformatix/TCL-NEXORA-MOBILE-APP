/// Tolerant reads of one value of a server answer.
///
/// A field the server leaves out, sends as null, or sends in a neighbouring
/// shape (a number as a string, an int where a double is declared) falls back
/// to an empty value instead of throwing a `TypeError` out of `fromJson`.
library;

String jsonString(Object? value, [String fallback = '']) =>
    value == null ? fallback : value.toString();

int jsonInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.toInt() ?? fallback;
  }
  return fallback;
}

int? jsonIntOrNull(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.toInt();
  }
  return null;
}

double jsonDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

double? jsonDoubleOrNull(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

num jsonNum(Object? value, [num fallback = 0]) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value) ?? fallback;
  return fallback;
}

bool jsonBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    switch (value.toLowerCase()) {
      case 'true' || '1' || 'yes':
        return true;
      case 'false' || '0' || 'no':
        return false;
    }
  }
  return fallback;
}

List<dynamic> jsonList(Object? value) => value is List ? value : const [];

/// The maps of a list, skipping anything else in it.
Iterable<Map<String, dynamic>> jsonMaps(Object? value) =>
    jsonList(value).whereType<Map>().map(Map<String, dynamic>.from);

Map<String, dynamic> jsonMap(Object? value) => value is Map<String, dynamic>
    ? value
    : value is Map
    ? Map<String, dynamic>.from(value)
    : <String, dynamic>{};

Map<String, dynamic>? jsonMapOrNull(Object? value) =>
    value is Map ? jsonMap(value) : null;

DateTime? jsonDateOrNull(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString());

/// A date the model requires; an unreadable one is the epoch, which no list
/// will mistake for a real record's date.
DateTime jsonDate(Object? value) =>
    jsonDateOrNull(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
