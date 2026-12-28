// Reading the ERP's JSON the way its answers come: ids as numbers or text,
// decimals as strings, an empty string for nothing.

String erpText(dynamic value) => value?.toString() ?? '';

/// Null for nothing or an empty string.
String? erpOptionalText(dynamic value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

int? erpInt(dynamic value) => int.tryParse(erpText(value));

/// A decimal, which the ERP sends as a string; null when it is not one.
double? erpDouble(dynamic value) => double.tryParse(erpText(value));

Map<String, dynamic> erpMapOf(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// The rows of a list the ERP sends bare or inside `results`.
List<Map<String, dynamic>> erpRowsOf(dynamic value) {
  final rows = value is Map ? value['results'] : value;
  return rows is List
      ? [
          for (final row in rows)
            if (row is Map) Map<String, dynamic>.from(row),
        ]
      : const [];
}
