import 'package:nexora/utils/json_read.dart';


class DesignationModel {
  final int id;
  final String companyName;
  final String departmentName;
  final String title;
  final String description;
  final int designationWeight;
  final bool isManagement;
  final bool isExecutive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String designationCode;
  final int? companyId;
  final int? departmentId;

  const DesignationModel({
    required this.id,
    required this.companyName,
    required this.departmentName,
    required this.title,
    required this.description,
    required this.designationWeight,
    required this.isManagement,
    required this.isExecutive,
    required this.createdAt,
    required this.updatedAt,
    required this.designationCode,
    this.companyId,
    this.departmentId,
  });

  factory DesignationModel.fromJson(Map<String, dynamic> json) {
    return DesignationModel(
      id: (json['id'] is int) ? jsonInt(json['id']) : int.tryParse('${json['id']}') ?? 0,
      companyName: (json['company_name'] ?? "").toString().trim(),
      departmentName: (json['department_name'] ?? '').toString().trim(),
      title: (json['title'] ?? json['name'] ?? json['designation_title'] ?? '').toString().trim(),
      description: (json['description'] ?? '').toString().trim(),
      designationWeight: (json['designation_weight'] is int)
          ? jsonInt(json['designation_weight'])
          : int.tryParse('${json['designation_weight']}') ?? 0,
      isManagement: json['is_management'] ?? false,
      isExecutive: json['is_executive'] ?? false,
      createdAt: jsonDate(json['created_at']).toLocal(),
      updatedAt: jsonDate(json['updated_at']).toLocal(),
      designationCode: (json['designation_code'] ?? '').toString().trim(),
      companyId: (json['company'] is int)
          ? jsonInt(json['company'])
          : int.tryParse('${json['company']}'),
      departmentId: (json['department'] is int)
          ? jsonInt(json['department'])
          : int.tryParse('${json['department']}'),
    );
  }
}
