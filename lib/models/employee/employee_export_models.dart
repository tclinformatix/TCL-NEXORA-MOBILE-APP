import 'employee_common_models.dart';

/// The report type that lets the user pick the columns.
const String employeeCustomReportType = 'employee_custom';

/// The report every export starts on.
const String employeeDefaultReportType = 'employee_summary';

enum EmployeeExportFormat {
  pdf('pdf', 'pdf', 'PDF'),
  excel('excel', 'xlsx', 'Excel');

  /// The `export_format` the backend reads.
  final String apiValue;
  final String extension;
  final String label;

  const EmployeeExportFormat(this.apiValue, this.extension, this.label);
}

/// One selectable column of the custom report (`"employee_bank_information.bank_name"`).
class EmployeeCustomColumn {
  final String key;
  final String label;

  const EmployeeCustomColumn({required this.key, required this.label});

  factory EmployeeCustomColumn.fromJson(Map<String, dynamic> json) {
    return EmployeeCustomColumn(
      key: employeeString(json['key']),
      label: employeeString(json['label']),
    );
  }
}

/// The columns of one employee table ("Employee Bank Information").
class EmployeeCustomColumnGroup {
  final String key;
  final String label;
  final List<EmployeeCustomColumn> columns;

  const EmployeeCustomColumnGroup({
    required this.key,
    required this.label,
    required this.columns,
  });

  factory EmployeeCustomColumnGroup.fromJson(Map<String, dynamic> json) {
    final columns = json['columns'];
    return EmployeeCustomColumnGroup(
      key: employeeString(json['key']),
      label: employeeString(json['label']),
      columns: columns is List
          ? columns
                .whereType<Map<String, dynamic>>()
                .map(EmployeeCustomColumn.fromJson)
                .toList(growable: false)
          : const [],
    );
  }

  /// "Employee Bank Information" → "Bank Information", the picker's section name.
  String get shortLabel => label.replaceFirst(RegExp(r'^Employee '), '');
}

/// `export_custom_columns` of the export utils.
class EmployeeCustomColumnOptions {
  final int maxColumns;

  /// The columns every custom report starts with (named, not selectable).
  final List<String> fixedColumns;
  final List<EmployeeCustomColumnGroup> groups;

  const EmployeeCustomColumnOptions({
    this.maxColumns = 10,
    this.fixedColumns = const [],
    this.groups = const [],
  });

  static const EmployeeCustomColumnOptions empty =
      EmployeeCustomColumnOptions();

  factory EmployeeCustomColumnOptions.fromJson(dynamic json) {
    final map = employeeMap(json);
    final fixed = map['fixed_columns'];
    final groups = map['groups'];
    return EmployeeCustomColumnOptions(
      maxColumns: employeeInt(map['max_columns'], 10),
      fixedColumns: fixed is List
          ? fixed.map((e) => e.toString()).toList(growable: false)
          : const [],
      groups: groups is List
          ? groups
                .whereType<Map<String, dynamic>>()
                .map(EmployeeCustomColumnGroup.fromJson)
                .toList(growable: false)
          : const [],
    );
  }

  /// The label and section of a column key, for the chips of the chosen ones.
  EmployeeCustomColumn? column(String key) {
    for (final group in groups) {
      for (final column in group.columns) {
        if (column.key == key) return column;
      }
    }
    return null;
  }

  String? groupLabelOf(String key) {
    for (final group in groups) {
      if (group.columns.any((c) => c.key == key)) return group.shortLabel;
    }
    return null;
  }
}

/// `employee-basic-utils/?export_type=true&company_id=…`.
class EmployeeExportOptions {
  /// Report type key → label.
  final Map<String, String> reportTypes;
  final EmployeeCustomColumnOptions customColumns;

  const EmployeeExportOptions({
    required this.reportTypes,
    this.customColumns = EmployeeCustomColumnOptions.empty,
  });

  factory EmployeeExportOptions.fromJson(Map<String, dynamic> json) {
    return EmployeeExportOptions(
      reportTypes: employeeLabelMap(json['export_report_types']),
      customColumns: EmployeeCustomColumnOptions.fromJson(
        json['export_custom_columns'],
      ),
    );
  }
}

/// Everything `export-report/` is asked for. Empty scope lists mean "all".
class EmployeeExportRequest {
  final int companyId;
  final String reportType;
  final EmployeeExportFormat format;

  /// Column keys, in the order they are picked (the custom report only).
  final List<String> columns;
  final List<int> locationIds;
  final List<int> departmentIds;
  final List<String> statuses;
  final DateTime? hiringStartDate;
  final DateTime? hiringEndDate;

  const EmployeeExportRequest({
    required this.companyId,
    required this.reportType,
    required this.format,
    this.columns = const [],
    this.locationIds = const [],
    this.departmentIds = const [],
    this.statuses = const [],
    this.hiringStartDate,
    this.hiringEndDate,
  });

  bool get isCustom => reportType == employeeCustomReportType;

  Map<String, String> toQuery() {
    final start = hiringStartDate;
    final end = hiringEndDate;
    return {
      'company_id': '$companyId',
      'report_type': reportType,
      'export_format': format.apiValue,
      if (isCustom && columns.isNotEmpty) 'columns': columns.join(','),
      if (locationIds.isNotEmpty) 'location_ids': locationIds.join(','),
      if (departmentIds.isNotEmpty) 'department_ids': departmentIds.join(','),
      if (statuses.isNotEmpty) 'statuses': statuses.join(','),
      if (start != null) 'hiring_start_date': employeeApiDate(start),
      if (end != null) 'hiring_end_date': employeeApiDate(end),
    };
  }

  /// `employee_summary_2026-10-26.pdf` — the name the file is saved under.
  String fileName(DateTime today) =>
      '${reportType}_${employeeApiDate(today)}.${format.extension}';
}
