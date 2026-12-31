import '../../models/common/catalogue_analytics.dart';
import '../../utils/api_endpoints.dart';
import 'erp_api_repository.dart';

/// For the pages that offer the catalogue's figures.
mixin CatalogueAnalyticsReader on ErpApiRepository {
  /// Both answers come from the item analytics, which ask for the right to see
  /// items. As on the web, one the server refuses leaves its figures at nothing.
  Future<CatalogueAnalytics> fetchAnalytics(String companyId) async {
    final query = {'company_id': companyId};
    final (summary, distribution) = await (
      getRows(
        ApiEndpoints.itemCategorySummary,
        query,
      ).catchError((Object _) => <Map<String, dynamic>>[]),
      getJson(
        ApiEndpoints.itemTypeDistribution,
        query,
      ).catchError((Object _) => <String, dynamic>{}),
    ).wait;
    return CatalogueAnalytics.from(
      summary: summary,
      distribution: distribution,
    );
  }
}
