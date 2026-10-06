import '../signatory_details_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : const {};

String? _nullableString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

/// The Year filter's choices, shared by both encashment lists: the five years
/// up to now plus next year (same window as the Leave Balance screens).
List<int> encashmentFilterYears() {
  final current = DateTime.now().year;
  return List.generate(6, (index) => current + 1 - index);
}

/// Response of `leave-encashment-requests/utils/`. `static=true` fills
/// [statuses]; `encashable=true` fills [encashable].
class MyEncashmentUtilsResponse {
  final Map<String, String> statuses;
  final MyEncashableModel? encashable;

  const MyEncashmentUtilsResponse({required this.statuses, this.encashable});

  factory MyEncashmentUtilsResponse.fromJson(Map<String, dynamic> json) {
    final rawStatuses = json['status'];
    final rawEncashable = json['encashable'];
    return MyEncashmentUtilsResponse(
      statuses: rawStatuses is Map
          ? rawStatuses.map(
              (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
            )
          : const {},
      encashable: rawEncashable is Map<String, dynamic>
          ? MyEncashableModel.fromJson(rawEncashable)
          : null,
    );
  }
}

/// The signed-in employee's earned-leave encashment position for one year
/// (`utils/?encashable=true`): what they may encash, at what rate, how many
/// requests are left and — when [canEncash] is false — why not ([reasons]).
class MyEncashableModel {
  final int year;
  final int? earnedLeavePolicyId;
  final String leaveType;
  final int eligibilityMonthsRequired;
  final int monthsOfService;
  final double earnedLeaveBalance;
  final double pendingLeaveDays;
  final double usableBalance;
  final double encashmentPercentage;
  final double maxEncashableDays;
  final int requestsAllowedPerYear;
  final int requestsUsedThisYear;
  final int requestsRemaining;
  final int? openRequestId;
  final double salaryPerDay;
  final double estimatedMaxAmount;
  final bool canEncash;
  final List<String> reasons;

  const MyEncashableModel({
    required this.year,
    this.earnedLeavePolicyId,
    required this.leaveType,
    required this.eligibilityMonthsRequired,
    required this.monthsOfService,
    required this.earnedLeaveBalance,
    required this.pendingLeaveDays,
    required this.usableBalance,
    required this.encashmentPercentage,
    required this.maxEncashableDays,
    required this.requestsAllowedPerYear,
    required this.requestsUsedThisYear,
    required this.requestsRemaining,
    this.openRequestId,
    required this.salaryPerDay,
    required this.estimatedMaxAmount,
    required this.canEncash,
    required this.reasons,
  });

  /// Payout for [days] at the daily valuation rate.
  double amountFor(double days) => days * salaryPerDay;

  factory MyEncashableModel.fromJson(Map<String, dynamic> json) {
    final policy = _asMap(json['earned_leave_policy']);
    final rawReasons = json['reasons'];
    return MyEncashableModel(
      year: _asInt(json['year']),
      earnedLeavePolicyId: policy['id'] == null ? null : _asInt(policy['id']),
      leaveType: policy['leave_type']?.toString() ?? 'Earned Leave',
      eligibilityMonthsRequired: _asInt(json['eligibility_months_required']),
      monthsOfService: _asInt(json['months_of_service']),
      earnedLeaveBalance: _asDouble(json['earned_leave_balance']),
      pendingLeaveDays: _asDouble(json['pending_leave_days']),
      usableBalance: _asDouble(json['usable_balance']),
      encashmentPercentage: _asDouble(json['encashment_percentage']),
      maxEncashableDays: _asDouble(json['max_encashable_days']),
      requestsAllowedPerYear: _asInt(json['requests_allowed_per_year']),
      requestsUsedThisYear: _asInt(json['requests_used_this_year']),
      requestsRemaining: _asInt(json['requests_remaining']),
      openRequestId: json['open_request_id'] == null
          ? null
          : _asInt(json['open_request_id']),
      salaryPerDay: _asDouble(json['salary_per_day']),
      estimatedMaxAmount: _asDouble(json['estimated_max_amount']),
      canEncash: json['can_encash'] as bool? ?? false,
      reasons: rawReasons is List
          ? rawReasons
                .map((reason) => reason?.toString() ?? '')
                .where((reason) => reason.isNotEmpty)
                .toList(growable: false)
          : const [],
    );
  }
}

class MyEncashmentEmployeeModel {
  final String employeeId;
  final String fullName;
  final String status;
  final String department;
  final String designation;

  const MyEncashmentEmployeeModel({
    required this.employeeId,
    required this.fullName,
    required this.status,
    required this.department,
    required this.designation,
  });

  factory MyEncashmentEmployeeModel.fromJson(Map<String, dynamic> json) {
    return MyEncashmentEmployeeModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      status: json['employee_status']?.toString() ?? '',
      department: json['employee_department_name']?.toString() ?? '',
      designation: json['employee_designation_name']?.toString() ?? '',
    );
  }
}

/// One row of `leave-encashment-requests/fetch/`.
class MyEncashmentListItemModel {
  final int id;
  final MyEncashmentEmployeeModel employee;
  final double numberOfDaysRequested;
  final double totalAmountEncashed;
  final String status;
  final String statusDisplay;
  final bool createdByHr;
  final DateTime? createdAt;
  final bool canEdit;
  final bool canCancel;

  const MyEncashmentListItemModel({
    required this.id,
    required this.employee,
    required this.numberOfDaysRequested,
    required this.totalAmountEncashed,
    required this.status,
    required this.statusDisplay,
    required this.createdByHr,
    required this.createdAt,
    required this.canEdit,
    required this.canCancel,
  });

  factory MyEncashmentListItemModel.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString() ?? '';
    return MyEncashmentListItemModel(
      id: _asInt(json['id']),
      employee: MyEncashmentEmployeeModel.fromJson(
        _asMap(json['employee_details']),
      ),
      numberOfDaysRequested: _asDouble(json['number_of_days_requested']),
      totalAmountEncashed: _asDouble(json['total_amount_encashed']),
      status: status,
      statusDisplay: _nullableString(json['status_display']) ?? status,
      createdByHr: json['created_by_hr'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      canEdit: json['can_edit'] as bool? ?? false,
      canCancel: json['can_cancel'] as bool? ?? false,
    );
  }
}

class MyEncashmentListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<MyEncashmentListItemModel> results;

  const MyEncashmentListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory MyEncashmentListResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    return MyEncashmentListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: rawResults is List
          ? rawResults
                .whereType<Map<String, dynamic>>()
                .map(MyEncashmentListItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

/// `signatory_details` of the details response: HRM wraps the layer-number map
/// in `data` and adds the task metadata the shared signatory section needs.
class MyEncashmentSignatoryDetailsModel {
  final bool success;
  final String overallStatus;
  final String taskType;
  final int? taskContentTypeId;
  final String taskObjectId;
  final Map<int, List<SignatoryDetailModel>> layers;

  const MyEncashmentSignatoryDetailsModel({
    required this.success,
    required this.overallStatus,
    required this.taskType,
    this.taskContentTypeId,
    required this.taskObjectId,
    required this.layers,
  });

  factory MyEncashmentSignatoryDetailsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final layers = <int, List<SignatoryDetailModel>>{};
    for (final entry in _asMap(json['data']).entries) {
      final layer = int.tryParse(entry.key);
      final value = entry.value;
      if (layer == null || value is! List) continue;
      layers[layer] = value
          .whereType<Map<String, dynamic>>()
          .map(SignatoryDetailModel.fromJson)
          .toList(growable: false);
    }
    return MyEncashmentSignatoryDetailsModel(
      success: json['success'] as bool? ?? false,
      overallStatus: json['overall_status']?.toString() ?? '',
      taskType: json['task_type']?.toString() ?? '',
      taskContentTypeId: json['task_content_type_id'] == null
          ? null
          : _asInt(json['task_content_type_id']),
      taskObjectId: json['task_object_id']?.toString() ?? '',
      layers: layers,
    );
  }
}

/// `details/` response; create, update and submit return the same shape.
class MyEncashmentDetailModel {
  final int id;
  final MyEncashmentEmployeeModel employee;
  final double numberOfDaysRequested;
  final double totalAmountEncashed;
  final String? employeeComments;
  final String status;
  final String statusDisplay;
  final bool createdByHr;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final MyEncashmentSignatoryDetailsModel? signatoryDetails;
  final bool canEdit;
  final bool canCancel;
  final bool canSubmit;

  const MyEncashmentDetailModel({
    required this.id,
    required this.employee,
    required this.numberOfDaysRequested,
    required this.totalAmountEncashed,
    required this.employeeComments,
    required this.status,
    required this.statusDisplay,
    required this.createdByHr,
    required this.createdAt,
    required this.updatedAt,
    required this.signatoryDetails,
    required this.canEdit,
    required this.canCancel,
    required this.canSubmit,
  });

  /// The year the request belongs to, used to scope the edit form's
  /// `encashable` lookup (the response carries no explicit year).
  int? get year => createdAt?.toLocal().year;

  factory MyEncashmentDetailModel.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString() ?? '';
    final signatories = json['signatory_details'];
    return MyEncashmentDetailModel(
      id: _asInt(json['id']),
      employee: MyEncashmentEmployeeModel.fromJson(
        _asMap(json['employee_details']),
      ),
      numberOfDaysRequested: _asDouble(json['number_of_days_requested']),
      totalAmountEncashed: _asDouble(json['total_amount_encashed']),
      employeeComments: _nullableString(json['employee_comments']),
      status: status,
      statusDisplay: _nullableString(json['status_display']) ?? status,
      createdByHr: json['created_by_hr'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
      signatoryDetails: signatories is Map<String, dynamic>
          ? MyEncashmentSignatoryDetailsModel.fromJson(signatories)
          : null,
      canEdit: json['can_edit'] as bool? ?? false,
      canCancel: json['can_cancel'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
    );
  }
}
