import '../common/erp_json.dart';

/// The ledger accounts a category can be wired to. The server has three more
/// (sales, sales return, sales discount) that the web neither shows nor sends.
enum CategoryAccount {
  inventory('inventory_account', 'Inventory Account'),
  cogs('cogs_account', 'COGS Account'),
  adjustment('adjustment_account', 'Adjustment Account'),
  wip('wip_account', 'WIP Account'),
  directCost('direct_cost_account', 'Direct Cost Account');

  /// The field the server reads and writes it as.
  final String field;
  final String label;

  const CategoryAccount(this.field, this.label);
}

/// A ledger account a category is wired to.
typedef CategoryAccountRef = ({String id, String name});

class ValuationMethod {
  static const weightedAverage = 'WEIGHTED_AVG';

  /// The server's own, until its utils answer.
  static const defaults = {weightedAverage: 'Weighted Average', 'FIFO': 'FIFO'};
}

/// A category of items, as a list row and as its own page read it.
class ItemCategory {
  final String id;
  final String code;
  final String companyId;
  final String companyName;
  final String name;
  final String? parentId;
  final String parentName;

  /// Sent by the details only.
  final String parentCode;

  final String valuationMethod;
  final String valuationLabel;

  /// Only the accounts that are set.
  final Map<CategoryAccount, CategoryAccountRef> accounts;

  final bool isActive;
  final int priority;
  final int childrenCount;

  const ItemCategory({
    required this.id,
    this.code = '',
    this.companyId = '',
    this.companyName = '',
    this.name = '',
    this.parentId,
    this.parentName = '',
    this.parentCode = '',
    this.valuationMethod = ValuationMethod.weightedAverage,
    this.valuationLabel = '',
    this.accounts = const {},
    this.isActive = true,
    this.priority = 0,
    this.childrenCount = 0,
  });

  String accountName(CategoryAccount account) => accounts[account]?.name ?? '';

  factory ItemCategory.fromJson(Map<String, dynamic> json) => ItemCategory(
    id: erpText(json['id']),
    code: erpText(json['code']),
    companyId: erpText(json['company']),
    companyName: erpText(json['company_name']),
    name: erpText(json['name']),
    parentId: erpOptionalText(json['parent']),
    parentName: erpText(json['parent_name']),
    parentCode: erpText(json['parent_code']),
    valuationMethod: erpText(json['valuation_method']),
    valuationLabel: erpText(
      json['valuation_method_display'] ?? json['valuation_method'],
    ),
    accounts: {
      for (final account in CategoryAccount.values)
        if (erpOptionalText(json[account.field]) case final String id)
          account: (id: id, name: erpText(json['${account.field}_name'])),
    },
    isActive: json['is_active'] != false,
    priority: erpInt(json['category_priority']) ?? 0,
    childrenCount: erpInt(json['children_count']) ?? 0,
  );
}

/// What the create and edit forms send.
class ItemCategoryDraft {
  final String name;
  final String? parentId;
  final String valuationMethod;
  final Map<CategoryAccount, String?> accounts;
  final bool isActive;
  final int priority;

  const ItemCategoryDraft({
    required this.name,
    this.parentId,
    required this.valuationMethod,
    this.accounts = const {},
    this.isActive = true,
    this.priority = 0,
  });

  /// Every field, so that one cleared on screen is cleared on the server.
  Map<String, dynamic> toBody() => {
    'name': name.trim(),
    'parent': parentId,
    'valuation_method': valuationMethod,
    for (final account in CategoryAccount.values)
      account.field: accounts[account],
    'is_active': isActive,
    'category_priority': priority,
  };

  Map<String, dynamic> toCreateBody(String companyId) => {
    'company': companyId,
    ...toBody(),
  };
}

/// What the list's summary sheet shows: the items in each category, and of what
/// sort the company's active items are.
class ItemCategoryAnalytics {
  /// Every category, the fullest first.
  final List<({String name, int items})> categories;

  /// Null when the server would not say.
  final int? activeItems;
  final int stockItems;
  final int serviceItems;
  final int producibleItems;
  final int toolItems;

  const ItemCategoryAnalytics({
    this.categories = const [],
    this.activeItems,
    this.stockItems = 0,
    this.serviceItems = 0,
    this.producibleItems = 0,
    this.toolItems = 0,
  });

  /// The server's count of active items, else the categories' totals, as the
  /// web shows.
  int get totalItems =>
      activeItems ?? categories.fold(0, (sum, c) => sum + c.items);

  factory ItemCategoryAnalytics.from({
    required List<Map<String, dynamic>> summary,
    required Map<String, dynamic> distribution,
  }) => ItemCategoryAnalytics(
    categories: [
      for (final row in summary)
        (
          name: erpText(row['category_name']),
          items: erpInt(row['total_items']) ?? 0,
        ),
    ]..sort((a, b) => b.items.compareTo(a.items)),
    activeItems: erpInt(distribution['total_items']),
    stockItems: erpInt(distribution['stock_items']) ?? 0,
    serviceItems: erpInt(distribution['service_items']) ?? 0,
    producibleItems: erpInt(distribution['producible_items']) ?? 0,
    toolItems: erpInt(distribution['tool_items']) ?? 0,
  );
}
