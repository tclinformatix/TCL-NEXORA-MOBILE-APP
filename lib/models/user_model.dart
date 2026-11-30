class User {
  final String id;
  final String? employeeId;
  final int? companyId;
  final String username;
  final String? email;
  final bool? isStaff;
  final bool? isEmployee;
  final bool? isActive;
  final bool? isVerified;
  final bool? isSuperUser;
  final DateTime dateJoined;
  /// Null for an account that has only been verified: the server sets it on
  /// sign-in, which a new account has not done yet.
  final DateTime? lastLogin;

  User({
    required this.id,
    required this.employeeId,
    required this.companyId,
    required this.username,
    required this.email,
    required this.isStaff,
    required this.isEmployee,
    required this.isActive,
    required this.isVerified,
    required this.isSuperUser,
    required this.dateJoined,
    required this.lastLogin,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      employeeId: json['employee_id'],
      companyId: json['company_id'],
      username: json['username'],
      email: json['email'],
      isStaff: json['is_staff'],
      isEmployee: json['is_employee'],
      isActive: json['is_active'],
      isVerified: json['is_verified'],
      isSuperUser: json['super_user'],
      dateJoined: DateTime.parse(json['date_joined']).toLocal(),
      lastLogin: switch (json['last_login']) {
        final String value => DateTime.parse(value).toLocal(),
        _ => null,
      },
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_id': employeeId,
      'company_id': companyId,
      'username': username,
      'email': email,
      'is_staff': isStaff,
      'is_employee': isEmployee,
      'is_active': isActive,
      'is_verified': isVerified,
      'super_user': isSuperUser,
      'date_joined': dateJoined.toIso8601String(),
      'last_login': lastLogin?.toIso8601String(),
    };
  }
}

class AuthTokens {
  final String access;
  final String refresh;

  AuthTokens({required this.access, required this.refresh});

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    return AuthTokens(
      access: json['access'],
      refresh: json['refresh'],
    );
  }
}
