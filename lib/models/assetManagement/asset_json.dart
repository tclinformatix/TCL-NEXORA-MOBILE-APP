// Reading the ERP's JSON, for the asset models that share its habits: ids as
// numbers or text, decimals as strings, an empty string for nothing.

String assetText(dynamic value) => value?.toString() ?? '';

/// Null for nothing or an empty string.
String? assetOptionalText(dynamic value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

int? assetInt(dynamic value) => int.tryParse(assetText(value));

/// A decimal, which the ERP sends as a string; null when it is not one.
double? assetDouble(dynamic value) => double.tryParse(assetText(value));

Map<String, dynamic> assetMapOf(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// The rows of a list the ERP sends bare or inside `results`.
List<Map<String, dynamic>> assetRowsOf(dynamic value) {
  final rows = value is Map ? value['results'] : value;
  return rows is List
      ? [
          for (final row in rows)
            if (row is Map) Map<String, dynamic>.from(row),
        ]
      : const [];
}
