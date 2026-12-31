// Item categories, end to end: a child category is made under another with its
// accounts, read on its own page, changed, found through the list's filters and
// deleted, while the parent's sub-categories keep it from going. A fake ERP
// keeps the categories between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/item_category_details_screen.dart';

import '../../test/helpers/fake_server.dart';
import 'app_flows.dart';
import 'erp_flow_steps.dart';

/// An ERP with two top-level categories, one with a sub-category, and two
/// ledger accounts.
class ItemCategoryBackend {
  static const _accounts = {
    'a-1': ('1100', 'Stock on hand'),
    'a-2': ('5100', 'Cost of goods'),
  };

  late final categories = <Map<String, dynamic>>[
    _category('k-1', 'IC-001', {
      'name': 'Electronics',
      'valuation_method': 'WEIGHTED_AVG',
      'is_active': true,
      'category_priority': 20,
    }),
    _category('k-2', 'IC-002', {
      'name': 'Furniture',
      'valuation_method': 'WEIGHTED_AVG',
      'is_active': true,
      'category_priority': 10,
    }),
  ];
  final writes = <RecordedRequest>[];
  var _next = 3;

  /// A category as the detail serializer sends it, from what was posted.
  Map<String, dynamic> _category(
    String id,
    String code,
    Map<String, dynamic> body, [
    Map<String, dynamic>? parent,
  ]) => {
    'id': id,
    'code': code,
    'company': 'c-1',
    'company_name': 'TCL',
    'name': body['name'],
    'parent': parent?['id'],
    'parent_name': parent?['name'],
    'parent_code': parent?['code'],
    'valuation_method': body['valuation_method'],
    'valuation_method_display': body['valuation_method'] == 'FIFO'
        ? 'FIFO'
        : 'Weighted Average',
    for (final field in const [
      'inventory_account',
      'cogs_account',
      'adjustment_account',
      'wip_account',
      'direct_cost_account',
    ]) ...{field: body[field], '${field}_name': _accounts[body[field]]?.$2},
    'is_active': body['is_active'],
    'category_priority': body['category_priority'],
    'children_count': 0,
  };

  Map<String, dynamic>? _find(Object? id) =>
      categories.where((c) => c['id'] == id).firstOrNull;

  static FakeResponse _paged(List<Map<String, dynamic>> rows) =>
      FakeResponse(200, {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
      });

  static FakeResponse _options(String key, List<Map<String, dynamic>> rows) =>
      FakeResponse(200, {
        key: {'count': rows.length, 'next': null, 'results': rows},
      });

  FakeResponse? answer(RecordedRequest r) {
    const base = '/inventory-management/item-category';
    final query = r.uri.queryParameters;
    if (r.path.endsWith('$base/utils/')) {
      if (query['item_categories'] == 'true') {
        return _options('item_categories', [
          for (final c in categories)
            {'id': c['id'], 'code': c['code'], 'name': c['name']},
        ]);
      }
      if (query['accounts'] == 'true') {
        return _options('accounts', [
          for (final entry in _accounts.entries)
            {'id': entry.key, 'code': entry.value.$1, 'name': entry.value.$2},
        ]);
      }
      return const FakeResponse(200, {
        'valuation_method': {
          'WEIGHTED_AVG': 'Weighted Average',
          'FIFO': 'FIFO',
        },
        'companies': [
          {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
        ],
      });
    }
    if (r.path.endsWith('$base/fetch-categories/')) {
      return _paged([
        for (final c in categories)
          if ((query['parent_id'] == null ||
                  c['parent'] == query['parent_id']) &&
              (query['is_active'] == null ||
                  '${c['is_active']}' == query['is_active']))
            c,
      ]);
    }
    if (r.path.endsWith('$base/fetch-sub-categories/')) {
      return _paged([
        if (query['category_id'] == 'k-1')
          {
            'id': 's-1',
            'code': 'IC-001-IS-001',
            'name': 'Phones',
            'item_count': 3,
          },
      ]);
    }
    if (r.path.endsWith('$base/fetch-items/')) return _paged(const []);
    if (r.method == 'POST' && r.path.endsWith('$base/create-category/')) {
      writes.add(r);
      final body = Map<String, dynamic>.from(r.body as Map);
      final parent = _find(body['parent']);
      final number = '${_next++}'.padLeft(3, '0');
      final category = _category(
        'k-$number',
        parent == null ? 'IC-$number' : '${parent['code']}-001',
        body,
        parent,
      );
      categories.add(category);
      return FakeResponse(201, category);
    }
    final record = RegExp(
      '$base/([^/]+)/(details|update-category|delete-category)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final category = _find(record.group(1));
    if (category == null) {
      return const FakeResponse(404, {'error': 'Item category not found.'});
    }
    final index = categories.indexOf(category);
    switch ((r.method, record.group(2))) {
      case ('GET', 'details'):
        return FakeResponse(200, category);
      case ('PATCH', 'update-category'):
        writes.add(r);
        final body = r.body as Map<String, dynamic>;
        categories[index] = _category(
          category['id'] as String,
          category['code'] as String,
          body,
          _find(body['parent']),
        );
        return FakeResponse(200, {'message': 'ok', 'data': categories[index]});
      case ('DELETE', 'delete-category'):
        writes.add(r);
        if (category['id'] == 'k-1') {
          return const FakeResponse(400, {
            'error':
                "Cannot delete category 'Electronics'. It has associated "
                'sub-categories.',
          });
        }
        categories.removeAt(index);
        return const FakeResponse(200, {'message': 'Deleted'});
    }
    return null;
  }

  void install(FakeServer server) => server.handle(answer);
}

void itemCategoryFlows() {
  testWidgets('a category is made under another, changed and deleted', (
    tester,
  ) async {
    final backend = ItemCategoryBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.itemCategory);
    await settle(tester);
    expect(find.text('Electronics'), findsOneWidget);
    expect(find.text('Furniture'), findsOneWidget);

    // ── A child of Electronics, costed first in first out ───────────────────
    await fabStep(tester, 'Create Category');
    await tester.enterText(formField('Name'), 'Laptops');
    await chooseOption(tester, 'No parent category', 'Electronics (IC-001)');
    await tapStep(tester, find.text('FIFO'));
    await chooseOption(tester, 'Not set', 'Stock on hand (1100)');
    await revealInForm(tester, formField('Category Priority'));
    await tester.enterText(formField('Category Priority'), '30');
    await tapStep(tester, submitButton('Create Category'));

    expect(backend.writes.last.body, {
      'company': 'c-1',
      'name': 'Laptops',
      'parent': 'k-1',
      'valuation_method': 'FIFO',
      'inventory_account': 'a-1',
      'cogs_account': null,
      'adjustment_account': null,
      'wip_account': null,
      'direct_cost_account': null,
      'is_active': true,
      'category_priority': 30,
    });
    expect(find.byType(ItemCategoryDetailsScreen), findsOneWidget);
    expect(find.text('IC-001-001'), findsWidgets);
    expect(find.text('Electronics'), findsOneWidget);
    expect(find.text('Stock on hand'), findsOneWidget);

    // ── Renamed and switched off, keeping what was not touched ──────────────
    await fabStep(tester, 'Edit Category');
    await tester.enterText(formField('Name'), 'Portables');
    await revealInForm(tester, find.byType(Switch));
    await tapStep(tester, find.byType(Switch));
    await tapStep(tester, submitButton('Save Changes'));

    expect(backend.writes.last.method, 'PATCH');
    expect(backend.writes.last.body, {
      'name': 'Portables',
      'parent': 'k-1',
      'valuation_method': 'FIFO',
      'inventory_account': 'a-1',
      'cogs_account': null,
      'adjustment_account': null,
      'wip_account': null,
      'direct_cost_account': null,
      'is_active': false,
      'category_priority': 30,
    });
    expect(find.text('Portables'), findsWidgets);
    expect(find.text('Inactive'), findsOneWidget);

    // The list behind has read it again.
    await clearToasts(tester);
    await closeFabStep(tester);
    AppRoutes.navigatorKey.currentState!.pop();
    await settle(tester);
    expect(find.text('Portables'), findsOneWidget);
    await closeFabStep(tester);

    // ── Electronics has sub-categories, so it stays ─────────────────────────
    await tapStep(tester, find.text('Electronics'));
    await tapStep(tester, find.text('Subcategories'));
    expect(find.text('Phones'), findsOneWidget);
    await tapStep(tester, find.text('Overview'));
    await fabStep(tester, 'Delete Category');
    await clearToasts(tester);
    await tester.tap(dialogButton('Delete'));
    await settle(tester);
    expect(
      find.textContaining('has associated sub-categories'),
      findsOneWidget,
    );
    expect(find.byType(ItemCategoryDetailsScreen), findsOneWidget);
    await clearToasts(tester);
    await closeFabStep(tester);
    AppRoutes.navigatorKey.currentState!.pop();
    await settle(tester);
    await closeFabStep(tester);

    // ── The inactive one is found, and deleted ──────────────────────────────
    await tapStep(tester, find.byTooltip('Filters'));
    await chooseOption(tester, 'All Statuses', 'Inactive');
    await tester.tapAt(const Offset(5, 400));
    await settle(tester);
    expect(find.text('Electronics'), findsNothing);

    await tapStep(tester, find.byTooltip('Actions for Portables'));
    await tapStep(tester, find.text('Delete'));
    await tapStep(tester, dialogButton('Delete'));

    expect(backend.writes.last.method, 'DELETE');
    expect(find.text('No categories match this search.'), findsOneWidget);
    expect(backend.categories.map((c) => c['name']), [
      'Electronics',
      'Furniture',
    ]);
    await clearToasts(tester);
  });
}
