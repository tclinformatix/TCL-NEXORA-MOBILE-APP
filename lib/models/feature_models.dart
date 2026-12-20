import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/feature_registry.dart';

class PrimaryFeatureModel {
  final String? key;
  final int priority;
  final IconData icon;
  final int? id;
  final String? label;
  final bool? hasPermission;
  final List<SecondaryFeatureModel>? children;

  PrimaryFeatureModel({
    required this.key,
    required this.priority,
    required this.icon,
    required this.id,
    required this.label,
    required this.hasPermission,
    required this.children,
  });

  factory PrimaryFeatureModel.fromJsonWithKey(
    String key,
    Map<String, dynamic> json,
  ) {
    final group = FeatureRegistry.listedGroup(key);
    List<SecondaryFeatureModel> children = [];
    if (json['children'] != null && json['children'] is List) {
      final known = {
        for (final feature
            in group == null
                ? const <FeatureSpec>[]
                : FeatureRegistry.listedFeatures(group))
          feature.slug,
        for (final feature
            in group == null
                ? const <FeatureSpec>[]
                : FeatureRegistry.listedFeatures(group))
          ...feature.aliases,
      };
      children = (json['children'] as List<dynamic>)
          .where((e) {
            return known.contains(e['name']);
          })
          .map((e) {
            return SecondaryFeatureModel.fromJson(
              e as Map<String, dynamic>,
              key,
            );
          })
          .toList();
      children = _onePerFeature(children, key);
      children.sort((a, b) => a.priority.compareTo(b.priority));
    }
    return PrimaryFeatureModel(
      key: key,
      priority: FeatureRegistry.groupPriority(key),
      icon: group?.icon ?? Icons.grid_view_outlined,
      id: json['id'] as int?,
      label: _featureLabel(
        group?.label,
        group?.useLocalLabel ?? false,
        json['label'],
      ),
      hasPermission: json['has_permission'] as bool?,
      children: children,
    );
  }
}

/// A server may send one feature under two names (`employee` and the older
/// `employee-list`). Both open the same page, so only one is listed: the one
/// the user may open, else the first.
List<SecondaryFeatureModel> _onePerFeature(
  List<SecondaryFeatureModel> children,
  String groupKey,
) {
  final group = FeatureRegistry.listedGroup(groupKey);
  if (group == null) return children;
  final features = FeatureRegistry.listedFeatures(group);
  final byFeature = <int, SecondaryFeatureModel>{};
  for (final child in children) {
    final index = features.indexWhere((f) => f.answersTo(child.name));
    final kept = byFeature[index];
    if (kept == null ||
        (kept.hasPermission != true && child.hasPermission == true)) {
      byFeature[index] = child;
    }
  }
  return [
    for (final child in children)
      if (identical(
        byFeature[features.indexWhere((f) => f.answersTo(child.name))],
        child,
      ))
        child,
  ];
}

class SecondaryFeatureModel {
  final int? id;
  final int priority;
  final String? name;
  final bool? hasPermission;
  final String? label;
  final String? route;

  SecondaryFeatureModel({
    required this.id,
    required this.priority,
    required this.name,
    required this.hasPermission,
    required this.label,
    this.route,
  });

  factory SecondaryFeatureModel.fromJson(
    Map<String, dynamic> json,
    String groupKey,
  ) {
    final group = FeatureRegistry.listedGroup(groupKey);
    final features = group == null
        ? const <FeatureSpec>[]
        : FeatureRegistry.listedFeatures(group);
    final index = features.indexWhere(
      (feature) => feature.answersTo(json['name'] as String?),
    );
    final feature = index < 0 ? null : features[index];

    return SecondaryFeatureModel(
      id: json['id'] as int?,
      priority: features.isEmpty
          ? 1
          : (index < 0 ? features.length : index) + 1,
      name: json['name'] as String?,
      hasPermission: json['has_permission'] as bool?,
      label: _featureLabel(
        feature?.label,
        feature?.useLocalLabel ?? false,
        json['label'],
      ),
    );
  }
}

/// The name a group or feature is shown under: the server's, unless the
/// feature catalog says `useLocalLabel`. The catalog's name also stands in when
/// the server sends none.
String? _featureLabel(String? local, bool useLocalLabel, Object? serverLabel) {
  final server = serverLabel as String?;
  if (useLocalLabel) return local ?? server;
  return server == null || server.isEmpty ? local : server;
}
