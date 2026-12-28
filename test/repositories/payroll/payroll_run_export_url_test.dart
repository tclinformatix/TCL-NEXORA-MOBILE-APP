import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_run_repository.dart';
import 'package:nexora/repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import 'package:nexora/services/api_service.dart';

import '../../helpers/requisition_fixtures.dart' show FakeDownloadManager;

class _UrlApi extends Fake implements ApiService {
  @override
  String absoluteUrl({
    required BackendSource backend,
    required String endpoint,
  }) => 'https://hrm.test$endpoint';
}

void main() {
  final repository = PayrollRunRepository(
    apiService: _UrlApi(),
    downloadManager: FakeDownloadManager(),
  );

  Map<String, String> query(String url) => Uri.parse(url).queryParameters;

  String payrollUrl({bool singleTable = false, PayrollRunExportType? type}) =>
      repository.buildRunExportUrl(
        type: type ?? PayrollRunExportType.payroll,
        format: TaxExportFormat.excel,
        companyId: 7,
        runId: 5,
        systemGenerated: false,
        locationIds: const [1, 2],
        singleTable: singleTable,
      );

  test('the payroll report is one table per location unless asked', () {
    expect(query(payrollUrl()).containsKey('group_by'), isFalse);
  });

  test('one table for everyone is sent as group_by=none', () {
    expect(query(payrollUrl(singleTable: true))['group_by'], 'none');
  });

  test('the other reports have no layout to choose', () {
    for (final type in [
      PayrollRunExportType.locations,
      PayrollRunExportType.tax,
    ]) {
      expect(
        query(
          payrollUrl(singleTable: true, type: type),
        ).containsKey('group_by'),
        isFalse,
        reason: type.name,
      );
    }
  });
}
