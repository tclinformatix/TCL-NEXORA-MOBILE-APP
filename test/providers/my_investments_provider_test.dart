import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/investmentManagement/investment_models.dart';
import 'package:nexora/providers/investmentManagementProviders/my_investments_provider.dart';
import 'package:nexora/repositories/investmentManagementRepositories/my_investment_repository.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

/// Records every call and serves canned responses.
class _FakeRepository implements MyInvestmentRepository {
  final List<Map<String, dynamic>> listCalls = [];
  final List<InvestmentFormData> createCalls = [];
  bool failList = false;

  @override
  Future<InvestmentUtilsResponse> fetchStaticUtils() async {
    return InvestmentUtilsResponse.fromJson({
      // The utils carry companies, but the self-service list has no company.
      'companies': [
        {'id': 1, 'name': 'Tanvir Constructions Limited'},
      ],
      'investment_type': {'Stocks': 'Stocks (Equities)', 'Bonds': 'Bonds'},
      'declaration_status': {'Draft': 'Draft'},
    });
  }

  @override
  Future<InvestmentListResponse> fetchInvestments({
    int? companyId,
    String? employeeId,
    String? investmentType,
    String? fiscalYear,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'investmentType': investmentType,
      'fiscalYear': fiscalYear,
      'status': status,
      'search': search,
      'page': page,
    });
    if (failList) throw StateError('boom');
    return InvestmentListResponse.fromJson({
      'count': 0,
      'total_pages': 1,
      'current_page': page ?? 1,
      'results': <Object>[],
    });
  }

  @override
  Future<InvestmentDetailModel> createInvestment(
    InvestmentFormData data,
  ) async {
    createCalls.add(data);
    return InvestmentDetailModel.fromJson(const {'id': 7});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late MyInvestmentsProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = MyInvestmentsProvider(repository: repository);
  });

  test('the list is never scoped by company or employee', () async {
    await provider.fetchUtils();

    expect(repository.listCalls.single['companyId'], isNull);
    expect(repository.listCalls.single['employeeId'], isNull);
    expect(provider.investmentTypes.keys, ['Stocks', 'Bonds']);
    expect(provider.listStatus, DataUiStatus.empty);
    expect(provider.hasActiveFilters, isFalse);
  });

  test('type, fiscal year and status narrow the list', () async {
    await provider.fetchUtils();

    await provider.selectInvestmentType('Bonds');
    await provider.selectFiscalYear('2027');
    await provider.selectStatus('Draft');

    final call = repository.listCalls.last;
    expect(call['investmentType'], 'Bonds');
    expect(call['fiscalYear'], '2027');
    expect(call['status'], 'Draft');
    expect(call['page'], 1);
    expect(provider.hasActiveFilters, isTrue);
  });

  test('selecting what is already selected does not refetch', () async {
    await provider.fetchUtils();
    await provider.selectFiscalYear('2027');
    final calls = repository.listCalls.length;

    await provider.selectFiscalYear('2027');

    expect(repository.listCalls.length, calls);
  });

  test('search is trimmed and clearing it refetches', () async {
    await provider.fetchUtils();

    await provider.handleSearch('  mutual ');
    expect(repository.listCalls.last['search'], 'mutual');
    expect(provider.searchQuery, 'mutual');

    await provider.clearSearch();
    expect(repository.listCalls.last['search'], isEmpty);
    expect(provider.searchQuery, isEmpty);
  });

  test('resetFilters clears every filter and the search', () async {
    await provider.fetchUtils();
    await provider.selectInvestmentType('Bonds');
    await provider.selectFiscalYear('2027');
    await provider.selectStatus('Draft');
    await provider.handleSearch('x');

    await provider.resetFilters();

    expect(provider.hasActiveFilters, isFalse);
    final call = repository.listCalls.last;
    expect(call['investmentType'], isNull);
    expect(call['fiscalYear'], isNull);
    expect(call['status'], isNull);
    expect(call['search'], isEmpty);
  });

  test('a failing list surfaces a network error', () async {
    repository.failList = true;

    await provider.fetchUtils();

    expect(provider.listStatus, DataUiStatus.error);
    expect(provider.listError, contains('Network error'));
  });

  test('the fiscal year filter offers seven years around today', () {
    final years = provider.fiscalYearOptions;
    final now = DateTime.now().year;
    expect(years, hasLength(7));
    expect(years.first, (now - 3).toString());
    expect(years.last, (now + 3).toString());
  });

  testWidgets('createInvestment returns the new id and reloads the list', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
    await provider.fetchUtils();
    final listCalls = repository.listCalls.length;
    final data = InvestmentFormData(
      fiscalYear: '2026',
      investmentType: 'Stocks',
      amount: 100,
      investmentDate: DateTime(2026, 5, 1),
    );

    final id = await provider.createInvestment(data);
    await tester.pump(const Duration(seconds: 10));

    expect(id, 7);
    expect(repository.createCalls.single, same(data));
    expect(repository.listCalls.length, listCalls + 1);
  });
}
