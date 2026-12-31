import 'package:file_saver/file_saver.dart';

import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import 'http_repository_base.dart';

export '../../services/api_service.dart' show BackendSource;
export '../../services/download_manager.dart' show DownloadResult;

/// The two files a report engine builds of one report.
enum ReportFileFormat {
  pdf('pdf', 'pdf', 'PDF', MimeType.pdf),
  excel('excel', 'xlsx', 'Excel', MimeType.microsoftExcel);

  const ReportFileFormat(
    this.segment,
    this.extension,
    this.label,
    this.mimeType,
  );

  /// The route segment (`{slug}/excel/`).
  final String segment;
  final String extension;
  final String label;
  final MimeType mimeType;
}

/// Saves a company's report (`{reports}/{slug}/{pdf|excel}/`) to the Downloads
/// folder. The report engines of both services share these routes.
class ReportFileRepository extends HttpRepositoryBase with RepositoryDownloads {
  @override
  final DownloadManager downloadManager;

  ReportFileRepository({
    required super.apiService,
    required this.downloadManager,
    super.backend = BackendSource.erp,
  });

  /// [reportsUrl] is the module's report base, such as
  /// `/inventory-management/reports`.
  Future<DownloadResult> save({
    required String reportsUrl,
    required String slug,
    required ReportFileFormat format,
    required String companyId,
    required String fileName,

    /// The report's own filters, over the company.
    Map<String, String> params = const {},
  }) => download(
    endpoint: '$reportsUrl/$slug/${format.segment}/',
    queryParams: {'company_id': companyId, ...params},
    fileName: '$fileName.${format.extension}',
    mimeType: format.mimeType,
    failureMessage: 'Failed to export the report',
  );
}
