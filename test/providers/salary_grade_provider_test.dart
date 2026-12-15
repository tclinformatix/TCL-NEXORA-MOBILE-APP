import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/salaryProviders/salary_grade_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/salary_grade_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('loading', () {
    test('selects the first company and loads its grades', () async {
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.selectedCompany?.name, 'Tanvir Constructions');
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.salaryGrades.map((g) => g.id), [3, 2, 1]);
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.listQueries.single['page_size'], 30);
      expect(repo.listQueries.single['is_active'], isNull);
    });

    test('no grades is the empty state, not an error', () async {
      final repo = FakeSalaryGradeRepository(grades: []);
      final provider = SalaryGradeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
      expect(provider.salaryGrades, isEmpty);
    });

    test('a failed utils call reports the backend\'s message', () async {
      final repo = FakeSalaryGradeRepository()
        ..utilsError = apiError('Not allowed');
      final provider = SalaryGradeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call is a list error', () async {
      final repo = FakeSalaryGradeRepository()
        ..listError = apiError('Company ID is required');
      final provider = SalaryGradeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('no companies available asks for no list', () async {
      final repo = FakeSalaryGradeRepository(companies: const []);
      final provider = SalaryGradeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompany, isNull);
      expect(repo.listQueries, isEmpty);
    });
  });

  group('filters', () {
    test(
      'status, salary range and search are sent, and page one asked',
      () async {
        final repo = FakeSalaryGradeRepository();
        final provider = SalaryGradeProvider(repository: repo);
        await provider.fetchUtils();

        await provider.selectStatus(false);
        await provider.setSalaryRange(minSalary: ' 20000 ', maxSalary: '80000');
        await provider.handleSearch('senior');

        final last = repo.listQueries.last;
        expect(last['is_active'], false);
        expect(last['min_salary'], '20000');
        expect(last['max_salary'], '80000');
        expect(last['search'], 'senior');
        expect(last['page'], 1);
        expect(provider.hasActiveFilters, isTrue);
      },
    );

    test('setting a filter to what it already is asks for nothing', () async {
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      await provider.selectStatus(null);
      await provider.setSalaryRange(minSalary: '', maxSalary: ' ');
      await provider.handleSearch('');

      expect(repo.listQueries, hasLength(asked));
    });

    test('changing company keeps the other filters', () async {
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus(true);

      await provider.selectCompany(8);

      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.listQueries.last['is_active'], true);
    });

    test(
      'reset clears every filter and goes back to the first company',
      () async {
        final repo = FakeSalaryGradeRepository();
        final provider = SalaryGradeProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectStatus(true);
        await provider.setSalaryRange(minSalary: '1', maxSalary: '2');
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedStatus, isNull);
        expect(provider.minSalary, '');
        expect(provider.maxSalary, '');
        expect(provider.hasActiveFilters, isFalse);
        final last = repo.listQueries.last;
        expect(last['company_id'], 7);
        expect(last['is_active'], isNull);
        expect(last['min_salary'], '');
        expect(last['search'], isNull);
      },
    );

    test(
      'only the latest answer lands, whatever order they arrive in',
      () async {
        final repo = FakeSalaryGradeRepository()..deferList = true;
        final provider = SalaryGradeProvider(repository: repo);
        final first = provider.fetchUtils();
        await Future<void>.delayed(Duration.zero);
        repo.pending.single.complete(repo.page(1, 20));
        await first;
        expect(provider.salaryGrades, hasLength(3));

        // Two filter changes in a row; the second answer arrives first.
        final slow = provider.selectStatus(true);
        final fast = provider.selectStatus(false);
        expect(repo.pending, hasLength(3));
        repo.grades = [salaryGrade(id: 9, name: 'Newest')];
        repo.pending[2].complete(repo.page(1, 20));
        await fast;
        repo.grades = defaultGrades();
        repo.pending[1].complete(repo.page(1, 20));
        await slow;

        expect(provider.salaryGrades.map((g) => g.id), [9]);
        expect(provider.listStatus, DataUiStatus.loaded);
      },
    );
  });

  group('scrolling', () {
    test('the next page is added below the rows on screen', () async {
      final repo = FakeSalaryGradeRepository(
        grades: [for (var i = 45; i >= 1; i--) salaryGrade(id: i)],
      );
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      expect(provider.salaryGrades, hasLength(30));
      expect(provider.list.hasMore, isTrue);

      await provider.list.loadMore();

      expect(repo.listQueries.last['page'], 2);
      expect(provider.salaryGrades, hasLength(45));
      expect(provider.list.hasMore, isFalse);
    });
  });

  group('changes', () {
    testWidgets('create refetches the first page', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final ok = await provider.createSalaryGrade({'grade_name': 'New'});

      expect(ok, isTrue);
      expect(repo.created.single['grade_name'], 'New');
      expect(repo.listQueries, hasLength(asked + 1));
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create reports false and refetches nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;
      repo.mutationError = apiError(
        'Maximum salary cannot be less than minimum salary.',
      );

      final ok = await provider.createSalaryGrade({'grade_name': 'New'});

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });

    testWidgets('a refresh keeps the rows already loaded', (tester) async {
      await _withToasts(tester);
      final repo = FakeSalaryGradeRepository(
        grades: [for (var i = 45; i >= 1; i--) salaryGrade(id: i)],
      );
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.list.loadMore();

      final ok = await provider.updateSalaryGrade(3, {'grade_name': 'Renamed'});

      expect(ok, isTrue);
      expect(repo.updated.single.id, 3);
      expect(repo.listQueries.last['page_size'], 60);
      await _settleToasts(tester);
    });

    testWidgets('clone goes back to the first page, where the copy is', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryGradeRepository(
        grades: [for (var i = 45; i >= 1; i--) salaryGrade(id: i)],
      );
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.list.loadMore();

      final ok = await provider.cloneSalaryGrade(3);

      expect(ok, isTrue);
      expect(repo.cloned, [3]);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refresh after a delete keeps the rows loaded', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryGradeRepository(
        grades: [for (var i = 31; i >= 1; i--) salaryGrade(id: i)],
      );
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      await provider.list.loadMore();
      expect(provider.salaryGrades, hasLength(31));

      final ok = await provider.deleteSalaryGrade(1);

      expect(ok, isTrue);
      expect(repo.deleted, [1]);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.salaryGrades, hasLength(30));
      await _settleToasts(tester);
    });

    testWidgets('deleting one of several rows stays on the page', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();

      await provider.deleteSalaryGrade(2);

      expect(repo.listQueries.last['page'], 1);
      expect(provider.salaryGrades.map((g) => g.id), [3, 1]);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete reports false and refetches nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;
      repo.mutationError = apiError('Cannot delete', statusCode: 400);

      final ok = await provider.deleteSalaryGrade(2);

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });
  });

  group('history', () {
    test('loads a record\'s history and clears it again', () async {
      final repo = FakeSalaryGradeRepository();
      final provider = SalaryGradeProvider(repository: repo);

      await provider.fetchHistoryById(id: 2);

      expect(repo.historyRequests, [2]);
      expect(provider.historyByIdStatus, DataUiStatus.empty);
      expect(provider.historyById?.moduleData?.modelName, 'SalaryGrade');

      provider.clearHistoryById();
      expect(provider.historyById, isNull);
      expect(provider.historyByIdStatus, DataUiStatus.initial);
    });
  });
}
