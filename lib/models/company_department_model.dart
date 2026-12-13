import 'package:nexora/utils/json_read.dart';



class CompanyDepartmentModel {
  final int id;
  final String companyName;
  final String locationName;
  final String? parentDepartmentName;
  final List<String>? departmentTypeNames;
  final String name;
  final String description;
  final String departmentIdPrefix;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String departmentCode;
  final int companyId;
  final int locationId;
  final int? parentDepartmentId;
  final List<int>? departmentTypeIds;

  const CompanyDepartmentModel({
    required this.id,
    required this.companyName,
    required this.locationName,
    this.parentDepartmentName,
    this.departmentTypeNames,
    required this.name,
    required this.description,
    required this.departmentIdPrefix,
    required this.createdAt,
    required this.updatedAt,
    required this.departmentCode,
    required this.companyId,
    required this.locationId,
    this.parentDepartmentId,
    this.departmentTypeIds,
  });

  factory CompanyDepartmentModel.fromJson(Map<String, dynamic> json) {
    return CompanyDepartmentModel(
      id: (json['id'] is int) ? jsonInt(json['id']) : int.tryParse('${json['id']}') ?? 0,
      companyName: (json['company_name'] ?? "").toString().trim(),
      locationName: (json['location_name'] ?? "").toString().trim(),
      parentDepartmentName: json['parent_department_name']?.toString().trim(),
      departmentTypeNames: (json['department_type_names'] is List)
          ? List<String>.from(jsonList(json['department_type_names']).map((e) => e.toString().trim()))
          : null,
      name: (json['name'] ?? json['department_name'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      departmentIdPrefix: (json['department_id_prefix'] ?? '').toString().trim(),
      createdAt: jsonDate(json['created_at']).toLocal(),
      updatedAt: jsonDate(json['updated_at']).toLocal(),
      departmentCode: (json['department_code'] ?? '').toString().trim(),
      companyId: json['company'] != null ? (json['company'] is int)
          ? jsonInt(json['company'])
          : int.tryParse('${json['company']}') ?? 0 : 0,
      locationId: json['location'] != null ? (json['location'] is int)
          ? jsonInt(json['location'])
          : int.tryParse('${json['company_location']}') ?? 0 : 0,
      parentDepartmentId: (json['parent_department'] is int)
          ? jsonInt(json['parent_department'])
          : int.tryParse('${json['parent_department']}'),
      departmentTypeIds: (json['department_types'] is List)
          ? List<int>.from(jsonList(json['department_types']).map((e) => e as int))
          : null,
    );
  }
}
