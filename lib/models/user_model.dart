class User {
  final String id;
  final String username;
  final String? email;
  final bool? isEmployee;
  final bool? isVerified;

  User({
    required this.id,
    required this.username,
    required this.email,
    required this.isEmployee,
    required this.isVerified,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      username: json['username'],
      email: json['email'],
      isEmployee: json['is_employee'],
      isVerified: json['is_verified'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'is_employee': isEmployee,
      'is_verified': isVerified,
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
