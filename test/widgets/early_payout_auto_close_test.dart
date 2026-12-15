import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/screens/salaryAdvance/utils/my_early_payout_widgets.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/theme/app_theme.dart';

Map<String, dynamic> _json(String status, [String? closedFrom]) => {
  'id': 4,
  'employee_id': 'E-1',
  'employee_name': 'Ayesha Rahman',
  'payroll_run': 9,
  'payroll_run_name': 'November run',
  'amount': 5000,
  'status': status,
  'auto_closed_from': closedFrom,
  'auto_closed_at': closedFrom == null ? null : '2026-12-01T10:00:00Z',
};

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

class _RecordingApi extends Fake implements ApiService {
  final List<Map<String, dynamic>> queries = [];

  @override
  Future<Response<dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    bool requiresAuth = true,
    BackendSource? backend,
    CancelToken? cancelToken,
  }) async {
    queries.add(queryParams ?? const {});
    return Response<dynamic>(
      requestOptions: RequestOptions(path: endpoint),
      statusCode: 200,
      data: const <String, dynamic>{},
    );
  }

  @override
  dynamic safeDecode(dynamic body) => body;
}

class _FakeDownloads extends Fake implements DownloadManager {}

void main() {
  group('an early payout closed by payroll', () {
    testWidgets('is marked on its card', (tester) async {
      await _pump(
        tester,
        MyEarlyPayoutListCard(
          request: MyEarlyPayoutListItemModel.fromJson(
            _json('CANCELLED', 'PENDING'),
          ),
          onTap: () {},
        ),
      );

      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('via payroll'), findsOneWidget);
    });

    testWidgets('an ordinary request is not marked', (tester) async {
      await _pump(
        tester,
        MyEarlyPayoutListCard(
          request: MyEarlyPayoutListItemModel.fromJson(_json('PAID')),
          onTap: () {},
        ),
      );

      expect(find.text('via payroll'), findsNothing);
    });

    testWidgets('says it was paid when it had been approved', (tester) async {
      await _pump(
        tester,
        EarlyPayoutAutoClosedNotice(
          details: MyEarlyPayoutDetailModel.fromJson(_json('PAID', 'APPROVED')),
        ),
      );

      expect(find.text('Paid through payroll disbursement'), findsOneWidget);
      expect(
        find.textContaining(
          'The salary for November run was paid in full on 01 Dec 2026 outside '
          'this request, while the request was approved. It is marked paid',
        ),
        findsOneWidget,
      );
    });

    testWidgets('says it was cancelled when never approved', (tester) async {
      await _pump(
        tester,
        EarlyPayoutAutoClosedNotice(
          details: MyEarlyPayoutDetailModel.fromJson(
            _json('CANCELLED', 'DRAFT'),
          ),
        ),
      );

      expect(
        find.text('Closed: salary already paid through payroll'),
        findsOneWidget,
      );
      expect(
        find.textContaining('while the request was a draft. There is nothing'),
        findsOneWidget,
      );
    });
  });

  // API 647fe62e / web cc355196c: `closed_by_emergency_record`.
  group('an early payout closed by an emergency record', () {
    Map<String, dynamic> closedBy(String status, String from) => {
      ..._json(status, from),
      'closed_by_emergency_record': 12,
    };

    testWidgets('is marked on its card', (tester) async {
      await _pump(
        tester,
        MyEarlyPayoutListCard(
          request: MyEarlyPayoutListItemModel.fromJson(
            closedBy('PAID', 'APPROVED'),
          ),
          onTap: () {},
        ),
      );

      expect(find.text('via emergency record'), findsOneWidget);
      expect(find.text('via payroll'), findsNothing);
    });

    testWidgets('names the record and can open it', (tester) async {
      int? opened;
      await _pump(
        tester,
        EarlyPayoutAutoClosedNotice(
          details: MyEarlyPayoutDetailModel.fromJson(
            closedBy('PAID', 'APPROVED'),
          ),
          onOpenEmergencyRecord: (id) => opened = id,
        ),
      );

      expect(find.text('Paid from emergency record #12'), findsOneWidget);
      expect(
        find.textContaining('That one payment (and its one voucher) settled'),
        findsOneWidget,
      );
      await tester.tap(find.text('Open emergency record #12'));
      expect(opened, 12);
    });

    testWidgets('without a way to open it, only names it', (tester) async {
      await _pump(
        tester,
        EarlyPayoutAutoClosedNotice(
          details: MyEarlyPayoutDetailModel.fromJson(
            closedBy('CANCELLED', 'PENDING'),
          ),
        ),
      );

      expect(
        find.text('Closed: salary paid from emergency record #12'),
        findsOneWidget,
      );
      expect(find.text('Open emergency record #12'), findsNothing);
    });
  });

  test(
    'the advance filter asks for every pay period, the forms do not',
    () async {
      final api = _RecordingApi();
      final provider = SalaryAdvanceManagementProvider(
        repository: SalaryAdvanceManagementRepository(
          apiService: api,
          downloadManager: _FakeDownloads(),
        ),
      );

      await provider.selectCompany(1);
      await provider.searchFilterPayPeriods('Nov');
      await provider.loadFormEntities(companyId: 1);
      await provider.searchFormPayPeriods(companyId: 1, query: 'Nov');

      final asked = [
        for (final query in api.queries)
          if (query['pay_period'] == true) query['all_pay_periods'] == true,
      ];
      expect(asked, [true, true, false, false]);
    },
  );
}
