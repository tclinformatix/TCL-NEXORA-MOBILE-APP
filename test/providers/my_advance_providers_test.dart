import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_advance_details_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_advance_form_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_advances_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

void main() {
  group('MyAdvancesProvider', () {
    test('loads the portfolio and exposes the employee\'s company', () async {
      final repo = FakeMyAdvanceRepository();
      final provider = MyAdvancesProvider(repository: repo);

      await provider.fetchPortfolio();

      expect(provider.portfolioStatus, DataUiStatus.loaded);
      expect(provider.portfolio?.active, hasLength(2));
      expect(provider.companyId, 7);
    });

    test('a failed load reports the backend\'s message', () async {
      final repo = FakeMyAdvanceRepository()
        ..portfolioError = apiError('No employee found with the ID: x');
      final provider = MyAdvancesProvider(repository: repo);

      await provider.fetchPortfolio();

      expect(provider.portfolioStatus, DataUiStatus.error);
      expect(provider.portfolioError, 'No employee found with the ID: x');
      expect(provider.portfolio, isNull);
    });

    test('a silent refetch that fails keeps what was on screen', () async {
      final repo = FakeMyAdvanceRepository();
      final provider = MyAdvancesProvider(repository: repo);
      await provider.fetchPortfolio();

      repo.portfolioError = apiError('boom');
      await provider.fetchPortfolio(silent: true);

      expect(provider.portfolio, isNotNull);
      expect(provider.portfolio?.active, hasLength(2));
    });

    test('the schedule shown defaults to the first active advance', () async {
      final provider = MyAdvancesProvider(
        repository: FakeMyAdvanceRepository(),
      );
      await provider.fetchPortfolio();

      expect(provider.selectedActive?.id, 98);
      provider.selectActive(99);
      expect(provider.selectedActive?.id, 99);

      // A pick that is no longer active (recovered since) falls back.
      provider.selectActive(12345);
      expect(provider.selectedActive?.id, 98);
    });

    test('no active advances means nothing is selected', () async {
      final provider = MyAdvancesProvider(
        repository: FakeMyAdvanceRepository(
          portfolio: portfolioJson(active: []),
        ),
      );
      await provider.fetchPortfolio();

      expect(provider.selectedActive, isNull);
    });

    testWidgets('create returns the new id and refetches the portfolio', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyAdvanceRepository()..createdId = 301;
      final provider = MyAdvancesProvider(repository: repo);

      final id = await provider.createAdvance({'advance_amount': 5000});

      expect(id, 301);
      expect(repo.createCalls.single, {'advance_amount': 5000});
      expect(repo.portfolioCalls, 1);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('a refused create is null and refetches nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyAdvanceRepository()
        ..mutationError = apiError('Pending Advance already exists');
      final provider = MyAdvancesProvider(repository: repo);

      expect(await provider.createAdvance({}), isNull);
      expect(repo.portfolioCalls, 0);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('submit and delete refetch the portfolio; failures do not', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyAdvanceRepository();
      final provider = MyAdvancesProvider(repository: repo);

      expect(await provider.submitAdvance(105), isTrue);
      expect(await provider.deleteAdvance(106), isTrue);
      expect(repo.submitCalls, [105]);
      expect(repo.deleteCalls, [106]);
      expect(repo.portfolioCalls, 2);

      repo.mutationError = apiError('Cannot delete, as not in draft status');
      expect(await provider.deleteAdvance(106), isFalse);
      expect(repo.portfolioCalls, 2);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('opening a Draft for edit fetches the full record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyAdvanceRepository();
      final provider = MyAdvancesProvider(repository: repo);

      final details = await provider.fetchForEdit(105);
      expect(details?.reason, 'Personal financial requirements');

      repo.detailsError = apiError('Not found', status: 404);
      expect(await provider.fetchForEdit(105), isNull);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });
  });

  group('MyAdvanceDetailsProvider', () {
    test(
      'loadAll fetches the advance and the portfolio independently',
      () async {
        final repo = FakeMyAdvanceRepository()
          ..portfolioError = apiError('ERP down');
        final provider = MyAdvanceDetailsProvider(repository: repo);

        await provider.loadAll(105);

        // A failed schedule doesn't take the advance down with it.
        expect(provider.detailsStatus, DataUiStatus.loaded);
        expect(provider.details?.id, 105);
        expect(provider.portfolioStatus, DataUiStatus.error);
        expect(provider.portfolioError, 'ERP down');
        expect(provider.portfolioEntry(105), isNull);
      },
    );

    test('the schedule is this advance\'s row of the portfolio', () async {
      final provider = MyAdvanceDetailsProvider(
        repository: FakeMyAdvanceRepository(),
      );
      await provider.loadAll(99);

      expect(provider.portfolioEntry(99)?.periodBreakdown, hasLength(2));
      expect(provider.portfolioEntry(12345), isNull);
    });

    test('the company falls back to the portfolio\'s', () async {
      final provider = MyAdvanceDetailsProvider(
        repository: FakeMyAdvanceRepository(),
      );
      expect(provider.companyId, isNull);

      await provider.fetchPortfolio();
      expect(provider.companyId, 7);

      provider.setCompanyId(3);
      expect(provider.companyId, 3);
    });

    testWidgets('update and submit refetch both slices', (tester) async {
      await _withToasts(tester);
      final repo = FakeMyAdvanceRepository();
      final provider = MyAdvanceDetailsProvider(repository: repo);

      expect(
        await provider.updateAdvance(105, {'advance_amount': 6000}),
        isTrue,
      );
      expect(repo.updateCalls.single.id, 105);
      expect(repo.updateCalls.single.data, {'advance_amount': 6000});
      expect(repo.detailsCalls, 1);
      expect(repo.portfolioCalls, 1);

      expect(await provider.submit(105), isTrue);
      expect(repo.submitCalls, [105]);
      expect(repo.detailsCalls, 2);
      expect(repo.portfolioCalls, 2);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('delete leaves nothing to refetch', (tester) async {
      await _withToasts(tester);
      final repo = FakeMyAdvanceRepository();
      final provider = MyAdvanceDetailsProvider(repository: repo);

      expect(await provider.deleteAdvance(105), isTrue);
      expect(repo.detailsCalls, 0);
      expect(repo.portfolioCalls, 0);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });

    testWidgets('a refused update refetches nothing', (tester) async {
      await _withToasts(tester);
      final repo = FakeMyAdvanceRepository()
        ..mutationError = apiError('Cannot update, as not in draft status');
      final provider = MyAdvanceDetailsProvider(repository: repo);

      expect(await provider.updateAdvance(105, {}), isFalse);
      expect(repo.detailsCalls, 0);
      expect(repo.portfolioCalls, 0);
      await tester.pumpAndSettle(const Duration(seconds: 6));
    });
  });

  group('MyAdvanceFormProvider', () {
    test('loads the pay periods for the employee\'s company', () async {
      final repo = FakeMyAdvanceRepository();
      final provider = MyAdvanceFormProvider(repository: repo, companyId: 7);

      expect(provider.status, DataUiStatus.initial);
      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.payPeriods.map((p) => p.id), [37, 38]);
      expect(repo.payPeriodCompanyIds, [7]);
      // Judged against the employee's own payroll: this one is approved.
      expect(provider.payPeriods.last.approvedPayrollRunId, 14);
      provider.dispose();
    });
  });
}
