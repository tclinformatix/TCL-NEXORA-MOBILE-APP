import 'offboarding_common_models.dart';

// Resignation Policy and Termination Policy are the same record under two names:
// a company's named notice period (`notice_period_name`, `notice_period_days`,
// `description`) that resignations / terminations are filed under. Their
// serializers differ only in the usage count's key.

/// The most days a policy may name.
const int offboardingPolicyMaxDays = offboardingMaxNoticeDays;

/// Response of `utils/?static=true`: only the companies.
class OffboardingPolicyUtilsResponse {
  final List<OffboardingCompanyModel> companies;

  const OffboardingPolicyUtilsResponse({required this.companies});

  factory OffboardingPolicyUtilsResponse.fromJson(Map<String, dynamic> json) {
    return OffboardingPolicyUtilsResponse(
      companies: offboardingCompanies(json['companies']),
    );
  }
}

/// One policy, as a row of `fetch/` and as `{id}/details/` (the same serializer).
class OffboardingPolicyModel {
  final int id;
  final int companyId;
  final String companyName;
  final String name;
  final int days;
  final String? description;

  /// How many resignations / terminations are filed under it. A policy with any
  /// can't be deleted.
  final int linkedCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OffboardingPolicyModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.name,
    required this.days,
    required this.description,
    required this.linkedCount,
    required this.createdAt,
    required this.updatedAt,
  });

  factory OffboardingPolicyModel.fromJson(Map<String, dynamic> json) {
    return OffboardingPolicyModel(
      id: offboardingInt(json['id']),
      companyId: offboardingInt(json['company']),
      companyName: json['company_name']?.toString() ?? '',
      name: json['notice_period_name']?.toString() ?? '',
      days: offboardingInt(json['notice_period_days']),
      description: offboardingNullableString(json['description']),
      // `resignation_count` on a resignation policy, `termination_count` on a
      // termination one.
      linkedCount: offboardingInt(
        json['resignation_count'] ?? json['termination_count'],
      ),
      createdAt: offboardingDate(json['created_at']),
      updatedAt: offboardingDate(json['updated_at']),
    );
  }

  /// `"30 Days"`.
  String get daysLabel => '$days ${days == 1 ? 'Day' : 'Days'}';
}

/// What the policy create / edit form hands back: the caller does the API call.
/// [companyId] is the company a new policy is filed under; an edit never changes
/// it.
class OffboardingPolicyFormData {
  final int companyId;
  final String name;
  final int days;
  final String? description;

  const OffboardingPolicyFormData({
    required this.companyId,
    required this.name,
    required this.days,
    this.description,
  });
}

class OffboardingPolicyListResponse {
  final OffboardingPageInfo page;
  final List<OffboardingPolicyModel> results;

  const OffboardingPolicyListResponse({
    required this.page,
    required this.results,
  });

  factory OffboardingPolicyListResponse.fromJson(Map<String, dynamic> json) {
    return OffboardingPolicyListResponse(
      page: OffboardingPageInfo.fromJson(json),
      results: offboardingResults(json, OffboardingPolicyModel.fromJson),
    );
  }
}
