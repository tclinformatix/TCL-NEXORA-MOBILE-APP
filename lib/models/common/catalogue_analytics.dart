import 'erp_json.dart';

/// The figures behind a company's catalogue: the items in each category, and of
/// what sort the company's active items are.
class CatalogueAnalytics {
  /// Every category, the fullest first.
  final List<({String name, int items})> categories;

  /// Null when the server would not say.
  final int? activeItems;
  final int stockItems;
  final int serviceItems;
  final int producibleItems;
  final int toolItems;

  const CatalogueAnalytics({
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

  factory CatalogueAnalytics.from({
    required List<Map<String, dynamic>> summary,
    required Map<String, dynamic> distribution,
  }) => CatalogueAnalytics(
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
