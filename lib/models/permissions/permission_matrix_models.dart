int _asInt(dynamic v, [int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

List<Map<String, dynamic>> _asMapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : const [];

/// A cell's state in a role's grid. A pair the catalogue has no permission for
/// is simply absent from [MatrixFeature.cells].
const String cellGranted = 'granted';
const String cellNone = 'none';

bool isGrantedState(String? state) =>
    state == cellGranted || state == 'inherited';

class MatrixAction {
  final String name;
  final String label;

  const MatrixAction({required this.name, required this.label});

  factory MatrixAction.fromJson(Map<String, dynamic> json) => MatrixAction(
    name: json['name']?.toString() ?? '',
    label: json['label']?.toString() ?? json['name']?.toString() ?? '',
  );
}

class MatrixFeature {
  final String name;
  final String label;
  final int depth;
  final String source;
  final String module;
  final String moduleLabel;

  /// While searching: `match`, `descendant` or `ancestor` (shown only so a
  /// match is not orphaned).
  final String? searchMatch;

  /// `{action: state}`.
  final Map<String, String> cells;

  const MatrixFeature({
    required this.name,
    required this.label,
    this.depth = 0,
    this.source = 'hrm',
    required this.module,
    required this.moduleLabel,
    this.searchMatch,
    this.cells = const {},
  });

  factory MatrixFeature.fromJson(Map<String, dynamic> json) {
    final name = json['name']?.toString() ?? '';
    final module = json['module']?.toString() ?? name;
    final cells = <String, String>{};
    final raw = json['cells'];
    if (raw is Map) {
      for (final entry in raw.entries) {
        // The compact shape is `{action: state}`; the full one nests `state`.
        final value = entry.value;
        final state = value is Map ? value['state'] : value;
        if (state != null && state != 'unavailable') {
          cells[entry.key.toString()] = state.toString();
        }
      }
    }
    return MatrixFeature(
      name: name,
      label: json['label']?.toString() ?? name,
      depth: _asInt(json['depth']),
      source: json['source']?.toString() ?? 'hrm',
      module: module,
      moduleLabel: json['module_label']?.toString() ?? module,
      searchMatch: json['search_match']?.toString(),
      cells: cells,
    );
  }
}

/// `permission/matrix/?scope=role&compact=1`. Features arrive grouped by module.
class PermissionMatrixData {
  final List<MatrixAction> actions;
  final List<MatrixFeature> features;
  final int grantedTotal;

  const PermissionMatrixData({
    this.actions = const [],
    this.features = const [],
    this.grantedTotal = 0,
  });

  factory PermissionMatrixData.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'];
    return PermissionMatrixData(
      actions: _asMapList(json['actions']).map(MatrixAction.fromJson).toList(),
      features: _asMapList(
        json['features'],
      ).map(MatrixFeature.fromJson).toList(),
      grantedTotal: totals is Map ? _asInt(totals['granted']) : 0,
    );
  }

  /// Consecutive features sharing a module, in the order they arrived.
  List<MatrixModule> get modules {
    final result = <MatrixModule>[];
    for (final feature in features) {
      if (result.isEmpty || result.last.key != feature.module) {
        result.add(
          MatrixModule(
            key: feature.module,
            label: feature.moduleLabel,
            features: [],
          ),
        );
      }
      result.last.features.add(feature);
    }
    return result;
  }
}

class MatrixModule {
  final String key;
  final String label;
  final List<MatrixFeature> features;

  const MatrixModule({
    required this.key,
    required this.label,
    required this.features,
  });
}

/// One `{feature, action}` pair of a staged change.
typedef PermissionPair = ({String feature, String action});

/// Grants and revokes staged on top of the server's grid. Each entry remembers
/// the state it started from, so it survives a search that hides its feature,
/// and an edit that returns a cell to where it started disappears.
class PermissionDraft {
  final Map<PermissionPair, ({String next, String original})> _pending = {};

  bool get isEmpty => _pending.isEmpty;
  bool get isNotEmpty => _pending.isNotEmpty;
  int get changeCount => _pending.length;

  String? stateOf(MatrixFeature feature, String action) =>
      _pending[(feature: feature.name, action: action)]?.next ??
      feature.cells[action];

  bool isChanged(String feature, String action) =>
      _pending.containsKey((feature: feature, action: action));

  List<PermissionPair> get grants => [
    for (final entry in _pending.entries)
      if (isGrantedState(entry.value.next)) entry.key,
  ];

  List<PermissionPair> get revokes => [
    for (final entry in _pending.entries)
      if (!isGrantedState(entry.value.next)) entry.key,
  ];

  /// Features with at least one staged change.
  Set<String> get changedFeatures => {
    for (final pair in _pending.keys) pair.feature,
  };

  /// Stages [grant] on one cell. A pair the catalogue doesn't have is ignored.
  void set(MatrixFeature feature, String action, bool grant) {
    final key = (feature: feature.name, action: action);
    final original = _pending[key]?.original ?? feature.cells[action];
    if (original == null) return;
    if (isGrantedState(original) == grant) {
      _pending.remove(key);
    } else {
      _pending[key] = (
        next: grant ? cellGranted : cellNone,
        original: original,
      );
    }
  }

  void toggle(MatrixFeature feature, String action) =>
      set(feature, action, !isGrantedState(stateOf(feature, action)));

  bool isRowFullyGranted(MatrixFeature feature) =>
      feature.cells.isNotEmpty &&
      feature.cells.keys.every(
        (action) => isGrantedState(stateOf(feature, action)),
      );

  /// Grants every action on [feature], or clears them all when already granted.
  void toggleRow(MatrixFeature feature) {
    final grant = !isRowFullyGranted(feature);
    for (final action in feature.cells.keys) {
      set(feature, action, grant);
    }
  }

  /// Whether every listed feature offering [action] has it.
  bool isActionFullyGranted(Iterable<MatrixFeature> features, String action) {
    var offered = false;
    for (final feature in features) {
      if (!feature.cells.containsKey(action)) continue;
      offered = true;
      if (!isGrantedState(stateOf(feature, action))) return false;
    }
    return offered;
  }

  void setAction(Iterable<MatrixFeature> features, String action, bool grant) {
    for (final feature in features) {
      set(feature, action, grant);
    }
  }

  /// Drops the changes the server already reflects, after a reload.
  void rebase(Iterable<MatrixFeature> features) {
    for (final feature in features) {
      for (final cell in feature.cells.entries) {
        final key = (feature: feature.name, action: cell.key);
        final staged = _pending[key];
        if (staged == null) continue;
        if (isGrantedState(staged.next) == isGrantedState(cell.value)) {
          _pending.remove(key);
        } else {
          _pending[key] = (next: staged.next, original: cell.value);
        }
      }
    }
  }

  void clear() => _pending.clear();
}

/// A feature a role grants something on, for the summary.
class AccessSummaryFeature {
  final String name;
  final String label;
  final List<String> actionLabels;

  const AccessSummaryFeature({
    required this.name,
    required this.label,
    required this.actionLabels,
  });
}

class AccessSummaryModule {
  final String key;
  final String label;
  final int held;
  final int available;
  final List<AccessSummaryFeature> features;

  const AccessSummaryModule({
    required this.key,
    required this.label,
    required this.held,
    required this.available,
    required this.features,
  });

  bool get isFull => available > 0 && held >= available;
}

/// The grid read the other way round: only what is granted, by module.
class AccessSummary {
  final List<AccessSummaryModule> modules;
  final List<String> emptyModules;
  final int held;
  final int available;

  const AccessSummary({
    this.modules = const [],
    this.emptyModules = const [],
    this.held = 0,
    this.available = 0,
  });

  int get moduleTotal => modules.length + emptyModules.length;
  int get percent => available == 0 ? 0 : (held * 100 / available).round();

  factory AccessSummary.fromMatrix(PermissionMatrixData matrix) {
    final labels = {for (final a in matrix.actions) a.name: a.label};
    final modules = <AccessSummaryModule>[];
    final empty = <String>[];
    var held = 0;
    var available = 0;
    for (final module in matrix.modules) {
      var moduleHeld = 0;
      var moduleAvailable = 0;
      final features = <AccessSummaryFeature>[];
      for (final feature in module.features) {
        moduleAvailable += feature.cells.length;
        final granted = [
          for (final action in matrix.actions)
            if (isGrantedState(feature.cells[action.name]))
              labels[action.name] ?? action.name,
        ];
        if (granted.isEmpty) continue;
        moduleHeld += granted.length;
        features.add(
          AccessSummaryFeature(
            name: feature.name,
            label: feature.label,
            actionLabels: granted,
          ),
        );
      }
      held += moduleHeld;
      available += moduleAvailable;
      if (features.isEmpty) {
        empty.add(module.label);
      } else {
        modules.add(
          AccessSummaryModule(
            key: module.key,
            label: module.label,
            held: moduleHeld,
            available: moduleAvailable,
            features: features,
          ),
        );
      }
    }
    return AccessSummary(
      modules: modules,
      emptyModules: empty,
      held: held,
      available: available,
    );
  }

  /// The modules matching [query] by module, feature or action name.
  List<AccessSummaryModule> search(String query) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return modules;
    final result = <AccessSummaryModule>[];
    for (final module in modules) {
      if (module.label.toLowerCase().contains(term)) {
        result.add(module);
        continue;
      }
      final features = module.features
          .where(
            (f) =>
                f.label.toLowerCase().contains(term) ||
                f.name.toLowerCase().contains(term) ||
                f.actionLabels.any((a) => a.toLowerCase().contains(term)),
          )
          .toList();
      if (features.isEmpty) continue;
      result.add(
        AccessSummaryModule(
          key: module.key,
          label: module.label,
          held: module.held,
          available: module.available,
          features: features,
        ),
      );
    }
    return result;
  }
}
