import '../../models/common/erp_utils_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// What the bill list's filter and the new-bill form choose from.
class VendorBillOptions extends ErpOptionSource {
  VendorBillOptions(VendorBillRepository repository)
    : super(repository, ApiEndpoints.vendorBillLookupSuppliers);

  VendorBillRepository get _repository => repository as VendorBillRepository;

  /// The company's active suppliers. The lookup is not paged and answers the
  /// first hundred of a search, so there is never a next page.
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
