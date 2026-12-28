import '../../models/common/erp_utils_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// What the adjustment list's filter and the new-adjustment form choose from.
class VendorAdjustmentOptions extends ErpOptionSource {
  VendorAdjustmentOptions(VendorAdjustmentRepository repository)
    : super(repository, ApiEndpoints.vendorAdjustmentLookupSuppliers);

  VendorAdjustmentRepository get _repository =>
      repository as VendorAdjustmentRepository;

  /// The company's suppliers that hold an advance or a credit still open. The
  /// lookup is not paged, so there is never a next page.
  late final suppliers = ErpPicker<ErpOption>((search, pageParams) async {
    final company = companyId;
    if (company == null) return null;
    try {
      final found = await _repository.fetchSuppliers(
        companyId: company,
        search: search,
      );
      return UtilsPaginatedList<ErpOption>(
        count: found.length,
        next: null,
        results: List<ErpOption>.of(found),
      );
    } catch (_) {
      return null;
    }
  }, notifyListeners);
}
