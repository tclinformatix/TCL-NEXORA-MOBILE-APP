/// The logged-in user's full profile, as returned by
/// `/system_manager/common-properties/my-profile/`.
class UserProfileModel {
  final String userId;
  final bool isSuperuser;
  final bool isEmployee;
  final String employeeId;
  final String fullName;
  final String? picture;
  final String employeeStatus;
  final ProfileNamedRef? workingLocation;
  final ProfileNamedRef? department;
  final ProfileDesignation? designation;
  final String gender;
  final String dateOfBirth;
  final String bloodGroup;
  final ProfileCompany? company;
  final ProfileContactInformation contactInformation;

  const UserProfileModel({
    required this.userId,
    required this.isSuperuser,
    required this.isEmployee,
    required this.employeeId,
    required this.fullName,
    required this.picture,
    required this.employeeStatus,
    required this.workingLocation,
    required this.department,
    required this.designation,
    required this.gender,
    required this.dateOfBirth,
    required this.bloodGroup,
    required this.company,
    required this.contactInformation,
  });

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    return UserProfileModel(
      userId: _asString(json['user_id']),
      isSuperuser: json['is_superuser'] == true,
      isEmployee: json['is_employee'] == true,
      employeeId: _asString(json['employee_id']),
      fullName: _asString(json['full_name']),
      picture: _asNullableString(json['picture']),
      employeeStatus: _asString(json['employee_status']),
      workingLocation: _asNullableRef(json['working_location']),
      department: _asNullableRef(json['department']),
      designation: json['designation'] is Map
          ? ProfileDesignation.fromJson(_asMap(json['designation']))
          : null,
      gender: _asString(json['gender']),
      dateOfBirth: _asString(json['date_of_birth']),
      bloodGroup: _asString(json['blood_group']),
      company: json['company'] is Map
          ? ProfileCompany.fromJson(_asMap(json['company']))
          : null,
      contactInformation: ProfileContactInformation.fromJson(
        _asMap(json['contact_information']),
      ),
    );
  }

  /// Returns a copy with [picture] replaced — used to optimistically reflect
  /// a freshly-uploaded photo before the full profile is refetched.
  UserProfileModel copyWithPicture(String picture) {
    return UserProfileModel(
      userId: userId,
      isSuperuser: isSuperuser,
      isEmployee: isEmployee,
      employeeId: employeeId,
      fullName: fullName,
      picture: picture,
      employeeStatus: employeeStatus,
      workingLocation: workingLocation,
      department: department,
      designation: designation,
      gender: gender,
      dateOfBirth: dateOfBirth,
      bloodGroup: bloodGroup,
      company: company,
      contactInformation: contactInformation,
    );
  }
}

class ProfileNamedRef {
  final int? id;
  final String name;

  const ProfileNamedRef({required this.id, required this.name});

  factory ProfileNamedRef.fromJson(Map<String, dynamic> json) {
    return ProfileNamedRef(
      id: _asNullableInt(json['id']),
      name: _asString(json['name']),
    );
  }
}

class ProfileDesignation {
  final int? id;
  final String title;

  const ProfileDesignation({required this.id, required this.title});

  factory ProfileDesignation.fromJson(Map<String, dynamic> json) {
    return ProfileDesignation(
      id: _asNullableInt(json['id']),
      title: _asString(json['title']),
    );
  }
}

class ProfileCompany {
  final int? id;
  final String companyUuid;
  final String name;
  final String? shortName;
  final String? logo;

  const ProfileCompany({
    required this.id,
    required this.companyUuid,
    required this.name,
    required this.shortName,
    required this.logo,
  });

  factory ProfileCompany.fromJson(Map<String, dynamic> json) {
    return ProfileCompany(
      id: _asNullableInt(json['id']),
      companyUuid: _asString(json['company_uuid']),
      name: _asString(json['name']),
      shortName: _asNullableString(json['short_name']),
      logo: _asNullableString(json['logo']),
    );
  }
}

class ProfileContactInformation {
  final String personalContactNo;
  final String alternativeContactNo;
  final String officeContactNo;
  final String personalEmail;
  final String officeEmail;
  final String presentAddress;
  final String permanentAddress;

  const ProfileContactInformation({
    required this.personalContactNo,
    required this.alternativeContactNo,
    required this.officeContactNo,
    required this.personalEmail,
    required this.officeEmail,
    required this.presentAddress,
    required this.permanentAddress,
  });

  factory ProfileContactInformation.fromJson(Map<String, dynamic> json) {
    return ProfileContactInformation(
      personalContactNo: _asString(json['personal_contact_no']),
      alternativeContactNo: _asString(json['alternative_contact_no']),
      officeContactNo: _asString(json['office_contact_no']),
      personalEmail: _asString(json['personal_email']),
      officeEmail: _asString(json['office_email']),
      presentAddress: _asString(json['present_address']),
      permanentAddress: _asString(json['permanent_address']),
    );
  }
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

ProfileNamedRef? _asNullableRef(dynamic value) {
  if (value is! Map) return null;
  return ProfileNamedRef.fromJson(_asMap(value));
}
