// Budget lines as the user scrolls them: the server groups every page on its
// own, the page shows one group per item type with the totals of what is loaded.
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/projectManagement/budget/budget_items_models.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_provider.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:nexora/screens/projectManagement/budget_items_screen.dart';

const _total = 45;

/// Line [n]: materials and labour in turn, all of one category, cost 10 each.
Map<String, dynamic> _line(int n) => {
  'id': 'line-$n',
  'boq_item_type': n.isEven ? 'material' : 'labour',
  'boq_item_category': {'item_category_name': 'Civil'},
  'planned_cost': 10,
  'planned_quantity': 2,
};

class _Budgets extends Fake implements BudgetRepository {
  final calls = <(int, String?)>[];

  @override
  Future<BudgetLineFetchResponse> fetchBudgetLinesGeneric({
    required String companyId,
    String? projectCode,
    String? boqHeaderPk,
    String? boqLineItemPk,
    String? budgetHeaderId,
    String? versionId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    calls.add((page!, search));
    final lines = [
      for (
        var i = (page - 1) * pageSize;
        i < page * pageSize && i < _total;
        i++
      )
        _line(i),
    ];
    Map<String, dynamic> type(String name) => {
      name: [
        {
          'Civil': {
            'data': [
              for (final line in lines)
                if (line['boq_item_type'] == name) line,
            ],
          },
        },
      ],
    };
    return BudgetLineFetchResponse.fromJson({
      'count': _total,
      'total_pages': (_total / pageSize).ceil(),
      'current_page': page,
      'results': {
        'item_types': [type('material'), type('labour')],
        'grand_total': {'total_cost': 450, 'total_quantity': 90},
      },
    });
  }

  // The company's filters are not under test.
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(Exception('not faked'));
}

Future<BudgetItemsProvider> _provider(_Budgets repository) async {
  final provider = BudgetItemsProvider(repository: repository);
  await provider.selectCompany('c-1');
  return provider;
}

void main() {
  test('two pages make one group per item type, with their totals', () async {
    final provider = await _provider(_Budgets());
    expect(provider.itemTypes.map((t) => t.totalCost), [150, 150]);

    await provider.list.loadMore();

    expect(provider.itemTypes.map((t) => t.name), ['material', 'labour']);
    expect(provider.itemTypes.map((t) => t.totalCost), [230, 220]);
    expect(
      provider.itemTypes.first.categories.single.budgetLines,
      hasLength(23),
    );
    expect(provider.itemTypes.first.categories.single.totalQuantity, 46);
    expect(provider.grandTotal?.totalCost, 450);
    expect(provider.list.hasMore, isFalse);
  });

  test('the search stays on for the next page', () async {
    final repository = _Budgets();
    final provider = await _provider(repository);
    repository.calls.clear();

    await provider.handleSearch(' civil ');
    await provider.list.loadMore();

    expect(repository.calls, [(1, 'civil'), (2, 'civil')]);
  });

  testWidgets('"Loaded so far" shows only while lines are missing', (
    tester,
  ) async {
    final provider = await _provider(_Budgets());
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: provider,
          builder: (context, _) => Scaffold(
            body: TotalsFooter(
              list: provider.list,
              grandTotal: provider.grandTotal,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Loaded so far'), findsOneWidget);
    expect(find.text('Grand Total'), findsOneWidget);

    await provider.list.loadMore();
    await tester.pump();

    expect(find.text('Loaded so far'), findsNothing);
    expect(find.text('Grand Total'), findsOneWidget);
  });
}
