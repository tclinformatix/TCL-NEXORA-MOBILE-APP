/// The files the chart of accounts exports to; [name] is the server's route.
enum ChartOfAccountsExportFormat {
  pdf('Export PDF', 'pdf'),
  excel('Export Excel', 'xlsx'),
  json('Export JSON', 'json');

  final String label;
  final String extension;

  const ChartOfAccountsExportFormat(this.label, this.extension);
}

/// One account in the chart of accounts, as the ERP's lazy tree sends it
/// (`AccountTreeNodeSerializer`): children are fetched on demand when
/// [hasChildren] is true.
class AccountTreeNode {
  final String id;
  final String code;
  final String name;
  final String accountType;
  final String? normalBalance;
  final String? parentId;
  final String? parentName;
  final String? coaEntityType;
  final String? coaEntityName;
  final String? referenceId;
  final String? description;
  final bool isActive;
  final bool isHeader;
  final bool hasChildren;
  final bool isMatch;

  const AccountTreeNode({
    required this.id,
    required this.code,
    required this.name,
    required this.accountType,
    this.normalBalance,
    this.parentId,
    this.parentName,
    this.coaEntityType,
    this.coaEntityName,
    this.referenceId,
    this.description,
    this.isActive = true,
    this.isHeader = false,
    this.hasChildren = false,
    this.isMatch = false,
  });

  static String? _str(Object? v) {
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  factory AccountTreeNode.fromJson(Map<String, dynamic> json) =>
      AccountTreeNode(
        id: json['id'].toString(),
        code: json['code']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        accountType: json['account_type']?.toString() ?? '',
        normalBalance: _str(json['normal_balance']),
        parentId: _str(json['parent']),
        parentName: _str(json['parent_name']),
        coaEntityType: _str(json['coa_entity_type']),
        coaEntityName: _str(json['coa_entity_name']),
        referenceId: _str(json['reference_id']),
        description: _str(json['description']),
        isActive: json['is_active'] != false,
        isHeader: json['is_header'] == true,
        hasChildren: json['has_children'] == true,
        isMatch: json['is_match'] == true,
      );
}

/// The top of every tree: the company's mother COA, and each entity's COA
/// keyed by its `reference_id`.
class AccountTreeRoots {
  final List<AccountTreeNode> motherCoa;
  final Map<String, List<AccountTreeNode>> entityCoa;

  const AccountTreeRoots({
    this.motherCoa = const [],
    this.entityCoa = const {},
  });

  bool get isEmpty =>
      motherCoa.isEmpty && entityCoa.values.every((l) => l.isEmpty);

  static List<AccountTreeNode> _nodes(Object? list) => [
    for (final e in (list as List? ?? const []))
      AccountTreeNode.fromJson((e as Map).cast<String, dynamic>()),
  ];

  factory AccountTreeRoots.fromJson(Map<String, dynamic> json) =>
      AccountTreeRoots(
        motherCoa: _nodes(json['mother_coa']),
        entityCoa: {
          for (final MapEntry(:key, :value)
              in ((json['entity_coa'] as Map?) ?? const {}).entries)
            key.toString(): _nodes(value),
        },
      );
}
