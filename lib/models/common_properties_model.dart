class CommonProperties {
  final CommonPropertiesUser user;
  final CommonPropertiesCompany company;

  const CommonProperties({
    required this.user,
    required this.company,
  });

  factory CommonProperties.fromJson(Map<String, dynamic> json) {
    return CommonProperties(
      user: CommonPropertiesUser.fromJson(_asMap(json['user'])),
      company: CommonPropertiesCompany.fromJson(_asMap(json['company'])),
    );
  }
}

class CommonPropertiesUser {
  final String id;
  final bool isSuperuser;
  final String fullName;
  final String employeeId;
  final String? profilePhotoUrl;
  final String designation;
  final String email;
  final int? designationId;
  final int? departmentId;
  final int? appointmentLocationId;
  final int? workingLocationId;

  const CommonPropertiesUser({
    required this.id,
    required this.isSuperuser,
    required this.fullName,
    required this.employeeId,
    required this.profilePhotoUrl,
    required this.designation,
    required this.email,
    required this.designationId,
    required this.departmentId,
    required this.appointmentLocationId,
    required this.workingLocationId,
  });

  factory CommonPropertiesUser.fromJson(Map<String, dynamic> json) {
    return CommonPropertiesUser(
      id: _asString(json['id']),
      isSuperuser: json['is_superuser'] == true,
      fullName: _asString(json['full_name']),
      employeeId: _asString(json['employee_id']),
      profilePhotoUrl: _asNullableString(json['profile_photo_url']),
      designation: _asString(json['designation']),
      email: _asString(json['email']),
      designationId: _asNullableInt(json['designation_id']),
      departmentId: _asNullableInt(json['department_id']),
      appointmentLocationId: _asNullableInt(json['appointment_location_id']),
      workingLocationId: _asNullableInt(json['working_location_id']),
    );
  }
}

class CommonPropertiesCompany {
  final int? id;
  final String companyUuid;
  final String name;
  final String? shortName;
  final String? logo;
  final String? bigLogo;
  final String? smallLogo;
  final String? favicon;

  const CommonPropertiesCompany({
    required this.id,
    required this.companyUuid,
    required this.name,
    required this.shortName,
    required this.logo,
    required this.bigLogo,
    required this.smallLogo,
    required this.favicon,
  });

  factory CommonPropertiesCompany.fromJson(Map<String, dynamic> json) {
    return CommonPropertiesCompany(
      id: _asNullableInt(json['id']),
      companyUuid: _asString(json['company_uuid']),
      name: _asString(json['name']),
      shortName: _asNullableString(json['short_name']),
      logo: _asNullableString(json['logo']),
      bigLogo: _asNullableString(json['big_logo']),
      smallLogo: _asNullableString(json['small_logo']),
      favicon: _asNullableString(json['favicon']),
    );
  }

  /// The API-defined preference order for the drawer branding image.
  String? get preferredLogoUrl => logo ?? smallLogo;
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return const <String, dynamic>{};
}

String _asString(dynamic value) => value?.toString().trim() ?? '';

String? _asNullableString(dynamic value) {
  final string = _asString(value);
  return string.isEmpty ? null : string;
}

int? _asNullableInt(dynamic value) {
  if (value is int) return value;
  return int.tryParse(_asString(value));
}
