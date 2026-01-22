class CompanyLocationModel {
  final int id;
  final String name;
  final int? companyId;

  const CompanyLocationModel({
    required this.id,
    required this.name,
    this.companyId,
  });

  factory CompanyLocationModel.fromJson(Map<String, dynamic> json) {
    return CompanyLocationModel(
      id: (json['id'] is int) ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      name: (json['name'] ?? json['location_name'] ?? '').toString().trim(),
      companyId: (json['company'] is int)
          ? json['company'] as int
          : int.tryParse('${json['company']}'),
    );
  }
}
