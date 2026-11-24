import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/reports/report_catalogue_models.dart';
import 'package:nexora/providers/reportProviders/report_catalogue_provider.dart';
import 'package:nexora/repositories/reportRepositories/report_catalogue_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/common_primitives.dart';

Map<String, dynamic> _report(String slug) => {
  'slug': slug,
  'group': 'control',
  'title': slug,
  'filters': <dynamic>[],
};

class _FakeCatalogueRepository extends Fake
    implements ReportCatalogueRepository {
  @override
  Future<ReportCatalogueResponse> fetchCatalogue({
    required String endpoint,
    required BackendSource backend,
  }) async => ReportCatalogueResponse.fromJson({
    'groups': [
      {
        'key': 'control',
        'label': 'Control',
        'reports': [
          _report('emergency-payout-register'),
          _report('advance-register'),
        ],
      },
      {
        'key': 'position',
        'label': 'Position',
        'reports': [_report('advance-statement')],
      },
    ],
  });
}

ReportCatalogueProvider _provider({
  bool Function(ReportCatalogueItem report)? reportFilter,
}) => ReportCatalogueProvider(
  repository: _FakeCatalogueRepository(),
  permissionFeature: 'salary-advance-reports',
  catalogueEndpoint: '/catalogue/',
  backend: BackendSource.hrm,
  reportFilter: reportFilter,
);

void main() {
  test('without a filter the whole catalogue is shown', () async {
    final provider = _provider();
    await provider.fetchCatalogue();

    expect(provider.groups, hasLength(2));
    expect(provider.reportCount, 3);
    expect(provider.catalogueStatus, DataUiStatus.loaded);
  });

  test('a filter keeps only the reports it accepts', () async {
    final provider = _provider(
      reportFilter: (r) => r.slug == 'emergency-payout-register',
    );
    await provider.fetchCatalogue();

    expect(provider.reportCount, 1);
    expect(
      provider.groups.single.reports.single.slug,
      'emergency-payout-register',
    );
    // The group it sat in keeps its name; the empty one is dropped.
    expect(provider.groups.single.label, 'Control');
  });

  test('a filter that accepts nothing leaves the catalogue empty', () async {
    final provider = _provider(reportFilter: (_) => false);
    await provider.fetchCatalogue();

    expect(provider.groups, isEmpty);
    expect(provider.catalogueStatus, DataUiStatus.empty);
  });
}
