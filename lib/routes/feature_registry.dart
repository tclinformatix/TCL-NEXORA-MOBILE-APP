import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/feature_catalog.dart';

/// The drawer section a group of features sits under.
enum DrawerSection {
  hrm('HRM'),
  erp('ERP'),
  system('System');

  const DrawerSection(this.label);
  final String label;
}

/// The page a web link to a record (`/loan/my-loans/12`) opens.
///
/// By default it is named by the same web segments as the feature's list page
/// ([FeatureSpec.web]); [web] says otherwise.
class RecordLink {
  RecordLink(this.route, {this.args, this.web, this.stringId = false});

  /// The details screen. Its builder stays in `AppRoutes`: a details screen is
  /// reached from places a feature's list is not.
  final String route;

  /// What the details screen is given. By default, the record's id.
  final Object Function(int id, int? companyId)? args;

  /// The web segments that name this record, if not the feature's own page's.
  final List<String>? web;

  /// The id is a UUID (ERP records), passed on as the text it is.
  final bool stringId;
}

/// One feature: a page the backend knows by [slug], that the drawer lists and
/// that web links can open. **This is the one place a feature is described**;
/// the drawer, route table, deep links, permission list and page finder all
/// read it.
class FeatureSpec {
  FeatureSpec(
    this.slug,
    this.label, {
    this.aliases = const [],
    this.useLocalLabel = false,
    String? route,
    this.screen,
    this.web,
    this.record,
    this.listArguments,
    this.listed = true,
  }) : _route = route;

  /// The backend's feature key. Also what the server's permission list calls it.
  final String slug;

  /// Other keys a server sends for this same feature (the web menu's key, or an
  /// older server's). They open the same page, under this feature's [label].
  final List<String> aliases;

  /// Whether the server's [key] names this feature.
  bool answersTo(String? key) => key == slug || aliases.contains(key);

  /// The name shown, unless the server sends one. With [useLocalLabel] it is
  /// always this, whatever the server sends.
  final String label;
  final bool useLocalLabel;

  final String? _route;

  /// The screen the drawer opens. Omit for a feature the app has not built yet:
  /// it is then left out of search and opens "not found" from the drawer.
  final WidgetBuilder? screen;

  /// The web path segments that name this page, when they are not just the
  /// [slug] (`/loan/my-loans` is the `my-loans` page). A listed, built feature
  /// is reachable by its slug without saying anything; a page the drawer does
  /// not list is reachable by a link only if it says so here. The same names
  /// open its [record]s.
  final List<String>? web;

  /// The page a web link to one of this feature's records opens.
  final RecordLink? record;

  /// For a list page a link can open pre-filled: what the link's query gives.
  final Object? Function(Map<String, String> query)? listArguments;

  /// False for a page the app can open (a link, a push) but the drawer does not
  /// list. Flip to true to show it.
  final bool listed;

  /// The route this feature opens. An explicit one (a constant other screens
  /// also navigate to), else `/<group>/<slug>` for a built feature, else the
  /// "not found" path the drawer opens for one that is not built.
  String routeIn(String groupKey) =>
      _route ??
      (screen != null
          ? '/$groupKey/$slug'
          : AppRoutes.featureRoute(groupKey: groupKey, featureName: slug));
}

/// A group of features: one expandable entry of the drawer.
class FeatureGroupSpec {
  FeatureGroupSpec({
    required this.key,
    required this.label,
    required this.icon,
    required this.features,
    this.useLocalLabel = false,
    this.section = DrawerSection.hrm,
    this.listed = true,
  });

  final String key;

  /// The group's name, shown unless the server sends one ([useLocalLabel]
  /// makes it always this).
  final String label;
  final bool useLocalLabel;
  final IconData icon;
  final DrawerSection section;

  /// In the order the drawer shows them.
  final List<FeatureSpec> features;

  /// False for a group the app has pages for but the drawer does not show.
  final bool listed;
}

/// A feature with the group it is in and the route it opens.
typedef PlacedFeature = ({
  FeatureGroupSpec group,
  FeatureSpec feature,
  String route,
});

/// Lookups over the catalog (`feature_catalog.dart`), built once.
class FeatureRegistry {
  FeatureRegistry._();

  static final List<FeatureGroupSpec> groups = buildFeatureCatalog();

  /// The groups the drawer shows, in order: section by section as
  /// [DrawerSection] declares them (System last, above Settings and About App),
  /// and in catalog order within a section.
  static final List<FeatureGroupSpec> listedGroups = [
    for (final section in DrawerSection.values)
      for (final group in groups)
        if (group.listed && group.section == section) group,
  ];

  static FeatureGroupSpec? listedGroup(String key) {
    for (final group in listedGroups) {
      if (group.key == key) return group;
    }
    return null;
  }

  /// The features the drawer shows in [group], in order.
  static List<FeatureSpec> listedFeatures(FeatureGroupSpec group) => [
    for (final feature in group.features)
      if (feature.listed) feature,
  ];

  /// The drawer position of the group [key], from 1; past the end for one the
  /// drawer does not list.
  static int groupPriority(String key) {
    final index = listedGroups.indexWhere((group) => group.key == key);
    return index < 0 ? listedGroups.length + 1 : index + 1;
  }

  /// The drawer section of the group [key], HRM for one it does not know.
  static DrawerSection sectionOf(String key) {
    for (final group in groups) {
      if (group.key == key) return group.section;
    }
    return DrawerSection.hrm;
  }

  /// Every feature, in catalog order.
  static final List<PlacedFeature> all = [
    for (final group in groups)
      for (final feature in group.features)
        (group: group, feature: feature, route: feature.routeIn(group.key)),
  ];

  static final Map<String, Map<String, PlacedFeature>> _bySlug = () {
    final map = <String, Map<String, PlacedFeature>>{};
    for (final placed in all) {
      final inGroup = map[placed.group.key] ??= {};
      inGroup[placed.feature.slug] = placed;
      for (final alias in placed.feature.aliases) {
        inGroup[alias] = placed;
      }
    }
    return map;
  }();

  static final Map<String, PlacedFeature> _byRoute = {
    for (final placed in all.reversed) placed.route: placed,
  };

  /// The route the feature [slug] of group [groupKey] opens: a registered
  /// route, or, for a feature the catalog does not know, the "not found" path.
  static String routeFor(String groupKey, String slug) =>
      _bySlug[groupKey]?[slug]?.route ??
      AppRoutes.featureRoute(groupKey: groupKey, featureName: slug);

  /// The feature that opens [route], if one does.
  static PlacedFeature? featureAt(String route) => _byRoute[route];

  /// The screens of every feature that has one, by route.
  static Map<String, WidgetBuilder> get screens => {
    for (final placed in all)
      if (placed.feature.screen != null) placed.route: placed.feature.screen!,
  };

  // ── Web links ─────────────────────────────────────────────────────────────

  /// The web segments that name [placed]'s page: what it says, else its slug
  /// when the drawer lists it and the app has built it, else none.
  static List<String> webSegmentsOf(PlacedFeature placed) {
    final feature = placed.feature;
    if (feature.web != null) return feature.web!;
    final reachable =
        placed.group.listed && feature.listed && feature.screen != null;
    return reachable ? [feature.slug] : const [];
  }

  static List<String> _recordSegmentsOf(PlacedFeature placed) =>
      placed.feature.record?.web ?? webSegmentsOf(placed);

  /// Features by the web segment that names their page. A segment two
  /// features claim is a mistake ([duplicateWebSegments]; a test checks it).
  static final Map<String, PlacedFeature> byWebSegment = {
    for (final placed in all.reversed)
      for (final segment in webSegmentsOf(placed)) segment: placed,
  };

  /// Records by the web segment that names them.
  static final Map<String, ({PlacedFeature feature, RecordLink link})>
  recordByWebSegment = {
    for (final placed in all.reversed)
      if (placed.feature.record case final link?)
        for (final segment in _recordSegmentsOf(placed))
          segment: (feature: placed, link: link),
  };

  /// Web segments claimed by more than one feature (a link must mean one
  /// thing; a test checks this).
  static List<String> get duplicateWebSegments =>
      _duplicates(all.expand(webSegmentsOf));

  static List<String> get duplicateRecordSegments => _duplicates(
    all.where((p) => p.feature.record != null).expand(_recordSegmentsOf),
  );

  static List<String> _duplicates(Iterable<String> values) {
    final seen = <String>{};
    return {
      for (final v in values)
        if (!seen.add(v)) v,
    }.toList();
  }
}
