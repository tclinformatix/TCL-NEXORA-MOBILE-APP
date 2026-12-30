import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// The units a conversion's two sides are picked from. The list's filters and
/// the create form each own one, so searching in one leaves the other alone.
class UomConversionOptions extends ErpOptionSource {
  UomConversionOptions(UomConversionRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.uomConversionUtils);

  late final from = picker<UomOption>('uom', UomOption.fromJson);
  late final to = picker<UomOption>('uom', UomOption.fromJson);

  Future<void> load() => Future.wait([from.load(), to.load()]);
}
