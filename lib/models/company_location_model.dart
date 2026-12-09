import 'package:nexora/utils/json_read.dart';


class CompanyLocationModel {
  final int id;
  final String companyName;
  final String name;
  final String locationType;
  final String locationIdPrefix;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String stateProvince;
  final String postalCode;
  final String country;
  final String phone;
  final String email;
  final DateTime? openingDate;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String locationCode;
  final int? companyId;

  const CompanyLocationModel({
    required this.id,
    required this.companyName,
    required this.name,
    required this.locationType,
    required this.locationIdPrefix,
    required this.addressLine1,
    required this.addressLine2,
    required this.city,
    required this.stateProvince,
    required this.postalCode,
    required this.country,
    required this.phone,
    required this.email,
    required this.openingDate,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    required this.locationCode,
    this.companyId,
  });

  factory CompanyLocationModel.fromJson(Map<String, dynamic> json) {
    return CompanyLocationModel(
      id: (json['id'] is int) ? jsonInt(json['id']) : int.tryParse('${json['id']}') ?? 0,
      companyName: (json['company_name'] ?? "").toString().trim(),
      name: (json['name'] ?? json['location_name'] ?? '').toString().trim(),
      locationType: (json['location_type'] ?? '').toString().trim(),
      locationIdPrefix: (json['location_id_prefix'] ?? '').toString().trim(),
      addressLine1: (json['address_line1'] ?? '').toString().trim(),
      addressLine2: (json['address_line2'] ?? '').toString().trim(),
      city: (json['city'] ?? '').toString().trim(),
      stateProvince: (json['state_province'] ?? '').toString().trim(),
      postalCode: (json['postal_code'] ?? '').toString().trim(),
      country: (json['country'] ?? '').toString().trim(),
      phone: (json['phone'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      openingDate: json['opening_date'] == null ? null : jsonDate(json['opening_date']).toLocal(),
      isActive: json['is_active'] ?? false,
      createdAt: jsonDate(json['created_at']).toLocal(),
      updatedAt: jsonDate(json['updated_at']).toLocal(),
      locationCode: (json['location_code'] ?? '').toString().trim(),
      companyId: (json['company'] is int)
          ? jsonInt(json['company'])
          : int.tryParse('${json['company']}'),
    );
  }
}
