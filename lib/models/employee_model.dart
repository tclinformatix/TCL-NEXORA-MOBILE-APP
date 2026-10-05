import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/app_theme.dart';

class EmployeeModel {
  final String employeeId;

  final String? firstName;
  final String? middleName;
  final String? lastName;
  final String? fullName;
  final String? formattedName;

  final String? contactNumber;
  final String? email;
  final String? photoUrl;

  final String? companyName;
  final String? departmentName;
  final String? designationName;
  final String? workingLocationName;

  final int? company;
  final int? designation;
  final int? department;
  final int? workingLocation;
  final int? appointmentLocation;
  final int? salaryLocation;

  final String? status;

  final String? hiringDate;
  final String? joiningDate;
  final String? terminationDate;
  final String? resignedDate;
  final String? retiredDate;

  static Map<String, Color> statusColors = {
    'Active': Colors.green.shade400,
    'Inactive': AppTheme.primaryColor,
    'Terminated': AppTheme.dangerColor,
    'Resigned': Colors.cyan.shade700,
  };

  const EmployeeModel({
    required this.employeeId,
    this.firstName,
    this.middleName,
    this.lastName,
    this.fullName,
    this.formattedName,
    this.contactNumber,
    this.email,
    this.photoUrl,
    this.companyName,
    this.departmentName,
    this.designationName,
    this.workingLocationName,
    this.company,
    this.designation,
    this.department,
    this.workingLocation,
    this.appointmentLocation,
    this.salaryLocation,
    this.status,
    this.joiningDate,
    this.hiringDate,
    this.terminationDate,
    this.resignedDate,
    this.retiredDate,
  });

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    return EmployeeModel(
      employeeId: (json['employee_id'] ?? '').toString(),
      firstName: json['employee_first_name']?.toString().trim(),
      middleName: json['employee_middle_name']?.toString().trim(),
      lastName: json['employee_last_name']?.toString().trim(),
      fullName: json['employee_full_name']?.toString().trim(),
      formattedName: json['employee_formatted_name']?.toString().trim(),
      contactNumber: json['employee_contact_number']?.toString().trim(),
      email: json['employee_email']?.toString().trim(),
      photoUrl: json['employee_photo_url']?.toString().trim(),
      companyName: json['employee_company_name']?.toString().trim(),
      departmentName: json['employee_department_name']?.toString().trim(),
      designationName: json['employee_designation_name']?.toString().trim(),
      workingLocationName: json['employee_working_location_name']?.toString().trim(),
      company: json['employee_company'],
      designation: json['employee_designation'],
      department: json['employee_department'],
      workingLocation: json['employee_working_location'],
      appointmentLocation: json['employee_appointment_location'],
      salaryLocation: json['employee_salary_location'],
      status: json['employee_status']?.toString() ?? json['status']?.toString(),
      joiningDate: json['employee_joining_date']?.toString(),
      hiringDate: json['employee_hiring_date']?.toString(),
      terminationDate: json['employee_termination_date']?.toString(),
      resignedDate: json['employee_resigned_date']?.toString(),
      retiredDate: json['employee_retired_date']?.toString(),
    );
  }

  // String get fullName {
  //   final first = (firstName ?? '').trim();
  //   final last = (lastName ?? '').trim();
  //   final combined = [first, last].where((e) => e.isNotEmpty).join(' ');
  //   return combined.isEmpty ? employeeId : combined;
  // }

  String get initials {
    String? fullName = this.fullName ?? "$firstName $middleName $lastName";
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
