import '../../services/api_service.dart' show BackendSource;
import '../../utils/api_endpoints.dart';
import '../common/bulk_upload_repository.dart';

/// Items' bulk upload (`inventory-management/item/bulk/…`, ERP). Excel, CSV and
/// JSON, each under its own `bulk-upload-<format>` action.
class ItemBulkRepository extends BulkUploadRepository {
  ItemBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend = BackendSource.erp,
  }) : super(
         endpoints: const BulkUploadEndpoints(
           ApiEndpoints.itemBulkBaseUrl,
           filePrefix: 'item_bulk_upload',
         ),
       );
}
