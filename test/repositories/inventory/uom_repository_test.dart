import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/common/bulk_upload_models.dart';
import 'package:nexora/models/common/erp_utils_models.dart';
import 'package:nexora/models/inventoryManagement/uom_models.dart';
import 'package:nexora/repositories/common/report_file_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_bulk_repository.dart';
import 'package:nexora/repositories/inventoryManagementRepositories/uom_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../helpers/fake_server.dart';
import '../../helpers/repository_harness.dart';
import '../../helpers/requisition_fixtures.dart' show FakeDownloadManager;
import '../../helpers/uom_fixtures.dart';

const _erp = BackendSource.erp;
const _draft = UomDraft(name: '  Litre ', symbol: ' L ');

/// A request to the ERP's unit of measurement endpoints.
ApiCase<UomRepository> _case(
  String name,
  Future<Object?> Function(UomRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{},
  void Function(Object? result)? expect,
}) => ApiCase<UomRepository>(
  name,
  call,
  method: method,
  path: path,
  query: query,
  body: body,
  backend: _erp,
  ok: ok,
  expect: expect,
);

/// A request to the unit of measurement bulk upload.
ApiCase<UomBulkRepository> _bulk(
  String name,
  Future<Object?> Function(UomBulkRepository repo) call,
  String method,
  String path, {
  Map<String, Object?>? query,
  Object? body,
  Object? ok = const <String, dynamic>{'data': <String, dynamic>{}},
  void Function(Object? result)? expect,
}) => ApiCase<UomBulkRepository>(
  name,
  call,
  method: method,
  path: path,
  query: query,
  body: body,
  backend: _erp,
  ok: ok,
  expect: expect,
);

const _job = {
  'data': {'id': 'job-1', 'status': 'QUEUED'},
};

void main() {
  group('UomRepository', () {
    testRepository<UomRepository>((api) => UomRepository(apiService: api), [
      _case(
        'fetchUoms',
        (r) =>
            r.fetchUoms(companyId: 'C1', search: 'kilo', page: 2, pageSize: 10),
        'GET',
        ApiEndpoints.uomList,
        query: {
          'company_id': 'C1',
          'search': 'kilo',
          'page': 2,
          'page_size': 10,
        },
        ok: {
          'count': 11,
          'next': 'http://erp/next',
          'results': [uomRowJson()],
        },
        expect: (result) {
          final page = result! as ErpPage<UomRow>;
          expect(page.count, 11);
          expect(page.results.single.symbol, 'KG');
        },
      ),
      _case(
        'fetchStatic',
        (r) => r.fetchStatic(ApiEndpoints.uomUtils),
        'GET',
        ApiEndpoints.uomUtils,
        query: {'static': 'true'},
        ok: {
          'companies': [
            {'id': 'C1', 'reference_id': 7, 'company_name': 'Tanvir Ltd'},
          ],
        },
        expect: (r) => expect(
          (r! as ErpStatic).companies.single.companyName,
          'Tanvir Ltd',
        ),
      ),
      _case(
        'fetchHistory of one unit',
        (r) => r.fetchHistory(ApiEndpoints.uomHistoryById(uomId)),
        'GET',
        ApiEndpoints.uomHistoryById(uomId),
        ok: historyOk,
      ),
      _case(
        'fetchHistory of every unit',
        (r) => r.fetchHistory(ApiEndpoints.uomHistory),
        'GET',
        ApiEndpoints.uomHistory,
        ok: historyOk,
      ),
      _case(
        'fetchRecord',
        (r) => r.fetchRecord(uomId),
        'GET',
        ApiEndpoints.uomDetails(uomId),
        ok: uomRecordJson(),
        expect: (r) => expect((r! as UomRecord).conversionsFrom, 2),
      ),
      _case(
        'create',
        (r) => r.create(companyId: 'C1', draft: _draft),
        'POST',
        ApiEndpoints.uomCreate,
        body: {'company': 'C1', 'name': 'Litre', 'symbol': 'L'},
        ok: uomRowJson(id: 'uom-9'),
        expect: (r) => expect((r! as UomRow).id, 'uom-9'),
      ),
      _case(
        'update',
        (r) => r.update(uomId, _draft),
        'PATCH',
        ApiEndpoints.uomUpdate(uomId),
        body: {'name': 'Litre', 'symbol': 'L'},
      ),
      _case(
        'deleteUom',
        (r) => r.deleteUom(uomId),
        'DELETE',
        ApiEndpoints.uomDelete(uomId),
      ),
    ]);

    test('a list without filters sends only the company', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      harness.reply = const FakeResponse(200, emptyPage);

      await UomRepository(apiService: harness.api).fetchUoms(companyId: 'C1');

      expect(harness.last.uri.queryParameters, {'company_id': 'C1'});
    });

    test('a duplicate name is reported in the server\'s own words', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      // The ERP prints the serializer's errors into one string.
      harness.reply = const FakeResponse(400, {
        'error':
            'Validation error: {\'name\': [ErrorDetail(string="Unit of '
            "measure with name 'Litre' already exists for this company.\", "
            "code='invalid')]}",
      });

      await expectLater(
        UomRepository(
          apiService: harness.api,
        ).create(companyId: 'C1', draft: _draft),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            "Unit of measure with name 'Litre' already exists for this "
                'company.',
          ),
        ),
      );
    });
  });

  group('UomBulkRepository', () {
    testRepository<UomBulkRepository>(
      (api) => UomBulkRepository(
        apiService: api,
        downloadManager: FakeDownloadManager(),
      ),
      [
        _bulk(
          'fetchOptions',
          (r) => r.fetchOptions(companyId: 'C1'),
          'GET',
          '${ApiEndpoints.uomBulkBaseUrl}/options/',
          query: {'company_id': 'C1'},
          ok: {
            'data': [
              {'key': 'uom_create', 'label': 'Units of Measurement'},
            ],
          },
          expect: (r) =>
              expect((r! as List<BulkUploadSpec>).single.key, 'uom_create'),
        ),
        for (final format in BulkUploadFormat.values)
          _bulk(
            'upload (${format.name})',
            (r) => r.upload(
              companyId: 'C1',
              file: tempUpload('units.${format.templateExtension}'),
              specKey: 'uom_create',
              strictMode: true,
              format: format,
            ),
            'POST',
            '${ApiEndpoints.uomBulkBaseUrl}/upload/${format.segment}/',
            ok: _job,
            expect: (r) => expect((r! as BulkUploadJob).id, 'job-1'),
          ),
        _bulk(
          'fetchStatus',
          (r) => r.fetchStatus('job-1'),
          'GET',
          '${ApiEndpoints.uomBulkBaseUrl}/job-1/status/',
          ok: _job,
        ),
        _bulk(
          'fetchRows',
          (r) => r.fetchRows('job-1', page: 2),
          'GET',
          '${ApiEndpoints.uomBulkBaseUrl}/job-1/rows/',
          query: {'state': 'invalid', 'page': 2, 'page_size': 25},
          ok: {
            'data': [
              {
                'id': 1,
                'row_number': 2,
                'errors_list': ['symbol: This field is required.'],
              },
            ],
            'pagination': {'current_page': 2, 'total_pages': 2},
          },
          expect: (r) => expect(
            (r! as BulkUploadPage<BulkUploadRow>).items.single.problems,
            ['symbol: This field is required.'],
          ),
        ),
        _bulk(
          'commit',
          (r) => r.commit('job-1'),
          'POST',
          '${ApiEndpoints.uomBulkBaseUrl}/job-1/commit/',
          body: {'skip_invalid': true},
          ok: _job,
        ),
        _bulk(
          'cancel',
          (r) => r.cancel('job-1'),
          'POST',
          '${ApiEndpoints.uomBulkBaseUrl}/job-1/cancel/',
          ok: _job,
        ),
        _bulk(
          'fetchHistory',
          (r) => r.fetchHistory(companyId: 'C1'),
          'GET',
          '${ApiEndpoints.uomBulkBaseUrl}/history/',
          query: {'company_id': 'C1'},
          ok: {'data': <dynamic>[]},
        ),
      ],
    );

    test('templates and error reports are named for units', () async {
      final harness = RepositoryHarness();
      addTearDown(harness.dispose);
      final downloads = FakeDownloadManager();
      final repository = UomBulkRepository(
        apiService: harness.api,
        downloadManager: downloads,
      );

      await repository.downloadTemplate(
        companyId: 'C1',
        format: BulkUploadFormat.csv,
      );
      await repository.downloadErrorReport('job-1');

      expect(
        downloads.downloads.first.url,
        endsWith('/inventory-management/uom/bulk/template/csv/?company_id=C1'),
      );
      expect(downloads.downloads.map((d) => d.fileName), [
        'uom_bulk_upload_template.zip',
        'uom_bulk_upload_errors.xlsx',
      ]);
      expect(
        downloads.downloads.last.url,
        contains('/inventory-management/uom/bulk/job-1/error-report/'),
      );
    });
  });

  group('ReportFileRepository', () {
    for (final (format, extension) in const [
      (ReportFileFormat.pdf, 'pdf'),
      (ReportFileFormat.excel, 'xlsx'),
    ]) {
      test('saves the ${format.label} of a company\'s report', () async {
        final harness = RepositoryHarness();
        addTearDown(harness.dispose);
        final downloads = FakeDownloadManager();

        final result =
            await ReportFileRepository(
              apiService: harness.api,
              downloadManager: downloads,
            ).save(
              reportsUrl: ApiEndpoints.inventoryReportsBaseUrl,
              slug: 'uom',
              format: format,
              companyId: 'C1',
              fileName: 'Units',
            );

        expect(result.fileName, 'Units.$extension');
        final url = Uri.parse(downloads.downloads.single.url);
        expect(
          url.path,
          endsWith('/inventory-management/reports/uom/${format.segment}/'),
        );
        expect(url.queryParameters, {'company_id': 'C1'});
        expect(
          url.port,
          Uri.parse(BackendConfig.apiBaseUrl(BackendSource.erp)).port,
        );
      });
    }
  });
}
