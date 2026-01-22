class DesignationModel {
  final int id;
  final String title;
  final int? companyId;
  final int? departmentId;

  const DesignationModel({
    required this.id,
    required this.title,
    this.companyId,
    this.departmentId,
  });

  factory DesignationModel.fromJson(Map<String, dynamic> json) {
    return DesignationModel(
      id: (json['id'] is int) ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      title: (json['title'] ?? json['name'] ?? json['designation_title'] ?? '').toString().trim(),
      companyId: (json['company'] is int)
          ? json['company'] as int
          : int.tryParse('${json['company']}'),
      departmentId: (json['department'] is int)
          ? json['department'] as int
          : int.tryParse('${json['department']}'),
    );
  }
}
