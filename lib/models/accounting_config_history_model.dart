class AccountingConfigHistoryResponse {
  final String? modelName;
  final String? modelType;
  final int? totalChanges;
  final int? totalInstancesAffected;
  final Map<String, Map<String, Map<String, List<AccountingConfigHistoryEntry>>>> history;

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
        history: {},
      );
    }

    Map<String, Map<String, Map<String, List<AccountingConfigHistoryEntry>>>> parsedHistory = {};
    final historyRaw = json['history'];

    if (historyRaw is Map) {
      for (final yearEntry in historyRaw.entries) {
        final yearKey = yearEntry.key?.toString();
        final monthsRaw = yearEntry.value;
        if (yearKey == null || monthsRaw is! Map) continue;

        final Map<String, Map<String, List<AccountingConfigHistoryEntry>>> months = {};
        for (final monthEntry in monthsRaw.entries) {
          final monthKey = monthEntry.key?.toString();
          final datesRaw = monthEntry.value;
          if (monthKey == null || datesRaw is! Map) continue;

          final Map<String, List<AccountingConfigHistoryEntry>> dates = {};
          for (final dateEntry in datesRaw.entries) {
            final dateKey = dateEntry.key?.toString();
            final entriesRaw = dateEntry.value;
            if (dateKey == null || entriesRaw is! List) continue;

            dates[dateKey] = entriesRaw
                .whereType<Map<String, dynamic>>()
                .map(AccountingConfigHistoryEntry.fromJson)
                .toList();
          }

          months[monthKey] = dates;
        }

        parsedHistory[yearKey] = months;
      }
    }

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
