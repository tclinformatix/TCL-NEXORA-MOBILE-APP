class AccountingConfigHistoryResponse {
  final String? modelName;
  final String? modelType;
  final int? totalChanges;
  final int? totalInstancesAffected;
  final List<HistoryYear> history;

  const AccountingConfigHistoryResponse({
    required this.modelName,
    required this.modelType,
    required this.totalChanges,
    required this.totalInstancesAffected,
    required this.history,
  });

  factory AccountingConfigHistoryResponse.fromJson(dynamic json) {
    if (json is! Map<String, dynamic>) {
      return const AccountingConfigHistoryResponse(
        modelName: null,
        modelType: null,
        totalChanges: null,
        totalInstancesAffected: null,
        history: [],
      );
    }

    final parsedHistory = HistoryYear.listFromHistoryJson(json['history']);

    return AccountingConfigHistoryResponse(
      modelName: json['model_name']?.toString(),
      modelType: json['model_type']?.toString(),
      totalChanges: _asInt(json['total_changes']),
      totalInstancesAffected: _asInt(json['total_instances_affected']),
      history: parsedHistory,
    );
  }

  static int? _asInt(dynamic v) {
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
  final List<AccountingConfigHistoryEntry> entries;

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
          .map(AccountingConfigHistoryEntry.fromJson)
          .toList();

      dates.add(HistoryDate(date: dateKey, entries: parsedEntries));
    }

    int asInt(String s) => int.tryParse(s) ?? -1;
    dates.sort((a, b) => asInt(b.date).compareTo(asInt(a.date)));
    return dates;
  }
}

class AccountingConfigHistoryEntry {
  final String? id;
  final String? objectId;
  final String? objectDisplay;
  final String? time;
  final DateTime? timestamp;
  final String? action;
  final String? actionDisplay;
  final String? performedBy;
  final String? userType;
  final String? ipAddress;
  final List<AccountingConfigHistoryChange> changesMade;
  final int? changesCount;
  final String? operation;
  final String? summary;

  const AccountingConfigHistoryEntry({
    required this.id,
    required this.objectId,
    required this.objectDisplay,
    required this.time,
    required this.timestamp,
    required this.action,
    required this.actionDisplay,
    required this.performedBy,
    required this.userType,
    required this.ipAddress,
    required this.changesMade,
    required this.changesCount,
    required this.operation,
    required this.summary,
  });

  factory AccountingConfigHistoryEntry.fromJson(Map<String, dynamic> json) {
    final changesRaw = json['changes_made'];

    return AccountingConfigHistoryEntry(
      id: json['id']?.toString(),
      objectId: json['object_id']?.toString(),
      objectDisplay: json['object_display']?.toString(),
      time: json['time']?.toString(),
      timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? ''),
      action: json['action']?.toString(),
      actionDisplay: json['action_display']?.toString(),
      performedBy: json['performed_by']?.toString(),
      userType: json['user_type']?.toString(),
      ipAddress: json['ip_address']?.toString(),
      changesMade: changesRaw is List
          ? changesRaw
              .whereType<Map<String, dynamic>>()
              .map(AccountingConfigHistoryChange.fromJson)
              .toList()
          : const [],
      changesCount: AccountingConfigHistoryResponse._asInt(json['changes_count']),
      operation: json['operation']?.toString(),
      summary: json['summary']?.toString(),
    );
  }
}

class AccountingConfigHistoryChange {
  final String? field;
  final String? fieldName;
  final String? oldValue;
  final String? newValue;
  final String? display;

  const AccountingConfigHistoryChange({
    required this.field,
    required this.fieldName,
    required this.oldValue,
    required this.newValue,
    required this.display,
  });

  factory AccountingConfigHistoryChange.fromJson(Map<String, dynamic> json) {
    return AccountingConfigHistoryChange(
      field: json['field']?.toString(),
      fieldName: json['field_name']?.toString(),
      oldValue: json['old_value']?.toString(),
      newValue: json['new_value']?.toString(),
      display: json['display']?.toString(),
    );
  }
}
