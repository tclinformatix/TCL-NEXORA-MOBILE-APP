class CompanyDepartmentModel {
  final int id;
  final String name;
  final int? companyId;
  final int? locationId;

  const CompanyDepartmentModel({
    required this.id,
    required this.name,
    this.companyId,
    this.locationId,
  });

  factory CompanyDepartmentModel.fromJson(Map<String, dynamic> json) {
    return CompanyDepartmentModel(
      id: (json['id'] is int) ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      name: (json['name'] ?? json['department_name'] ?? '').toString().trim(),
      companyId: (json['company'] is int)
          ? json['company'] as int
          : int.tryParse('${json['company']}'),
      locationId: (json['company_location'] is int)
          ? json['company_location'] as int
          : int.tryParse('${json['company_location']}'),
    );
  }
}
