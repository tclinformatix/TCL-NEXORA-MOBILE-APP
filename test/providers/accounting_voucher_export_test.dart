import 'package:file_saver/file_saver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_voucher_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:toastification/toastification.dart';

/// Only the URLs the exports are built from.
class _FakeVoucherRepository extends Fake
    implements AccountingVoucherRepository {
  @override
  String buildVoucherExportPdfUrl({required String voucherUuid}) =>
      'https://erp.test/pdf/$voucherUuid';

  @override
  String buildVoucherExportExcelUrl({required String voucherUuid}) =>
      'https://erp.test/excel/$voucherUuid';
}

class _Download {
  final String url;
  final String fileName;
  final MimeType mimeType;

  const _Download(this.url, this.fileName, this.mimeType);
}

class _FakeDownloadManager extends Fake implements DownloadManager {
  final downloads = <_Download>[];
  ApiException? failure;

  @override
  Future<DownloadResult> downloadToDownloads({
    required String url,
    required String fileName,
    required MimeType mimeType,
    Map<String, dynamic>? headers,
    int? notificationId,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final error = failure;
    if (error != null) throw error;
    downloads.add(_Download(url, fileName, mimeType));
    return DownloadResult(
      fileName: fileName,
      savedPath: '/downloads/$fileName',
    );
  }
}

AccountingVoucherDetailsProvider _provider(_FakeDownloadManager downloads) =>
    AccountingVoucherDetailsProvider(
      repository: _FakeVoucherRepository(),
      downloadManager: downloads,
    );

void main() {
  group('the voucher routes', () {
    test('every export sits under the voucher, with a slash before its id', () {
      expect(
        ApiEndpoints.accountingJournalEntriesExport('abc'),
        endsWith('/journal-entry/abc/export-journal-entry/'),
      );
      expect(
        ApiEndpoints.accountingJournalEntriesExcelExport('abc'),
        endsWith('/journal-entry/abc/excel-export-journal-entry/'),
      );
    });
  });

  group('exporting a voucher to Excel', () {
    test('is its own permission, off until granted', () {
      final provider = _provider(_FakeDownloadManager());
      expect(provider.hasExcelExportPermission, isFalse);

      // The PDF permission does not stand in for it, and the other way round.
      provider.setPermissions(
        createPermission: false,
        editPermission: false,
        exportPermission: true,
        submitPermission: false,
        resubmitPermission: false,
        auditViewPermission: false,
      );
      expect(provider.hasExportPermission, isTrue);
      expect(provider.hasExcelExportPermission, isFalse);

      provider.setPermissions(
        createPermission: false,
        editPermission: false,
        exportPermission: false,
        submitPermission: false,
        resubmitPermission: false,
        auditViewPermission: false,
        excelExportPermission: true,
      );
      expect(provider.hasExportPermission, isFalse);
      expect(provider.hasExcelExportPermission, isTrue);
    });

    test('downloads the workbook from the Excel route', () async {
      final downloads = _FakeDownloadManager();
      final provider = _provider(downloads);

      final result = await provider.exportVoucherExcel(
        voucherUuid: 'uuid-1',
        voucherNumber: 'JV-0042',
      );

      expect(result, isNotNull);
      final saved = downloads.downloads.single;
      expect(saved.url, 'https://erp.test/excel/uuid-1');
      expect(saved.mimeType, MimeType.microsoftExcel);
      expect(saved.fileName, startsWith('Voucher_JV-0042_'));
      expect(saved.fileName, endsWith('.xlsx'));
    });

    test('the PDF export still goes to its own route', () async {
      final downloads = _FakeDownloadManager();
      final provider = _provider(downloads);

      await provider.exportVoucherPdf(
        voucherUuid: 'uuid-1',
        voucherNumber: 'JV-0042',
      );

      final saved = downloads.downloads.single;
      expect(saved.url, 'https://erp.test/pdf/uuid-1');
      expect(saved.mimeType, MimeType.pdf);
      expect(saved.fileName, endsWith('.pdf'));
    });

    testWidgets('a refused export says why and downloads nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
      );
      final downloads = _FakeDownloadManager()
        ..failure = ApiException(
          statusCode: 403,
          message: 'You may not export vouchers.',
        );

      final result = await _provider(
        downloads,
      ).exportVoucherExcel(voucherUuid: 'uuid-1', voucherNumber: 'JV-0042');

      expect(result, isNull);
      expect(downloads.downloads, isEmpty);
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
