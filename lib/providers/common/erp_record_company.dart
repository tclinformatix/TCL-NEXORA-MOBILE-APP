import 'erp_feature_provider.dart';

/// For a record's own page: the company its forms pick from. The record does
/// not say, so it comes from the page that led here, else it is the user's own.
mixin ErpRecordCompany on ErpFeatureProvider {
  String? companyId;

  /// The utils endpoint whose companies the page's permission opens.
  String get companyUtilsEndpoint;

  /// Null when it could not be found; the caller says so.
  Future<String?> resolveCompany() async {
    if (companyId != null) return companyId;
    try {
      final companies = (await repository.fetchStatic(
        companyUtilsEndpoint,
      )).companies;
      companyId =
          (companies
                      .where((c) => c.referenceId == ownCompanyReference)
                      .firstOrNull ??
                  companies.firstOrNull)
              ?.id;
    } catch (_) {}
    return companyId;
  }
}
