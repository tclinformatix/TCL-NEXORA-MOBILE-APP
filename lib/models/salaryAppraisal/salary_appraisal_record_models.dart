import 'salary_increment_models.dart'
    show
        SalaryIncrementAssignmentChange,
        SalaryIncrementEmployee,
        SalaryIncrementRef;
import '../salary/salary_type_common_models.dart';
import '../signatory_details_model.dart';

// The models of the two salary appraisal record features, which share their
// responses: Employee Promotion and Appraisals (`hr-salary-appraisal/`, the
// appraisals HR raises) and Automated Salary Appraisals (`company-salary-
// appraisal/`, the ones the yearly policy creates and HR approves or rejects).
// Employees, references, options and the current salary are the salary
// increment models'; the two features read them from the same serializers.

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

DateTime? _asDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

bool _asBool(dynamic v) => v == true || v?.toString().toLowerCase() == 'true';

List<Map<String, dynamic>> _maps(dynamic raw) =>
    (raw as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);

// ── Types and statuses ──────────────────────────────────────────────────────

const String salaryAppraisalIncrement = 'increment';
const String salaryAppraisalDecrement = 'decrement';

/// The salary stays as it is - a promotion or demotion that only moves the
/// designation. The server derives it when the final salary equals the current
/// one.
const String salaryAppraisalNoChange = 'no_change';

/// What an appraisal applies (`action_type`): a promotion or demotion must move
/// the employee to another designation (the salary may stay); a salary change
/// must change the salary.
const String salaryActionSalaryChange = 'salary_change';
const String salaryActionPromotion = 'promotion';
const String salaryActionDemotion = 'demotion';

/// The action types, used until (and unless) the utils endpoint sends the list.
const List<SalaryTypeChoice> defaultSalaryAppraisalActionTypes = [
  SalaryTypeChoice(salaryActionSalaryChange, 'Salary Change'),
  SalaryTypeChoice(salaryActionPromotion, 'Promotion'),
  SalaryTypeChoice(salaryActionDemotion, 'Demotion'),
];

/// Whether [actionType] moves the employee to another designation.
bool salaryActionChangesDesignation(String actionType) =>
    actionType == salaryActionPromotion || actionType == salaryActionDemotion;

/// "salary_change" -> "Salary Change", for an action the server sent no label for.
String salaryAppraisalActionLabel(String actionType) {
  for (final choice in defaultSalaryAppraisalActionTypes) {
    if (choice.value == actionType) return choice.label;
  }
  return actionType.isEmpty
      ? ''
      : actionType
            .split('_')
            .map(
              (w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}',
            )
            .join(' ');
}

/// The percentage an approval may set (the web's input `max`). HR's create /
/// edit form no longer takes a percentage: it sends the final salary.
const double salaryAppraisalMaxPercentage = 1000;

/// A decrement above this takes more than the whole salary.
const double salaryAppraisalMaxDecrement = 100;

/// The appraisal types, used until (and unless) the utils endpoint sends the
/// real list.
const List<SalaryTypeChoice> defaultSalaryAppraisalTypes = [
  SalaryTypeChoice(salaryAppraisalIncrement, 'Increment'),
  SalaryTypeChoice(salaryAppraisalDecrement, 'Decrement'),
  SalaryTypeChoice(salaryAppraisalNoChange, 'No Change'),
];

const String salaryAppraisalPending = 'Pending';
const String salaryAppraisalApproved = 'Approved';
const String salaryAppraisalRejected = 'Rejected';

/// What an automated appraisal's approval can be, until utils answers.
const List<SalaryTypeChoice> defaultSalaryAppraisalApprovalStatuses = [
  SalaryTypeChoice(salaryAppraisalPending, 'Pending'),
  SalaryTypeChoice(salaryAppraisalApproved, 'Approved'),
  SalaryTypeChoice(salaryAppraisalRejected, 'Rejected'),
];

/// Where an appraisal HR raised stands: its approval (`approval_status`), which
/// is null for the ones the yearly policy makes and those older than the
/// approval step, and then whether it is on the record (`workflow_status`),
/// which is null until it has been approved.
const String hrSalaryAppraisalDraft = 'draft';
const String hrSalaryAppraisalPending = 'pending';
const String hrSalaryAppraisalApproved = 'approved';
const String hrSalaryAppraisalRejected = 'rejected';
const String hrSalaryAppraisalApplied = 'applied';
const String hrSalaryAppraisalScheduled = 'scheduled';

/// The HR list's status filter (`status`): the approval statuses and the two
/// workflow ones. The server refuses any other value.
const List<SalaryTypeChoice> hrSalaryAppraisalStatuses = [
  SalaryTypeChoice(hrSalaryAppraisalDraft, 'Draft'),
  SalaryTypeChoice(hrSalaryAppraisalPending, 'Pending'),
  SalaryTypeChoice(hrSalaryAppraisalApproved, 'Approved'),
  SalaryTypeChoice(hrSalaryAppraisalRejected, 'Rejected'),
  SalaryTypeChoice(hrSalaryAppraisalApplied, 'Applied'),
  SalaryTypeChoice(hrSalaryAppraisalScheduled, 'Scheduled'),
];

String? _status(dynamic v) {
  final text = v?.toString().trim().toLowerCase() ?? '';
  return text.isEmpty ? null : text;
}

/// A server that predates the approval step sends no `workflow_status`: its
/// appraisals were all applied or scheduled.
String? _workflowStatus(Map<String, dynamic> json) =>
    json.containsKey('workflow_status')
    ? _status(json['workflow_status'])
    : _asBool(json['is_applied'])
    ? hrSalaryAppraisalApplied
    : hrSalaryAppraisalScheduled;

/// `"INCREMENT"` → `"Increment"`: the backend sends the choice labels in
/// capitals, the web shows them capitalised.
String salaryAppraisalTypeLabel(String? raw) {
  final text = (raw ?? '').trim().toLowerCase();
  if (text.isEmpty) return '';
  return '${text[0].toUpperCase()}${text.substring(1)}';
}

/// The utils choice list with every label capitalised.
List<SalaryTypeChoice> _capitalised(List<SalaryTypeChoice> choices) => [
  for (final choice in choices)
    SalaryTypeChoice(choice.value, salaryAppraisalTypeLabel(choice.label)),
];

// ── List ────────────────────────────────────────────────────────────────────

class SalaryAppraisalListItem {
  final int id;
  final SalaryIncrementEmployee? employee;
  final String appraisalType;
  final String appraisalTypeDisplay;

  /// What the appraisal applies: a promotion, a demotion or a salary change.
  final String actionType;
  final String actionTypeDisplay;

  /// The designation titles the list row shows for a promotion or demotion.
  final String? currentDesignationTitle;
  final String? finalDesignationTitle;
  final double currentSalary;
  final double changeBy;
  final double finalSalary;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isApplied;
  final bool autoCreated;

  /// `Pending` / `Approved` / `Rejected`; only meaningful for an automated
  /// appraisal (an HR one keeps the column's default).
  final String approvalStatus;

  /// An HR appraisal's own approval: see [hrSalaryAppraisalStatuses].
  final String? signatoryStatus;
  final String? workflowStatus;
  final DateTime? createdAt;

  const SalaryAppraisalListItem({
    required this.id,
    required this.employee,
    required this.appraisalType,
    required this.appraisalTypeDisplay,
    this.actionType = salaryActionSalaryChange,
    this.actionTypeDisplay = 'Salary Change',
    this.currentDesignationTitle,
    this.finalDesignationTitle,
    required this.currentSalary,
    required this.changeBy,
    required this.finalSalary,
    required this.effectiveFrom,
    required this.effectiveTo,
    required this.isApplied,
    required this.autoCreated,
    required this.approvalStatus,
    this.signatoryStatus,
    this.workflowStatus,
    required this.createdAt,
  });

  factory SalaryAppraisalListItem.fromJson(Map<String, dynamic> json) {
    final employee = json['employee_details'];
    final type = (json['appraisal_type'] as String? ?? '').toLowerCase();
    // Servers that predate promotions send none: a plain salary change.
    final actionType =
        (json['action_type'] as String?)?.toLowerCase() ??
        salaryActionSalaryChange;
    return SalaryAppraisalListItem(
      id: _asInt(json['id']),
      employee: employee is Map<String, dynamic>
          ? SalaryIncrementEmployee.fromJson(employee)
          : null,
      appraisalType: type,
      appraisalTypeDisplay: salaryAppraisalTypeLabel(
        json['appraisal_type_display'] as String? ?? type,
      ),
      actionType: actionType,
      actionTypeDisplay:
          (json['action_type_display'] as String?)?.trim().isNotEmpty == true
          ? json['action_type_display'] as String
          : salaryAppraisalActionLabel(actionType),
      currentDesignationTitle: json['current_designation_title'] as String?,
      finalDesignationTitle: json['final_designation_title'] as String?,
      currentSalary: _asDouble(json['current_salary']),
      changeBy: _asDouble(json['change_by']),
      finalSalary: _asDouble(json['final_salary']),
      effectiveFrom: _asDate(json['effective_from']),
      effectiveTo: _asDate(json['effective_to']),
      isApplied: _asBool(json['is_applied']),
      autoCreated: _asBool(json['auto_created']),
      approvalStatus:
          json['auto_created_approval_status'] as String? ??
          salaryAppraisalPending,
      signatoryStatus: _status(json['approval_status']),
      workflowStatus: _workflowStatus(json),
      createdAt: _asDate(json['created_at']),
    );
  }

  bool get isDecrement => appraisalType == salaryAppraisalDecrement;
}

class SalaryAppraisalListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryAppraisalListItem> results;

  const SalaryAppraisalListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryAppraisalListResponse.fromJson(Map<String, dynamic> json) {
    return SalaryAppraisalListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: _maps(
        json['results'],
      ).map(SalaryAppraisalListItem.fromJson).toList(growable: false),
    );
  }
}

// ── Details ─────────────────────────────────────────────────────────────────

/// What `{pk}/details/` sends back (also the answer to create, update and
/// approve / reject). The current designation, structure, location and
/// department are the snapshot taken when the appraisal was saved; the finals
/// are what the employee holds once it is applied.
class SalaryAppraisalDetail {
  final int id;
  final int? companyId;
  final String companyName;
  final SalaryIncrementEmployee? employee;
  final String appraisalType;
  final String appraisalTypeDisplay;
  final String actionType;
  final String actionTypeDisplay;
  final double currentSalary;
  final double changeBy;
  final double finalSalary;

  final SalaryIncrementRef? currentDesignation;
  final SalaryIncrementRef? currentSalaryStructure;
  final SalaryIncrementRef? currentWorkingLocation;
  final SalaryIncrementRef? currentDepartment;

  final SalaryIncrementRef? finalDesignation;
  final SalaryIncrementRef? finalSalaryStructure;
  final SalaryIncrementRef? finalWorkingLocation;
  final SalaryIncrementRef? finalDepartment;

  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
  final bool isApplied;
  final DateTime? appliedAt;
  final bool autoCreated;
  final String approvalStatus;

  /// An HR appraisal's own approval: see [hrSalaryAppraisalStatuses].
  final String? signatoryStatus;
  final String? workflowStatus;

  /// The approval chain; null for a draft, an automated or an old appraisal.
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  /// Whether the employee is on the company's skip list, which keeps them out
  /// of the yearly automatic appraisal.
  final bool isSkippedFromPolicy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final bool canEdit;
  final bool canDelete;
  final bool canApprove;
  final bool canReject;
  final bool canSubmit;

  const SalaryAppraisalDetail({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.employee,
    required this.appraisalType,
    required this.appraisalTypeDisplay,
    this.actionType = salaryActionSalaryChange,
    this.actionTypeDisplay = 'Salary Change',
    required this.currentSalary,
    required this.changeBy,
    required this.finalSalary,
    required this.currentDesignation,
    required this.currentSalaryStructure,
    required this.currentWorkingLocation,
    required this.currentDepartment,
    required this.finalDesignation,
    required this.finalSalaryStructure,
    required this.finalWorkingLocation,
    required this.finalDepartment,
    required this.effectiveFrom,
    required this.effectiveTo,
    required this.isApplied,
    required this.appliedAt,
    required this.autoCreated,
    required this.approvalStatus,
    this.signatoryStatus,
    this.workflowStatus,
    this.signatoryDetails,
    this.signatoryHistory,
    required this.isSkippedFromPolicy,
    required this.createdAt,
    required this.updatedAt,
    required this.canEdit,
    required this.canDelete,
    required this.canApprove,
    required this.canReject,
    this.canSubmit = false,
  });

  factory SalaryAppraisalDetail.fromJson(Map<String, dynamic> json) {
    final employee = json['employee_details'];
    final company = json['company_details'];
    final signatories = json['signatory_details'];
    final type = (json['appraisal_type'] as String? ?? '').toLowerCase();
    final actionType =
        (json['action_type'] as String?)?.toLowerCase() ??
        salaryActionSalaryChange;
    return SalaryAppraisalDetail(
      id: _asInt(json['id']),
      companyId: company is Map<String, dynamic> ? _asInt(company['id']) : null,
      companyName: company is Map<String, dynamic>
          ? company['name'] as String? ?? ''
          : '',
      employee: employee is Map<String, dynamic>
          ? SalaryIncrementEmployee.fromJson(employee)
          : null,
      appraisalType: type,
      appraisalTypeDisplay: salaryAppraisalTypeLabel(
        json['appraisal_type_display'] as String? ?? type,
      ),
      actionType: actionType,
      actionTypeDisplay:
          (json['action_type_display'] as String?)?.trim().isNotEmpty == true
          ? json['action_type_display'] as String
          : salaryAppraisalActionLabel(actionType),
      currentSalary: _asDouble(json['current_salary']),
      changeBy: _asDouble(json['change_by']),
      finalSalary: _asDouble(json['final_salary']),
      currentDesignation: SalaryIncrementRef.tryParse(
        json['current_designation_details'],
        'title',
      ),
      currentSalaryStructure: SalaryIncrementRef.tryParse(
        json['current_salary_structure_details'],
        'structure_name',
      ),
      currentWorkingLocation: SalaryIncrementRef.tryParse(
        json['current_working_location_details'],
        'name',
      ),
      currentDepartment: SalaryIncrementRef.tryParse(
        json['current_department_details'],
        'name',
      ),
      finalDesignation: SalaryIncrementRef.tryParse(
        json['final_designation_details'],
        'title',
      ),
      finalSalaryStructure: SalaryIncrementRef.tryParse(
        json['final_salary_structure_details'],
        'structure_name',
      ),
      finalWorkingLocation: SalaryIncrementRef.tryParse(
        json['final_working_location_details'],
        'name',
      ),
      finalDepartment: SalaryIncrementRef.tryParse(
        json['final_department_details'],
        'name',
      ),
      effectiveFrom: _asDate(json['effective_from']),
      effectiveTo: _asDate(json['effective_to']),
      isApplied: _asBool(json['is_applied']),
      appliedAt: _asDate(json['applied_at']),
      autoCreated: _asBool(json['auto_created']),
      approvalStatus:
          json['auto_created_approval_status'] as String? ??
          salaryAppraisalPending,
      signatoryStatus: _status(json['approval_status']),
      workflowStatus: _workflowStatus(json),
      signatoryDetails: signatories is Map<String, dynamic>
          ? HrmSignatoryDetails.fromJson(signatories)
          : null,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      isSkippedFromPolicy: _asBool(json['is_skipped_from_policy']),
      createdAt: _asDate(json['created_at']),
      updatedAt: _asDate(json['updated_at']),
      canEdit: _asBool(json['can_edit']),
      canDelete: _asBool(json['can_delete']),
      canApprove: _asBool(json['can_approve']),
      canReject: _asBool(json['can_reject']),
      canSubmit: _asBool(json['can_submit']),
    );
  }

  bool get isDecrement => appraisalType == salaryAppraisalDecrement;

  /// How much the salary moves, whichever way (always positive).
  double get changeAmount => (finalSalary - currentSalary).abs();

  /// The current and the proposed value of each assignment, in the order the
  /// comparison card shows them.
  List<SalaryIncrementAssignmentChange> get changes => [
    SalaryIncrementAssignmentChange(
      'Designation',
      currentDesignation,
      finalDesignation,
    ),
    SalaryIncrementAssignmentChange(
      'Salary Structure',
      currentSalaryStructure,
      finalSalaryStructure,
    ),
    SalaryIncrementAssignmentChange(
      'Working Location',
      currentWorkingLocation,
      finalWorkingLocation,
    ),
    SalaryIncrementAssignmentChange(
      'Department',
      currentDepartment,
      finalDepartment,
    ),
  ];
}

// ── Preview ─────────────────────────────────────────────────────────────────

/// The effect of a percentage on a salary, for a form's live preview. A
/// decrement never takes the salary below zero. Null without a usable
/// percentage or salary.
class SalaryAppraisalPreview {
  /// The money the salary moves by (always positive; [decrement] says which
  /// way).
  final double changeAmount;
  final double finalSalary;
  final bool decrement;

  /// The change as a percentage of the salary, to two decimals (what the
  /// server stores as `change_by`).
  final double percentage;

  const SalaryAppraisalPreview(
    this.changeAmount,
    this.finalSalary, {
    required this.decrement,
    this.percentage = 0,
  });

  /// The change a typed [finalSalary] makes to [salary]: its direction, amount
  /// and percentage (the server derives `change_by` and the type from the final
  /// salary the same way). Null without a usable salary, or when the final
  /// salary is missing, negative or the same as the salary.
  static SalaryAppraisalPreview? toward({
    required double? salary,
    required double? finalSalary,
  }) {
    if (salary == null || salary <= 0) return null;
    if (finalSalary == null || finalSalary < 0 || finalSalary == salary) {
      return null;
    }
    final amount = (finalSalary - salary).abs();
    return SalaryAppraisalPreview(
      amount,
      finalSalary,
      decrement: finalSalary < salary,
      percentage: double.parse((amount / salary * 100).toStringAsFixed(2)),
    );
  }

  static SalaryAppraisalPreview? of({
    required double? salary,
    required double? percentage,
    required bool decrement,
  }) {
    if (salary == null || salary <= 0) return null;
    if (percentage == null || percentage <= 0) return null;
    final amount = salary * percentage / 100;
    final result = decrement ? salary - amount : salary + amount;
    return SalaryAppraisalPreview(
      amount,
      result < 0 ? 0 : result,
      decrement: decrement,
      percentage: percentage,
    );
  }
}

// ── Utils ───────────────────────────────────────────────────────────────────

/// `GET utils/?static=true`: the companies the user may use, the appraisal
/// types and the approval statuses.
class SalaryAppraisalStaticUtils {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> appraisalTypes;
  final List<SalaryTypeChoice> approvalStatuses;

  const SalaryAppraisalStaticUtils({
    this.companies = const [],
    this.appraisalTypes = const [],
    this.approvalStatuses = const [],
  });

  factory SalaryAppraisalStaticUtils.fromJson(Map<String, dynamic> json) {
    return SalaryAppraisalStaticUtils(
      companies: _maps(
        json['companies'],
      ).map(SalaryTypeCompanyModel.fromJson).toList(growable: false),
      appraisalTypes: _capitalised(
        parseSalaryTypeChoices(json['appraisal_types']),
      ).map(_lowerValue).toList(growable: false),
      approvalStatuses: parseSalaryTypeChoices(json['approval_status']),
    );
  }

  /// The type values go back to the server as the lowercase the model stores
  /// (`increment`), whatever case the choice map's keys came in.
  static SalaryTypeChoice _lowerValue(SalaryTypeChoice choice) =>
      SalaryTypeChoice(choice.value.toLowerCase(), choice.label);
}
