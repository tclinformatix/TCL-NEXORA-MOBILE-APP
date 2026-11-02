int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// One industry type: the stored `value` ("IT") and its display `label`
/// ("Information Technology").
class IndustryTypeOption {
  final String value;
  final String label;

  const IndustryTypeOption(this.value, this.label);
}

/// Response of `GET /industry/utils/?static=true`. The types arrive as a
/// `{value: label}` map; a `[{value, label}]` list is read too.
class IndustryUtilsResponse {
  final List<IndustryTypeOption> industryTypes;

  const IndustryUtilsResponse({required this.industryTypes});

  factory IndustryUtilsResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['industry_type'];
    final types = <IndustryTypeOption>[];
    if (raw is Map) {
      raw.forEach((key, label) {
        final value = key.toString();
        types.add(IndustryTypeOption(value, label?.toString() ?? value));
      });
    } else if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final value = item['value']?.toString() ?? '';
          if (value.isEmpty) continue;
          types.add(
            IndustryTypeOption(value, item['label']?.toString() ?? value),
          );
        }
      }
    }
    return IndustryUtilsResponse(industryTypes: List.unmodifiable(types));
  }
}

// ── Industry ────────────────────────────────────────────────────────────────

/// An industry as `fetch-all/` (and create / update) sends it.
class IndustryModel {
  final int id;
  final String name;
  final String industryType;
  final String description;

  const IndustryModel({
    required this.id,
    required this.name,
    required this.industryType,
    required this.description,
  });

  factory IndustryModel.fromJson(Map<String, dynamic> json) {
    return IndustryModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      industryType: json['industry_type'] as String? ?? '',
      description: json['description'] as String? ?? '',
    );
  }
}

class IndustryListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<IndustryModel> results;

  const IndustryListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory IndustryListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return IndustryListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(IndustryModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: just the model name and
/// id (the industry's name is not part of it, the caller already has that).
class IndustryHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const IndustryHistoryByIdData({this.modelName, this.recordId});

  factory IndustryHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return IndustryHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
