import '../utils_company_model.dart';
import 'erp_json.dart';

// What the ERP microservices' `utils/` endpoints send that every module reads
// the same way: the companies, the choice lists, and the pickable records.

Map<String, String> _choiceList(dynamic value) => value is Map
    ? value.map((k, v) => MapEntry(k.toString(), v.toString()))
    : const {};

/// The answer of a `utils/?static=true` call: the companies, and every choice
/// list the endpoint sends, by its key.
///
/// A module reads the lists it needs with [choice], or through an extension on
/// this class that names them (see the asset module's `AssetChoices`).
class ErpStatic {
  final List<UtilsCompanyModel> companies;

  /// Every `key → label` map in the answer, by the answer's own key.
  final Map<String, Map<String, String>> lists;

  const ErpStatic({this.companies = const [], this.lists = const {}});

  factory ErpStatic.fromJson(Map<String, dynamic> json) => ErpStatic(
    companies: erpRowsOf(
      json['companies'],
    ).map(UtilsCompanyModel.fromJson).toList(growable: false),
    lists: {
      for (final entry in json.entries)
        if (entry.value is Map) entry.key: _choiceList(entry.value),
    },
  );

  /// The choice list sent under [key], or an empty one.
  Map<String, String> choice(String key) => lists[key] ?? const {};

  /// The statuses of whatever the page lists. Every endpoint names them its
  /// own way (`status`, `asset_status`, `raised_for_po_status`, ...); the
  /// plain `status` wins, then the first key ending in `_status`.
  Map<String, String> get statuses {
    final plain = lists['status'];
    if (plain != null) return plain;
    for (final entry in lists.entries) {
      if (entry.key.endsWith('_status')) return entry.value;
    }
    return const {};
  }
}

/// A pickable record: an id and what to show for it.
class ErpOption {
  final String id;
  final String label;

  const ErpOption({required this.id, required this.label});

  /// Some lists send `id`, the signatory pages `pk`.
  factory ErpOption.fromJson(Map<String, dynamic> json) => ErpOption(
    id: erpText(json['id'] ?? json['pk']),
    label: erpText(json['name']),
  );
}

class ErpEmployee {
  final String id;
  final String name;
  final String? designation;

  const ErpEmployee({required this.id, required this.name, this.designation});

  String get label => '$name ($id)';

  factory ErpEmployee.fromJson(Map<String, dynamic> json) => ErpEmployee(
    id: erpText(json['employee_id']),
    name: erpText(json['employee_full_name']),
    designation: erpOptionalText(json['employee_designation_title']),
  );
}
