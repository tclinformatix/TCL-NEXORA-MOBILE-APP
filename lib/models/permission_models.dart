import 'package:nexora/utils/json_read.dart';

class PermissionCheckRequest {
  final String feature;
  final String action;

  PermissionCheckRequest(this.feature, this.action);

  Map<String, String> toJson() => {
    "feature_name": feature,
    "action_name": action,
  };
}

class PermissionResult {
  final String feature;
  final String action;
  final bool allowed;
  final String? companyId;
  final PermissionResultDetails details;

  PermissionResult({
    required this.feature,
    required this.action,
    required this.allowed,
    this.companyId,
    required this.details,
  });

  factory PermissionResult.fromJson(Map<String, dynamic> json) {
    return PermissionResult(
      feature: jsonString(json['feature']),
      action: jsonString(json['action']),
      allowed: jsonBool(json['has_permission']),
      companyId: json['company_id'],
      details: PermissionResultDetails.fromJson(jsonMap(json['details'])),
    );
  }

  Map<String, dynamic> toJson() => {
    "feature": feature,
    "action": action,
    "has_permission": allowed,
    "company_id": companyId,
    "details": details.toJson(),
  };

  @override
  String toString() {
    return toJson().toString();
  }
}

class PermissionResultDetails {
  final String source;
  final String? roleName;
  final String? permissionName;
  final String? reason;

  PermissionResultDetails({
    required this.source,
    this.roleName,
    this.permissionName,
    this.reason,
  });

  factory PermissionResultDetails.fromJson(Map<String, dynamic> json) {
    return PermissionResultDetails(
      source: jsonString(json['source']),
      roleName: json['role_name'],
      permissionName: json['permission_name'],
      reason: json['reason'],
    );
  }

  Map<String, dynamic> toJson() => {
    "source": source,
    "role_name": roleName,
    "permission_name": permissionName,
    "reason": reason,
  };
}