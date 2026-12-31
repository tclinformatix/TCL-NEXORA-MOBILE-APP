import '../../services/api_service.dart' show BackendSource;
import '../../utils/api_endpoints.dart';
import '../common/bulk_upload_repository.dart';

/// Item sub-categories' bulk upload
/// (`inventory-management/item-subcategory/bulk/…`, ERP). Excel, CSV and JSON,
/// each under its own `bulk-upload-<format>` action.
class ItemSubCategoryBulkRepository extends BulkUploadRepository {
  ItemSubCategoryBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend = BackendSource.erp,
  }) : super(
         endpoints: const BulkUploadEndpoints(
           ApiEndpoints.itemSubCategoryBulkBaseUrl,
           filePrefix: 'item_subcategory_bulk_upload',
         ),
       );
}
