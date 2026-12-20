class ReportFilterOption {
  final Object id;
  final String name;
  final String? code;

  /// On an ERP company, the HRM company it mirrors.
  final String? referenceId;

  const ReportFilterOption({
    required this.id,
    required this.name,
    required this.code,
    this.referenceId,
  });

  /// HR's employee names already end in their code, as `Name (CODE)`.
  String get displayName =>
      code == null || code!.isEmpty || name.contains('($code)')
      ? name
      : '$code — $name';

  /// Utils options are `{id, name}`, lookup results `{id, label}` and ERP
  /// companies `{id, reference_id, company_name}`.
  factory ReportFilterOption.fromJson(Map<String, dynamic> json) {
    return ReportFilterOption(
      id: json['id'] ?? '',
      name: _asString(json['label'] ?? json['name'] ?? json['company_name']),
      code: _asNullableString(json['code']),
      referenceId: _asNullableString(json['reference_id']),
    );
  }
}

class ReportUtilsResponse {
  final Map<String, List<ReportFilterOption>> optionsBySource;

  const ReportUtilsResponse({required this.optionsBySource});

  factory ReportUtilsResponse.fromJson(Map<String, dynamic> json) {
    final result = <String, List<ReportFilterOption>>{};
    for (final entry in json.entries) {
      final value = entry.value;
      if (value is! List) continue;
      result[entry.key] = value
          .whereType<Map>()
          .map(
            (item) => ReportFilterOption.fromJson(item.cast<String, dynamic>()),
          )
          .toList(growable: false);
    }
    return ReportUtilsResponse(optionsBySource: result);
  }
}

class ReportPreviewResponse {
  final String report;
  final String companyName;
  final String subTitle;
  final String fileName;
  final List<ReportSection> sections;
  final int page;
  final int pageSize;
  final int totalCount;
  final int totalPages;
  final bool hasNext;

  const ReportPreviewResponse({
    required this.report,
    required this.companyName,
    required this.subTitle,
    required this.fileName,
    required this.sections,
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.totalPages,
    required this.hasNext,
  });

  /// The table the server sends page by page: the first one. Any other section
  /// always comes whole.
  ReportSection? get detail =>
      sections.where((section) => section.kind == 'table').firstOrNull;

  factory ReportPreviewResponse.fromJson(Map<String, dynamic> json) {
    return ReportPreviewResponse(
      report: _asString(json['report'], 'Report'),
      companyName: _asString(json['company_name']),
      subTitle: _asString(json['sub_title']),
      fileName: _asString(json['file_name'], 'report'),
      sections: _mapList(json['sections'], ReportSection.fromJson),
      page: _asInt(json['page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      totalCount: _asInt(json['total_count']),
      totalPages: _asInt(json['total_pages'], 1),
      hasNext: json['has_next'] == true,
    );
  }
}

class ReportSection {
  final String kind;
  final String header;
  final List<ReportCardMetric> items;
  final Map<String, dynamic> data;
  final List<Map<String, dynamic>> rows;
  final List<ReportColumn> columns;
  final ReportChartDefinition? chart;
  final String? shareColumn;
  final Map<String, dynamic> totals;

  /// [totals] worked out by the server over the whole report, not only the rows
  /// sent. Null from a server that does not send them.
  final Map<String, dynamic>? resolvedTotals;
  final bool serial;
  final bool repeatHeader;
  final bool grouped;
  final String text;

  const ReportSection({
    required this.kind,
    required this.header,
    required this.items,
    required this.data,
    required this.rows,
    required this.columns,
    required this.chart,
    required this.shareColumn,
    required this.totals,
    this.resolvedTotals,
    required this.serial,
    required this.repeatHeader,
    required this.grouped,
    required this.text,
  });

  factory ReportSection.fromJson(Map<String, dynamic> json) {
    return ReportSection(
      kind: _asString(json['kind']).toLowerCase(),
      header: _asString(json['header']),
      items: _mapList(json['items'], ReportCardMetric.fromJson),
      data: _asMap(json['data']),
      rows: _mapRows(json['rows']),
      columns: _mapList(json['columns'], ReportColumn.fromJson),
      chart: json['chart'] is Map
          ? ReportChartDefinition.fromJson(
              (json['chart'] as Map).cast<String, dynamic>(),
            )
          : null,
      shareColumn: _asNullableString(json['share_column']),
      totals: _asMap(json['totals']),
      resolvedTotals: json['resolved_totals'] is Map
          ? _asMap(json['resolved_totals'])
          : null,
      serial: json['serial'] == true,
      repeatHeader: json['repeat_header'] == true,
      grouped: json['grouped'] == true,
      text: _asString(json['text']),
    );
  }
}

class ReportCardMetric {
  final String label;
  final dynamic value;
  final String? color;
  final String format;

  const ReportCardMetric({
    required this.label,
    required this.value,
    required this.color,
    required this.format,
  });

  factory ReportCardMetric.fromJson(Map<String, dynamic> json) {
    return ReportCardMetric(
      label: _asString(json['label']),
      value: json['value'],
      color: _asNullableString(json['color']),
      format: _asString(json['fmt'], 'text'),
    );
  }
}

class ReportColumn {
  final String key;
  final String label;
  final String format;
  final String align;

  const ReportColumn({
    required this.key,
    required this.label,
    required this.format,
    required this.align,
  });

  factory ReportColumn.fromJson(Map<String, dynamic> json) {
    return ReportColumn(
      key: _asString(json['key']),
      label: _asString(json['label']),
      format: _asString(json['fmt'], 'text'),
      align: _asString(json['align'], 'left'),
    );
  }
}

class ReportChartDefinition {
  final String kind;
  final String labelColumn;
  final String valueColumn;
  final String title;
  final List<dynamic> series;
  final num? size;

  const ReportChartDefinition({
    required this.kind,
    required this.labelColumn,
    required this.valueColumn,
    required this.title,
    required this.series,
    required this.size,
  });

  factory ReportChartDefinition.fromJson(Map<String, dynamic> json) {
    return ReportChartDefinition(
      kind: _asString(json['kind']).toLowerCase(),
      labelColumn: _asString(json['label_column']),
      valueColumn: _asString(json['value_column']),
      title: _asString(json['title'], 'Chart'),
      series: json['series'] is List
          ? List<dynamic>.unmodifiable(json['series'] as List)
          : const [],
      size: json['size'] is num ? json['size'] as num : null,
    );
  }
}

List<T> _mapList<T>(dynamic value, T Function(Map<String, dynamic>) parser) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((item) => parser(item.cast<String, dynamic>()))
      .toList(growable: false);
}

List<Map<String, dynamic>> _mapRows(dynamic value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map(
        (row) => Map<String, dynamic>.unmodifiable(row.cast<String, dynamic>()),
      )
      .toList(growable: false);
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return const {};
}

String _asString(dynamic value, [String fallback = '']) {
  final parsed = value?.toString().trim() ?? '';
  return parsed.isEmpty ? fallback : parsed;
}

String? _asNullableString(dynamic value) {
  final parsed = _asString(value);
  return parsed.isEmpty ? null : parsed;
}

int _asInt(dynamic value, [int fallback = 0]) {
  return value is int
      ? value
      : int.tryParse(value?.toString() ?? '') ?? fallback;
}
