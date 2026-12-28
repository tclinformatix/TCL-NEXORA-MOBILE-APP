import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/reports/report_catalogue_models.dart';
import 'package:nexora/models/reports/report_models.dart';
import 'package:nexora/providers/reportProviders/report_provider.dart';
import 'package:nexora/repositories/reportRepositories/report_catalogue_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

/// A report of [total] rows, cut into pages the way the servers do it.
class _Repository extends Fake implements ReportCatalogueRepository {
  int total = 250;
  bool noSections = false;
  Object? nextError;
  Completer<void>? gate;
  final calls = <({int page, String? search, CancelToken? cancel})>[];

  @override
  Future<ReportUtilsResponse> fetchUtils({
    required String endpoint,
    required BackendSource backend,
    Object? companyId,
    Map<String, dynamic> params = const {},
  }) async => const ReportUtilsResponse(optionsBySource: {});

  @override
  Future<ReportPreviewResponse> fetchPreview({
    required String endpoint,
    required BackendSource backend,
    required Object companyId,
    required int page,
    required int pageSize,
    String? search,
    Map<String, dynamic> filters = const {},
    CancelToken? cancelToken,
  }) async {
    calls.add((page: page, search: search, cancel: cancelToken));
    final error = nextError;
    nextError = null;
    final rows = [
      for (var i = (page - 1) * pageSize; i < page * pageSize && i < total; i++)
        {'name': 'Row $i', 'amount': 1},
    ];
    await gate?.future;
    if (error != null) throw error;
    return ReportPreviewResponse.fromJson({
      'report': 'Report for ${search ?? 'all'}',
      'page': page,
      'page_size': pageSize,
      'total_count': total,
      'total_pages': (total / pageSize).ceil(),
      'sections': noSections
          ? const <dynamic>[]
          : [
              {'kind': 'cards', 'items': const <dynamic>[]},
              {
                'kind': 'table',
                'rows': rows,
                'totals': {'amount': 'sum'},
                'resolved_totals': {'amount': '$total'},
              },
            ],
    });
  }
}

void main() {
  late _Repository repository;

  ReportProvider build({List<Map<String, dynamic>> filters = const []}) {
    final provider = ReportProvider(
      repository: repository,
      reportDefinition: ReportCatalogueItem.fromJson({
        'slug': 'r',
        'filters': filters,
      }),
      permissionFeature: 'reports',
      utilsEndpoint: '/utils/',
      previewEndpoint: '/preview/',
      pdfEndpoint: '/pdf/',
      excelEndpoint: '/excel/',
      backend: BackendSource.hrm,
    );
    addTearDown(provider.dispose);
    return provider;
  }

  setUp(() => repository = _Repository());

  test('rows are added page by page under the first page\'s report', () async {
    final provider = build();
    await provider.selectCompany(1);
    expect(provider.previewStatus, DataUiStatus.loaded);
    expect(provider.rows.items, hasLength(100));
    expect(provider.preview!.detail!.resolvedTotals, {'amount': '250'});

    await provider.rows.loadMore();
    await provider.rows.loadMore();
    expect(provider.rows.items, hasLength(250));
    expect(provider.rows.hasMore, isFalse);
    expect(provider.preview!.page, 1);
  });

  test('a new search starts again and drops the old answer', () async {
    final provider = build();
    repository.gate = Completer();
    final first = provider.selectCompany(1);
    await pumpEventQueue();
    final second = provider.setSearch('cash');
    await pumpEventQueue();
    repository.gate!.complete();
    await Future.wait([first, second]);

    expect(repository.calls.first.cancel!.isCancelled, isTrue);
    expect(provider.preview!.report, 'Report for cash');
    expect(provider.rows.items, hasLength(100));
  });

  test('a report without rows still shows its cards', () async {
    repository.total = 0;
    final provider = build();
    await provider.selectCompany(1);
    expect(provider.previewStatus, DataUiStatus.loaded);

    repository.noSections = true;
    await provider.fetchPreview(force: true);
    expect(provider.previewStatus, DataUiStatus.empty);
  });

  test('a refusal is shown with its reason', () async {
    repository.nextError = ApiException(statusCode: 400, message: 'Bad date');
    final provider = build();
    await provider.selectCompany(1);
    expect(provider.previewStatus, DataUiStatus.error);
    expect(provider.previewError, 'Bad date');
  });

  test('nothing is read until a required filter is chosen', () async {
    final provider = build(
      filters: [
        {'key': 'vendor', 'type': 'select', 'required': true},
      ],
    );
    await provider.selectCompany(1);
    expect(provider.previewStatus, DataUiStatus.initial);
    expect(repository.calls, isEmpty);

    await provider.setFilter('vendor', 3);
    expect(provider.previewStatus, DataUiStatus.loaded);

    await provider.setFilter('vendor', null);
    expect(provider.previewStatus, DataUiStatus.initial);
    expect(provider.preview, isNull);
    expect(provider.rows.items, isEmpty);
  });
}
