class BoqUtilsCompanyModel {
  final String id;
  final String referenceId;
  final String companyName;

  BoqUtilsCompanyModel({required this.id, required this.referenceId, required this.companyName});

  factory BoqUtilsCompanyModel.fromJson(Map<String, dynamic> json) => BoqUtilsCompanyModel(
    id: json['id'] ?? '',
    referenceId: (json['reference_id'] ?? '').toString(),
    companyName: json['company_name'] ?? '',
  );
}

class BoqUtilsProjectModel {
  final String projectCode;
  final String projectName;
  final String? shortName;
  final String projectTypeName;
  final String companyName;
  final int worksCount;

  BoqUtilsProjectModel({
    required this.projectCode,
    required this.projectName,
    this.shortName,
    required this.projectTypeName,
    required this.companyName,
    required this.worksCount,
  });

  factory BoqUtilsProjectModel.fromJson(Map<String, dynamic> json) => BoqUtilsProjectModel(
    projectCode: json['project_code'] ?? '',
    projectName: json['project_name'] ?? '',
    shortName: json['short_name']?.toString(),
    projectTypeName: json['project_type_name'] ?? '',
    companyName: json['company_name'] ?? '',
    worksCount: json['works_count'] ?? 0,
  );
}

class BoqUtilsProjectWorkModel {
  final String projectWorkId;
  final String projectWorkName;
  final String projectName;
  final String projectCode;
  final String projectWorkStatus;
  final String statusDisplay;
  final int? boqHeaderPk;

  BoqUtilsProjectWorkModel({
    required this.projectWorkId,
    required this.projectWorkName,
    required this.projectName,
    required this.projectCode,
    required this.projectWorkStatus,
    required this.statusDisplay,
    this.boqHeaderPk,
  });

  factory BoqUtilsProjectWorkModel.fromJson(Map<String, dynamic> json) => BoqUtilsProjectWorkModel(
    projectWorkId: json['project_work_id'] ?? '',
    projectWorkName: json['project_work_name'] ?? '',
    projectName: json['project_name'] ?? '',
    projectCode: json['project_code'] ?? '',
    projectWorkStatus: json['project_work_status'] ?? '',
    statusDisplay: json['status_display'] ?? '',
    boqHeaderPk: json['boq_header_pk'] as int?,
  );
}

class BoqHeaderUtilsModel {
  final List<BoqUtilsCompanyModel> companies;
  final List<String> statuses;
  final List<BoqUtilsProjectModel> projects;
  final List<BoqUtilsProjectWorkModel> projectWorks;

  BoqHeaderUtilsModel({
    required this.companies,
    required this.statuses,
    required this.projects,
    required this.projectWorks,
  });

  factory BoqHeaderUtilsModel.fromJson(Map<String, dynamic> json) => BoqHeaderUtilsModel(
    companies: (json['companies'] as List? ?? [])
        .map((e) => BoqUtilsCompanyModel.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    statuses: (json['boq_header_statuses'] as List? ?? [])
        .map((e) => e.toString())
        .toList(growable: false),
    projects: (json['projects'] as List? ?? [])
        .map((e) => BoqUtilsProjectModel.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    projectWorks: (json['project_works'] as List? ?? [])
        .map((e) => BoqUtilsProjectWorkModel.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

class BoqWorkBreakdownUtilsModel {
  final int pk;
  final String name;
  final String code;

  BoqWorkBreakdownUtilsModel({required this.pk, required this.name, required this.code});

  factory BoqWorkBreakdownUtilsModel.fromJson(Map<String, dynamic> json) => BoqWorkBreakdownUtilsModel(
    pk: json['pk'] ?? 0,
    name: json['name'] ?? '',
    code: json['code'] ?? '',
  );
}