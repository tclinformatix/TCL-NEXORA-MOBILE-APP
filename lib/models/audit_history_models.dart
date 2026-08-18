class AuditHistoryResponse {
  final String? modelName;
  final String? modelType;
  final int? totalChanges;
  final int? totalInstancesAffected;
  final List<HistoryYear> history;

  const AuditHistoryResponse({
    required this.modelName,
    required this.modelType,
    required this.totalChanges,
    required this.totalInstancesAffected,
    required this.history,
  });

  factory AuditHistoryResponse.fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) {
      return const AuditHistoryResponse(
        modelName: null,
        modelType: null,
        totalChanges: null,
        totalInstancesAffected: null,
        history: [],
      );
    }

    final parsedHistory = HistoryYear.listFromHistoryJson(json['history']);

    return AuditHistoryResponse(
      modelName: json['model_name']?.toString(),
      modelType: json['model_type']?.toString(),
      totalChanges: asInt(json['total_changes']),
      totalInstancesAffected: asInt(json['total_instances_affected']),
      history: parsedHistory,
    );
  }

  static int? asInt(dynamic v) {
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }
}

class HistoryYear {
  final String year;
  final List<HistoryMonth> months;

  const HistoryYear({
    required this.year,
    required this.months,
  });

  static List<HistoryYear> listFromHistoryJson(dynamic historyRaw) {
    if (historyRaw is! Map) return const [];

    final List<HistoryYear> years = [];
    for (final yearEntry in historyRaw.entries) {
      final yearKey = yearEntry.key?.toString();
      final monthsRaw = yearEntry.value;
      if (yearKey == null || monthsRaw is! Map) continue;
      years.add(
        HistoryYear(
          year: yearKey,
          months: HistoryMonth.listFromMonthsJson(monthsRaw),
        ),
      );
    }

    years.sort((a, b) {
      final ay = int.tryParse(a.year) ?? -1;
      final by = int.tryParse(b.year) ?? -1;
      return by.compareTo(ay);
    });
    return years;
  }

  int get totalEntries {
    int total = 0;
    for (final m in months) {
      total += m.totalEntries;
    }
    return total;
  }
}

class HistoryMonth {
  final String month;
  final List<HistoryDate> dates;

  const HistoryMonth({
    required this.month,
    required this.dates,
  });

  static List<HistoryMonth> listFromMonthsJson(dynamic monthsRaw) {
    if (monthsRaw is! Map) return const [];

    final List<HistoryMonth> months = [];
    for (final monthEntry in monthsRaw.entries) {
      final monthKey = monthEntry.key?.toString();
      final datesRaw = monthEntry.value;
      if (monthKey == null || datesRaw is! Map) continue;
      months.add(
        HistoryMonth(
          month: monthKey,
          dates: HistoryDate.listFromDatesJson(datesRaw),
        ),
      );
    }

    months.sort((a, b) => _monthIndex(b.month).compareTo(_monthIndex(a.month)));
    return months;
  }

  static int _monthIndex(String name) {
    return switch (name.toLowerCase()) {
      'january' => 1,
      'february' => 2,
      'march' => 3,
      'april' => 4,
      'may' => 5,
      'june' => 6,
      'july' => 7,
      'august' => 8,
      'september' => 9,
      'october' => 10,
      'november' => 11,
      'december' => 12,
      _ => 0,
    };
  }

  int get totalEntries {
    int total = 0;
    for (final d in dates) {
      total += d.entries.length;
    }
    return total;
  }
}

class HistoryDate {
  final String date;
  final List<AuditHistoryEntry> entries;

  const HistoryDate({
    required this.date,
    required this.entries,
  });

  static List<HistoryDate> listFromDatesJson(dynamic datesRaw) {
    if (datesRaw is! Map) return const [];

    final List<HistoryDate> dates = [];
    for (final dateEntry in datesRaw.entries) {
      final dateKey = dateEntry.key?.toString();
      final entriesRaw = dateEntry.value;
      if (dateKey == null || entriesRaw is! List) continue;

      final parsedEntries = entriesRaw
          .whereType<Map<String, dynamic>>()
          .map(AuditHistoryEntry.fromJson)
          .toList(growable: false);

      dates.add(HistoryDate(date: dateKey, entries: parsedEntries));
    }

    int asInt(String s) => int.tryParse(s) ?? -1;
    dates.sort((a, b) => asInt(b.date).compareTo(asInt(a.date)));
    return dates;
  }
}

class AuditHistoryEntry {
  final String? id;
  final String? objectId;
  final String? recordId;
  final String? objectDisplay;
  final String? time;
  final DateTime? timestamp;
  final String? action;
  final String? actionDisplay;
  final String? actionType;
  final String? performedBy;
  final String? description;
  final String? userType;
  final String? ipAddress;
  final List<AuditHistoryChange> changesMade;
  final int? changesCount;
  final String? operation;
  final String? summary;

  const AuditHistoryEntry({
    required this.id,
    required this.objectId,
    required this.recordId,
    required this.objectDisplay,
    required this.time,
    required this.timestamp,
    required this.action,
    required this.actionDisplay,
    required this.actionType,
    required this.performedBy,
    required this.description,
    required this.userType,
    required this.ipAddress,
    required this.changesMade,
    required this.changesCount,
    required this.operation,
    required this.summary,
  });

  factory AuditHistoryEntry.fromJson(Map<String, dynamic> json) {
    final changesRaw = json['changes_made'];

    return AuditHistoryEntry(
      id: json['id']?.toString(),
      objectId: json['object_id']?.toString(),
      recordId: json['record_id']?.toString(),
      objectDisplay: json['object_display']?.toString(),
      time: json['time']?.toString(),
      timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? ''),
      action: json['action']?.toString(),
      actionDisplay: json['action_display']?.toString(),
      actionType: json['action_type']?.toString(),
      performedBy: json['performed_by']?.toString(),
      description: json['description']?.toString(),
      userType: json['user_type']?.toString(),
      ipAddress: json['ip_address']?.toString(),
      changesMade: changesRaw is List
          ? changesRaw
          .whereType<Map<String, dynamic>>()
          .map(AuditHistoryChange.fromJson)
          .toList(growable: false)
          : const [],
      changesCount: AuditHistoryResponse.asInt(json['changes_count']),
      operation: json['operation']?.toString(),
      summary: json['summary']?.toString(),
    );
  }
}

class AuditHistoryByIdEntry {
  final String? id;
  final DateTime? timestamp;
  final String? action;
  final String? actionType;
  final String? performedBy;
  final String? userType;
  final String? description;
  final String? ipAddress;
  final List<AuditHistoryChange> changesMade;
  final int? changesCount;
  final String? summary;

  const AuditHistoryByIdEntry({
    required this.id,
    required this.timestamp,
    required this.action,
    required this.actionType,
    required this.performedBy,
    required this.userType,
    required this.description,
    required this.ipAddress,
    required this.changesMade,
    required this.changesCount,
    required this.summary,
  });

  factory AuditHistoryByIdEntry.fromJson(Map<String, dynamic> json) {
    final changesRaw = json['changes_made'];
    return AuditHistoryByIdEntry(
      id: json['id']?.toString(),
      timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? ''),
      action: json['action']?.toString(),
      actionType: json['action_type']?.toString(),
      performedBy: json['performed_by']?.toString(),
      userType: json['user_type']?.toString(),
      description: json['description']?.toString(),
      ipAddress: json['ip_address']?.toString(),
      changesMade: changesRaw is List
          ? changesRaw
          .whereType<Map<String, dynamic>>()
          .map(AuditHistoryChange.fromJson)
          .toList(growable: false)
          : const [],
      changesCount: AuditHistoryResponse.asInt(json['changes_count']),
      summary: json['summary']?.toString(),
    );
  }
}

class AuditHistoryChange {
  final String? field;
  final String? fieldName;
  final String? oldValue;
  final String? newValue;
  final String? display;

  const AuditHistoryChange({
    required this.field,
    required this.fieldName,
    required this.oldValue,
    required this.newValue,
    required this.display,
  });

  factory AuditHistoryChange.fromJson(Map<String, dynamic> json) {
    return AuditHistoryChange(
      field: json['field']?.toString(),
      fieldName: json['field_name']?.toString(),
      oldValue: json['old_value']?.toString(),
      newValue: json['new_value']?.toString(),
      display: json['display']?.toString(),
    );
  }
}

/// Level-based cascading audit history response (year -> month -> date -> entries).
///
/// A single endpoint returns a different shape depending on which of
/// `year`/`month`/`date` were passed as query params; this model covers all
/// four shapes since only the fields relevant to the requested level are populated.
class AuditHistoryMonthOption {
  final int month;
  final String monthName;

  const AuditHistoryMonthOption({
    required this.month,
    required this.monthName,
  });

  factory AuditHistoryMonthOption.fromJson(Map<String, dynamic> json) {
    return AuditHistoryMonthOption(
      month: AuditHistoryResponse.asInt(json['month']) ?? 0,
      monthName: json['month_name']?.toString() ?? '',
    );
  }
}

class AuditHistoryLevelResponse {
  final String? modelName;
  final String? modelType;
  final String? level;
  final List<String> years;
  final String? year;
  final List<AuditHistoryMonthOption> months;
  final String? month;
  final String? monthName;
  final List<String> dates;
  final String? date;
  final int? totalChanges;
  final int? totalInstancesAffected;
  final List<AuditHistoryEntry> history;

  const AuditHistoryLevelResponse({
    required this.modelName,
    required this.modelType,
    required this.level,
    required this.years,
    required this.year,
    required this.months,
    required this.month,
    required this.monthName,
    required this.dates,
    required this.date,
    required this.totalChanges,
    required this.totalInstancesAffected,
    required this.history,
  });

  factory AuditHistoryLevelResponse.fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) {
      return const AuditHistoryLevelResponse(
        modelName: null,
        modelType: null,
        level: null,
        years: [],
        year: null,
        months: [],
        month: null,
        monthName: null,
        dates: [],
        date: null,
        totalChanges: null,
        totalInstancesAffected: null,
        history: [],
      );
    }

    final yearsRaw = json['years'];
    final monthsRaw = json['months'];
    final datesRaw = json['dates'];
    final historyRaw = json['history'];

    return AuditHistoryLevelResponse(
      modelName: json['model_name']?.toString(),
      modelType: json['model_type']?.toString(),
      level: json['level']?.toString(),
      years: yearsRaw is List
          ? yearsRaw.map((e) => e.toString()).toList(growable: false)
          : const [],
      year: json['year']?.toString(),
      months: monthsRaw is List
          ? monthsRaw
              .whereType<Map<String, dynamic>>()
              .map(AuditHistoryMonthOption.fromJson)
              .toList(growable: false)
          : const [],
      month: json['month']?.toString(),
      monthName: json['month_name']?.toString(),
      dates: datesRaw is List
          ? datesRaw.map((e) => e.toString()).toList(growable: false)
          : const [],
      date: json['date']?.toString(),
      totalChanges: AuditHistoryResponse.asInt(json['total_changes']),
      totalInstancesAffected: AuditHistoryResponse.asInt(json['total_instances_affected']),
      history: historyRaw is List
          ? historyRaw
              .whereType<Map<String, dynamic>>()
              .map(AuditHistoryEntry.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}

class AuditHistoryByIdResponse<T> {
  final T? moduleData;
  final int? totalChanges;
  final List<AuditHistoryByIdEntry> history;
  final DateTime? createdAt;
  final String? createdBy;
  final String? createdByType;
  final DateTime? lastModifiedAt;
  final String? lastModifiedBy;
  final String? lastModifiedByType;
  final String? message;

  const AuditHistoryByIdResponse({
    required this.moduleData,
    required this.totalChanges,
    required this.history,
    required this.createdAt,
    required this.createdBy,
    required this.createdByType,
    this.lastModifiedAt,
    this.lastModifiedBy,
    this.lastModifiedByType,
    this.message,
  });

  factory AuditHistoryByIdResponse.fromJson({
    required Map<String, dynamic> json,
    required T Function(Map<String, dynamic>)? moduleDataParser,
  }) {
    return AuditHistoryByIdResponse(
      moduleData: moduleDataParser!(json),
      totalChanges: AuditHistoryResponse.asInt(json['total_changes']),
      history: (json['history'] as List)
          .map((e) => AuditHistoryByIdEntry.fromJson(e))
          .toList(growable: false),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      createdBy: json['created_by']?.toString(),
      createdByType: json['created_by_type']?.toString(),
      lastModifiedAt: DateTime.tryParse(json['last_modified_at']?.toString() ?? ''),
      lastModifiedBy: json['last_modified_by'],
      lastModifiedByType: json['last_modified_by_type'],
      message: json['message']
    );
  }
}