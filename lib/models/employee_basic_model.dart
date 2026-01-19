class EmployeeBasic {
  final String employeeId;
  final String? firstName;
  final String? lastName;
  final dynamic company;
  final dynamic workingLocation;
  final dynamic designation;
  final dynamic department;
  final String? joiningDate;
  final String? status;

  const EmployeeBasic({
    required this.employeeId,
    this.firstName,
    this.lastName,
    this.company,
    this.workingLocation,
    this.designation,
    this.department,
    this.joiningDate,
    this.status,
  });

  factory EmployeeBasic.fromJson(Map<String, dynamic> json) {
    return EmployeeBasic(
      employeeId: (json['employee_id'] ?? '').toString(),
      firstName: json['employee_first_name']?.toString(),
      lastName: json['employee_last_name']?.toString(),
      company: json['employee_company'],
      workingLocation: json['employee_working_location'],
      designation: json['employee_designation'],
      department: json['employee_department'],
      joiningDate: json['employee_joining_date']?.toString(),
      status: json['employee_status']?.toString() ?? json['status']?.toString(),
    );
  }

  String get fullName {
    final first = (firstName ?? '').trim();
    final last = (lastName ?? '').trim();
    final combined = [first, last].where((e) => e.isNotEmpty).join(' ');
    return combined.isEmpty ? employeeId : combined;
  }

  String get initials {
    final name = fullName.trim();
    if (name.isEmpty) return '';
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';

    String firstChar(String s) {
      final t = s.trim();
      if (t.isEmpty) return '';
      return t.substring(0, 1);
    }

    if (parts.length == 1) {
      final p = parts.first;
      if (p.length >= 2) return p.substring(0, 2).toUpperCase();
      return p.substring(0, 1).toUpperCase();
    }

    final a = firstChar(parts.first);
    final b = firstChar(parts.last);
    return ('$a$b').toUpperCase();
  }
}
