class PrimaryFeatureModel {
  final String? key;
  final int? id;
  final String? label;
  final bool? hasPermission;
  final List<SecondaryFeatureModel>? children;

  PrimaryFeatureModel({
    required this.key,
    required this.id,
    required this.label,
    required this.hasPermission,
    required this.children,
  });

  factory PrimaryFeatureModel.fromJson(Map<String, dynamic> json) {
    return PrimaryFeatureModel(
      key: null,
      id: json['id'] as int?,
      label: json['label'] as String?,
      hasPermission: json['has_permission'] as bool?,
      children: json['children'] != null && json['children'] is List ? (json['children'] as List<dynamic>?)?.map((e) {
        return SecondaryFeatureModel.fromJson(e as Map<String, dynamic>);
      }).toList() : null,
    );
  }

  factory PrimaryFeatureModel.fromJsonWithKey(String key, Map<String, dynamic> json) {
    return PrimaryFeatureModel(
      key: key,
      id: json['id'] as int?,
      label: json['label'] as String?,
      hasPermission: json['has_permission'] as bool?,
      children: json['children'] != null && json['children'] is List ? (json['children'] as List<dynamic>?)?.map((e) {
        return SecondaryFeatureModel.fromJson(e as Map<String, dynamic>);
      }).toList() : null,
    );
  }
}

class SecondaryFeatureModel {
  final int? id;
  final String? name;
  final bool? hasPermission;
  final String? label;

  SecondaryFeatureModel({
    required this.id,
    required this.name,
    required this.hasPermission,
    required this.label,
  });

  factory SecondaryFeatureModel.fromJson(Map<String, dynamic> json) {
    return SecondaryFeatureModel(
      id: json['id'] as int?,
      name: json['name'] as String?,
      hasPermission: json['has_permission'] as bool?,
      label: json['label'] as String?,
    );
  }
}