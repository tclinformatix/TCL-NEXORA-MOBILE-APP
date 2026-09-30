import '../utils_paginated_list_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

String _asString(dynamic value) => value?.toString() ?? '';

List<T> _parseList<T>(dynamic raw, T Function(Map<String, dynamic>) parser) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(parser)
      .toList(growable: false);
}

/// `name (code)` when a code is present, otherwise just the name.
String _nameWithCode(String name, String? code) =>
    code == null || code.isEmpty ? name : '$name ($code)';

/// The four sequential pages of the Signatory Layers screen. The layer list
/// endpoint needs a company, location and leave type, so each earlier step
/// supplies one of them.
enum SignatoryLayerStep {
  company('Company'),
  location('Location'),
  leaveType('Leave Type'),
  layers('Signatory Layers');

  final String label;
  const SignatoryLayerStep(this.label);
}

/// Company row — the same shape comes from `utils?static=true` and
/// `fetch-companies/`.
class SignatoryLayerCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const SignatoryLayerCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory SignatoryLayerCompanyModel.fromJson(Map<String, dynamic> json) {
    return SignatoryLayerCompanyModel(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: json['short_name']?.toString(),
    );
  }
}

/// Location row — `fetch-locations/` and the layer's `signatory_location`
/// only carry `{id, name}`; the utils `location` list adds `location_code`.
class SignatoryLayerLocationModel {
  final int id;
  final String name;
  final String? locationCode;

  const SignatoryLayerLocationModel({
    required this.id,
    required this.name,
    this.locationCode,
  });

  String get displayLabel => _nameWithCode(name, locationCode);

  factory SignatoryLayerLocationModel.fromJson(Map<String, dynamic> json) {
    return SignatoryLayerLocationModel(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      locationCode: json['location_code']?.toString(),
    );
  }
}

/// Leave policy row — `fetch-leave-types/`, the utils `leave` list and the
/// layer's `company_leave_policy` all share `{id, leave_type}`.
class SignatoryLayerLeaveTypeModel {
  final int id;
  final String leaveType;

  const SignatoryLayerLeaveTypeModel({
    required this.id,
    required this.leaveType,
  });

  factory SignatoryLayerLeaveTypeModel.fromJson(Map<String, dynamic> json) {
    return SignatoryLayerLeaveTypeModel(
      id: _asInt(json['id']),
      leaveType: _asString(json['leave_type']),
    );
  }
}

/// Department row — the utils `department` list carries the code and its
/// location, the layer's `signatory_department` only `{id, name}`.
class SignatoryLayerDepartmentModel {
  final int id;
  final String name;
  final String? departmentCode;
  final int? locationId;
  final String? locationName;

  const SignatoryLayerDepartmentModel({
    required this.id,
    required this.name,
    this.departmentCode,
    this.locationId,
    this.locationName,
  });

  String get displayLabel => _nameWithCode(name, departmentCode);

  factory SignatoryLayerDepartmentModel.fromJson(Map<String, dynamic> json) {
    return SignatoryLayerDepartmentModel(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      departmentCode: json['department_code']?.toString(),
      locationId: json['location__id'] == null
          ? null
          : _asInt(json['location__id']),
      locationName: json['location__name']?.toString(),
    );
  }
}

/// An employee in the signatory picker. Built either from the utils
/// `employees` list (name split across three fields) or from an already
/// assigned [SignatoryLayerSignatoryModel] when editing.
class SignatoryLayerEmployeeModel {
  final String employeeId;
  final String name;
  final String designation;
  final String department;

  const SignatoryLayerEmployeeModel({
    required this.employeeId,
    required this.name,
    required this.designation,
    required this.department,
  });

  String get displayName => name.isEmpty ? employeeId : '$name ($employeeId)';

  /// `designation • department`, skipping whichever is blank.
  String get subtitle =>
      [designation, department].where((e) => e.trim().isNotEmpty).join(' • ');

  factory SignatoryLayerEmployeeModel.fromJson(Map<String, dynamic> json) {
    final name = [
      json['employee_first_name'],
      json['employee_middle_name'],
      json['employee_last_name'],
    ].map(_asString).where((part) => part.trim().isNotEmpty).join(' ');
    return SignatoryLayerEmployeeModel(
      employeeId: _asString(json['employee_id']),
      name: name,
      designation: _asString(json['employee_designation__title']),
      department: _asString(json['employee_department__name']),
    );
  }

  factory SignatoryLayerEmployeeModel.fromSignatory(
    SignatoryLayerSignatoryModel signatory,
  ) {
    return SignatoryLayerEmployeeModel(
      employeeId: signatory.employeeId,
      name: signatory.name,
      designation: signatory.designation,
      department: signatory.department,
    );
  }
}

/// Signatory as returned inside a layer (list and detail responses).
class SignatoryLayerSignatoryModel {
  final String employeeId;
  final String name;
  final String designation;
  final String department;
  final String workingLocation;

  /// Only present on the detail response.
  final String? status;

  const SignatoryLayerSignatoryModel({
    required this.employeeId,
    required this.name,
    required this.designation,
    required this.department,
    required this.workingLocation,
    this.status,
  });

  factory SignatoryLayerSignatoryModel.fromJson(Map<String, dynamic> json) {
    return SignatoryLayerSignatoryModel(
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      designation: _asString(json['designation']),
      department: _asString(json['department']),
      workingLocation: _asString(json['working_location']),
      status: json['status']?.toString(),
    );
  }
}

/// The `{count, total_pages, current_page, page_size, next, previous,
/// results}` shape shared by every main-list endpoint of this feature.
class SignatoryLayerPageModel<T> {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<T> results;

  const SignatoryLayerPageModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory SignatoryLayerPageModel.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parser,
  ) {
    return SignatoryLayerPageModel<T>(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: _parseList(json['results'], parser),
    );
  }
}

/// Response of `utils/` — which keys are present depends on the flags sent.
class SignatoryLayerUtilsModel {
  final List<SignatoryLayerCompanyModel> companies;
  final UtilsPaginatedList<SignatoryLayerLeaveTypeModel>? leaveTypes;
  final UtilsPaginatedList<SignatoryLayerLocationModel>? locations;
  final UtilsPaginatedList<SignatoryLayerDepartmentModel>? departments;
  final UtilsPaginatedList<SignatoryLayerEmployeeModel>? employees;

  const SignatoryLayerUtilsModel({
    required this.companies,
    this.leaveTypes,
    this.locations,
    this.departments,
    this.employees,
  });

  factory SignatoryLayerUtilsModel.fromJson(Map<String, dynamic> json) {
    UtilsPaginatedList<T>? paginated<T>(
      String key,
      T Function(Map<String, dynamic>) parser,
    ) {
      return json[key] == null
          ? null
          : UtilsPaginatedList.fromJson(json[key], parser);
    }

    return SignatoryLayerUtilsModel(
      companies: _parseList(
        json['companies'],
        SignatoryLayerCompanyModel.fromJson,
      ),
      leaveTypes: paginated('leave', SignatoryLayerLeaveTypeModel.fromJson),
      locations: paginated('locations', SignatoryLayerLocationModel.fromJson),
      departments: paginated(
        'departments',
        SignatoryLayerDepartmentModel.fromJson,
      ),
      employees: paginated('employees', SignatoryLayerEmployeeModel.fromJson),
    );
  }
}

SignatoryLayerDepartmentModel? _parseDepartment(dynamic raw) {
  if (raw is! Map<String, dynamic>) return null;
  final department = SignatoryLayerDepartmentModel.fromJson(raw);
  return department.id == 0 ? null : department;
}

class SignatoryLayerListItemModel {
  final int id;
  final SignatoryLayerLeaveTypeModel leavePolicy;
  final int layer;
  final SignatoryLayerLocationModel location;

  /// `null` means the layer applies to every department at [location].
  final SignatoryLayerDepartmentModel? department;
  final int signatoryCount;
  final List<SignatoryLayerSignatoryModel> signatories;
  final DateTime? createdAt;

  const SignatoryLayerListItemModel({
    required this.id,
    required this.leavePolicy,
    required this.layer,
    required this.location,
    required this.department,
    required this.signatoryCount,
    required this.signatories,
    this.createdAt,
  });

  factory SignatoryLayerListItemModel.fromJson(Map<String, dynamic> json) {
    final policy = json['company_leave_policy'];
    final location = json['signatory_location'];
    final signatories = _parseList(
      json['signatories'],
      SignatoryLayerSignatoryModel.fromJson,
    );
    return SignatoryLayerListItemModel(
      id: _asInt(json['id']),
      leavePolicy: SignatoryLayerLeaveTypeModel.fromJson(
        policy is Map<String, dynamic> ? policy : const {},
      ),
      layer: _asInt(json['signatory_layer']),
      location: SignatoryLayerLocationModel.fromJson(
        location is Map<String, dynamic> ? location : const {},
      ),
      department: _parseDepartment(json['signatory_department']),
      signatoryCount: json['signatory_count'] == null
          ? signatories.length
          : _asInt(json['signatory_count']),
      signatories: signatories,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

class SignatoryLayerDetailModel {
  final int id;
  final int companyId;
  final SignatoryLayerLeaveTypeModel leavePolicy;
  final int layer;
  final SignatoryLayerLocationModel location;
  final SignatoryLayerDepartmentModel? department;
  final List<SignatoryLayerSignatoryModel> signatories;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SignatoryLayerDetailModel({
    required this.id,
    required this.companyId,
    required this.leavePolicy,
    required this.layer,
    required this.location,
    required this.department,
    required this.signatories,
    this.createdAt,
    this.updatedAt,
  });

  factory SignatoryLayerDetailModel.fromJson(Map<String, dynamic> json) {
    final policy = json['company_leave_policy'];
    final location = json['signatory_location'];
    return SignatoryLayerDetailModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company_id']),
      leavePolicy: SignatoryLayerLeaveTypeModel.fromJson(
        policy is Map<String, dynamic> ? policy : const {},
      ),
      layer: _asInt(json['signatory_layer']),
      location: SignatoryLayerLocationModel.fromJson(
        location is Map<String, dynamic> ? location : const {},
      ),
      department: _parseDepartment(json['signatory_department']),
      signatories: _parseList(
        json['signatories'],
        SignatoryLayerSignatoryModel.fromJson,
      ),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

/// Everything the edit modal needs. The list card and the details page both
/// open it, but only the details response carries a company id, so the list
/// screen supplies the one it already has from the step selection.
class SignatoryLayerEditSeed {
  final int id;
  final int companyId;
  final SignatoryLayerLeaveTypeModel leavePolicy;
  final int layer;
  final SignatoryLayerLocationModel location;
  final SignatoryLayerDepartmentModel? department;
  final List<SignatoryLayerSignatoryModel> signatories;

  const SignatoryLayerEditSeed({
    required this.id,
    required this.companyId,
    required this.leavePolicy,
    required this.layer,
    required this.location,
    required this.department,
    required this.signatories,
  });

  factory SignatoryLayerEditSeed.fromListItem(
    SignatoryLayerListItemModel item, {
    required int companyId,
  }) {
    return SignatoryLayerEditSeed(
      id: item.id,
      companyId: companyId,
      leavePolicy: item.leavePolicy,
      layer: item.layer,
      location: item.location,
      department: item.department,
      signatories: item.signatories,
    );
  }

  factory SignatoryLayerEditSeed.fromDetail(SignatoryLayerDetailModel detail) {
    return SignatoryLayerEditSeed(
      id: detail.id,
      companyId: detail.companyId,
      leavePolicy: detail.leavePolicy,
      layer: detail.layer,
      location: detail.location,
      department: detail.department,
      signatories: detail.signatories,
    );
  }
}

/// Module data of the by-id audit history response. The doc doesn't spell the
/// shape out, so it is read defensively from `module_data` (or the root).
class SignatoryLayerHistoryByIdData {
  final String? modelName;
  final String? leaveType;
  final int? layer;

  const SignatoryLayerHistoryByIdData({
    this.modelName,
    this.leaveType,
    this.layer,
  });

  /// `Layer 1 (Casual Leave)`, degrading gracefully to whichever part exists.
  String? get title {
    final parts = [
      if (layer != null) 'Layer $layer',
      if (leaveType != null && leaveType!.isNotEmpty) '($leaveType)',
    ];
    return parts.isEmpty ? null : parts.join(' ');
  }

  factory SignatoryLayerHistoryByIdData.fromJson(Map<String, dynamic> json) {
    final module = json['module_data'];
    final source = module is Map<String, dynamic> ? module : json;
    final policy = source['company_leave_policy'];
    final rawLayer = source['signatory_layer'] ?? source['layer'];
    return SignatoryLayerHistoryByIdData(
      modelName: json['model_name']?.toString(),
      leaveType:
          source['leave_type']?.toString() ??
          (policy is Map ? policy['leave_type']?.toString() : null),
      layer: rawLayer == null ? null : _asInt(rawLayer),
    );
  }
}
