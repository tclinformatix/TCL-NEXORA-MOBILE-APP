import '../../services/api_service.dart' show BackendSource;
import '../../utils/api_endpoints.dart';
import '../common/bulk_upload_repository.dart';

/// Units of measurement's bulk upload (`inventory-management/uom/bulk/…`, ERP).
/// Excel, CSV and JSON, each under its own `bulk-upload-<format>` action.
class UomBulkRepository extends BulkUploadRepository {
  UomBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend = BackendSource.erp,
  }) : super(
         endpoints: const BulkUploadEndpoints(
           ApiEndpoints.uomBulkBaseUrl,
           filePrefix: 'uom_bulk_upload',
         ),
       );
}
