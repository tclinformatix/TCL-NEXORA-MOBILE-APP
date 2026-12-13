import 'package:nexora/utils/json_read.dart';

const sampleResponse = {
  "id": "edf8f245-144c-4ba9-bfa3-053a71aaf7db",
  "reference_id": "1",
  "reference_source": "hrm",
  "company_name": "Tanvir Constructions Limited",
  "company_legal_name": "Tanvir Constructions Limited",
  "company_short_name": "TCL",
  "company_type": "LC",
  "company_status": "ACTIVE",
  "address_line1": "Rahman's Regnum Center, (10th floor) Plot # 191/1",
  "address_line2": "Tejgaon-Gulshan Link Road, Tejgaon C/A",
  "city": "Dhaka",
  "state_province": "",
  "postal_code": "1207",
  "country": "BD",
  "health": "active",
  "last_synced_at": "2026-01-29T15:05:03.180928+06:00",
  "created_at": "2026-01-29T15:05:03.180928+06:00"
};

class AccountingConfigCompanyModel {
  final String id;
  final String referenceId;
  final String referenceSource;
  final String name;
  final String legalName;
  final String shortName;
  final String type;
  final String status;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String stateProvince;
  final String postalCode;
  final String country;
  final String health;
  final DateTime lastSyncedAt;
  final DateTime createdAt;

  const AccountingConfigCompanyModel({
    required this.id,
    required this.referenceId,
    required this.referenceSource,
    required this.name,
    required this.legalName,
    required this.shortName,
    required this.type,
    required this.status,
    required this.addressLine1,
    required this.addressLine2,
    required this.city,
    required this.stateProvince,
    required this.postalCode,
    required this.country,
    required this.health,
    required this.lastSyncedAt,
    required this.createdAt,
  });

  factory AccountingConfigCompanyModel.fromJson(Map<String, dynamic> json) {
    return AccountingConfigCompanyModel(
      id: (json['id'] ?? '').toString().trim(),
      referenceId: (json['reference_id'] ?? '').toString().trim(),
      referenceSource: (json['reference_source'] ?? '').toString().trim(),
      name: (json['company_name'] ?? '').toString().trim(),
      legalName: (json['company_legal_name'] ?? '').toString().trim(),

      shortName: (json['company_short_name'] ?? '').toString().trim(),
      type: (json['company_type'] ?? '').toString().trim(),
      status: (json['company_status'] ?? '').toString().trim(),
      addressLine1: (json['address_line1'] ?? '').toString().trim(),
      addressLine2: (json['address_line2'] ?? '').toString().trim(),
      city: (json['city'] ?? '').toString().trim(),
      stateProvince: (json['state_province'] ?? '').toString().trim(),
      postalCode: (json['postal_code'] ?? '').toString().trim(),
      country: (json['country'] ?? '').toString().trim(),
      health: (json['health'] ?? '').toString().trim(),
      lastSyncedAt: jsonDate(json['last_synced_at']),
      createdAt: jsonDate(json['created_at']),
    );
  }
}