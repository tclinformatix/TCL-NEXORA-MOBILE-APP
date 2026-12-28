class ReportCatalogueResponse {
  final List<ReportCatalogueGroup> groups;
  final int reportCount;

  const ReportCatalogueResponse({
    required this.groups,
    required this.reportCount,
  });

  factory ReportCatalogueResponse.fromJson(Map<String, dynamic> json) {
    final groups = _mapList(
      json['groups'],
      ReportCatalogueGroup.fromJson,
    );
    return ReportCatalogueResponse(
      groups: groups,
      reportCount: _asInt(
        json['report_count'],
        groups.fold<int>(0, (count, group) => count + group.reports.length),
      ),
    );
  }
}

class ReportCatalogueGroup {
  final String key;
  final String label;
  final String description;
  final String? icon;
  final List<ReportCatalogueItem> reports;

  const ReportCatalogueGroup({
    required this.key,
    required this.label,
    required this.description,
    required this.icon,
    required this.reports,
  });

  factory ReportCatalogueGroup.fromJson(Map<String, dynamic> json) {
    return ReportCatalogueGroup(
      key: _asString(json['key']),
      label: _asString(json['label'], 'Reports'),
      description: _asString(json['description']),
      icon: _asNullableString(json['icon']),
      reports: _mapList(json['reports'], ReportCatalogueItem.fromJson),
    );
  }
}

class ReportCatalogueItem {
  final String slug;
  final String group;
  final String title;
  final String subtitle;
  final String description;
  final String? icon;
  final String orientation;
  final List<ReportFilterDefinition> filters;

  const ReportCatalogueItem({
    required this.slug,
    required this.group,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.orientation,
    required this.filters,
  });

  bool get hasSearchFilter => filters.any(
    (filter) => filter.key == 'search' && filter.type == 'text',
  );

  factory ReportCatalogueItem.fromJson(Map<String, dynamic> json) {
    return ReportCatalogueItem(
      slug: _asString(json['slug']),
      group: _asString(json['group']),
      title: _asString(json['title'], 'Untitled report'),
      subtitle: _asString(json['subtitle']),
      description: _asString(json['description']),
      icon: _asNullableString(json['icon']),
      orientation: _asString(json['orientation'], 'portrait'),
      filters: _mapList(json['filters'], ReportFilterDefinition.fromJson),
    );
  }
}

class ReportFilterDefinition {
  final String key;
  final String label;
  final String type;
  final String? source;
  final String? placeholder;

  /// Initial state of a `boolean` filter; unused by other filter types.
  final bool defaultValue;

  /// The report can't run until this filter has a value.
  final bool isRequired;

  /// What a `date` filter starts at, `yyyy-MM-dd`.
  final String? defaultDate;

  /// A `select` whose options are searched on the server, a page at a time,
  /// from the lookup at [lookupPath] instead of coming with the utils.
  final bool isRemote;
  final String? lookupPath;

  /// Key of the filter that has to be chosen before this one can be.
  final String? dependsOn;

  /// Query parameter that carries [dependsOn]'s value to this filter's options.
  final String? dependsOnParam;

  const ReportFilterDefinition({
    required this.key,
    required this.label,
    required this.type,
    required this.source,
    required this.placeholder,
    this.defaultValue = false,
    this.isRequired = false,
    this.defaultDate,
    this.isRemote = false,
    this.lookupPath,
    this.dependsOn,
    this.dependsOnParam,
  });

  factory ReportFilterDefinition.fromJson(Map<String, dynamic> json) {
    final type = _asString(json['type'], 'text').toLowerCase();
    final dependsOn = _asNullableString(json['dependsOn']);
    return ReportFilterDefinition(
      key: _asString(json['key']),
      label: _asString(json['label']),
      type: type,
      source: _asNullableString(json['source']),
      placeholder: _asNullableString(json['placeholder']),
      defaultValue: _asBool(json['default']),
      isRequired: _asBool(json['required']),
      defaultDate: type == 'date' ? _asNullableString(json['default']) : null,
      isRemote: _asBool(json['remote']),
      lookupPath: _asNullableString(json['lookupPath']),
      dependsOn: dependsOn,
      dependsOnParam: _asNullableString(json['dependsOnParam']) ?? dependsOn,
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

String _asString(dynamic value, [String fallback = '']) {
  final parsed = value?.toString().trim() ?? '';
  return parsed.isEmpty ? fallback : parsed;
}

String? _asNullableString(dynamic value) {
  final parsed = value?.toString().trim() ?? '';
  return parsed.isEmpty ? null : parsed;
}

bool _asBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return switch (value?.toString().trim().toLowerCase()) {
    'true' || '1' => true,
    'false' || '0' => false,
    _ => fallback,
  };
}

int _asInt(dynamic value, [int fallback = 0]) {
  return value is int ? value : int.tryParse(value?.toString() ?? '') ?? fallback;
}
