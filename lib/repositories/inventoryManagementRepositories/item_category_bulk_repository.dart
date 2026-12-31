import '../../services/api_service.dart' show BackendSource;
import '../../utils/api_endpoints.dart';
import '../common/bulk_upload_repository.dart';

/// Item categories' bulk upload (`inventory-management/item-category/bulk/…`,
/// ERP). Excel, CSV and JSON, each under its own `bulk-upload-<format>` action.
class ItemCategoryBulkRepository extends BulkUploadRepository {
  ItemCategoryBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend = BackendSource.erp,
  }) : super(
         endpoints: const BulkUploadEndpoints(
           ApiEndpoints.itemCategoryBulkBaseUrl,
           filePrefix: 'item_category_bulk_upload',
         ),
       );
}
