import 'package:nexora/utils/json_read.dart';

class UtilsCompanyModel {
  final String id;
  final String referenceId;
  final String companyName;

  UtilsCompanyModel({
    required this.id,
    required this.referenceId,
    required this.companyName
  });

  factory UtilsCompanyModel.fromJson(Map<String, dynamic> json) {
    return UtilsCompanyModel(
      id: jsonString(json['id']),
      referenceId: json['reference_id']?.toString() ?? '',
      companyName: json['company_name'] as String? ?? '',
    );
  }
}