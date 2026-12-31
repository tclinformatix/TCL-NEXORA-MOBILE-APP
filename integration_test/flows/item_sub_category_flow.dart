// Item sub-categories, end to end: one is made from the list and renamed, its
// category is reached from it and makes another, one with items stays when
// deleted and an empty one goes. A fake ERP keeps both levels between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/item_category_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/item_sub_category_details_screen.dart';

import '../../test/helpers/fake_server.dart';
import 'app_flows.dart';
import 'erp_flow_steps.dart';
import 'item_category_flow.dart';

/// The categories' ERP, with a sub-category of three items under Electronics.
class ItemSubCategoryBackend {
  final categories = ItemCategoryBackend();

  late final subCategories = <Map<String, dynamic>>[
    _sub('s-1', 'IC-001-IS-001', 'Phones', 'k-1', items: 3),
  ];
  final writes = <RecordedRequest>[];
  var _next = 2;

  Map<String, dynamic> _sub(
    String id,
    String code,
    String name,
    String categoryId, {
    int items = 0,
  }) {
    final category = categories.categories.firstWhere(
      (c) => c['id'] == categoryId,
    );
    return {
      'id': id,
      'code': code,
      'name': name,
      'category': categoryId,
      'category_name': category['name'],
      'category_code': category['code'],
      'company': 'c-1',
      'company_name': 'TCL',
      'item_count': items,
      'items_count': items,
    };
  }

  static FakeResponse _paged(List<Map<String, dynamic>> rows) =>
      FakeResponse(200, {
        'count': rows.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': rows,
      });

  List<Map<String, dynamic>> _of(String? categoryId) => [
    for (final sub in subCategories)
      if (categoryId == null || sub['category'] == categoryId) sub,
  ];

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/inventory-management/item-subcategory';
    final query = r.uri.queryParameters;
    // The category's own tab lists the same records.
    if (r.path.endsWith('/item-category/fetch-sub-categories/')) {
      return _paged(_of(query['category_id']));
    }
    if (r.path.endsWith('$base/utils/')) {
      if (query['item_categories'] == 'true') {
        return FakeResponse(200, {
          'item_categories': {
            'count': categories.categories.length,
            'next': null,
            'results': [
              for (final c in categories.categories)
                {'id': c['id'], 'code': c['code'], 'name': c['name']},
            ],
          },
        });
      }
      return const FakeResponse(200, {
        'companies': [
          {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
        ],
      });
    }
    if (r.path.endsWith('$base/fetch-subcategories/')) {
      return _paged(_of(query['category_id']));
    }
    if (r.path.endsWith('$base/fetch-items/')) return _paged(const []);
    if (r.method == 'POST' && r.path.endsWith('$base/create-subcategory/')) {
      writes.add(r);
      final body = r.body as Map;
      final number = _next++;
      final sub = _sub(
        's-$number',
        'IS-${'$number'.padLeft(3, '0')}',
        body['name'] as String,
        body['category'] as String,
      );
      subCategories.add(sub);
      return FakeResponse(201, sub);
    }
    final record = RegExp(
      '$base/([^/]+)/(details|update-subcategory|delete-subcategory)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final sub = subCategories
        .where((s) => s['id'] == record.group(1))
        .firstOrNull;
    if (sub == null) {
      return const FakeResponse(404, {'error': 'Item sub-category not found.'});
    }
    switch ((r.method, record.group(2))) {
      case ('GET', 'details'):
        return FakeResponse(200, sub);
      case ('PATCH', 'update-subcategory'):
        writes.add(r);
        sub['name'] = (r.body as Map)['name'];
        return FakeResponse(200, {'message': 'ok', 'data': sub});
      case ('DELETE', 'delete-subcategory'):
        writes.add(r);
        if (sub['item_count'] != 0) {
          return FakeResponse(400, {
            'error':
                "Cannot delete sub-category '${sub['name']}'. It has "
                'associated items.',
          });
        }
        subCategories.remove(sub);
        return const FakeResponse(200, {'message': 'Deleted'});
    }
    return null;
  }

  void install(FakeServer server) =>
      server.handle((r) => _answer(r) ?? categories.answer(r));
}

/// Leaves the page, once nothing lies over it.
Future<void> _back(WidgetTester tester) async {
  await clearToasts(tester);
  await closeFabStep(tester);
  AppRoutes.navigatorKey.currentState!.pop();
  await settle(tester);
}

void itemSubCategoryFlows() {
  testWidgets('sub-categories are made from both sides, renamed and deleted', (
    tester,
  ) async {
    final backend = ItemSubCategoryBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.itemSubCategory);
    await settle(tester);
    expect(find.text('Phones'), findsOneWidget);

    // ── One under Furniture, from the list ──────────────────────────────────
    await fabStep(tester, 'Create Subcategory');
    await tester.enterText(formField('Subcategory Name'), 'Tables');
    await chooseOption(tester, 'Select category', 'Furniture (IC-002)');
    await tapStep(tester, submitButton('Create Subcategory'));

    expect(backend.writes.last.body, {'category': 'k-2', 'name': 'Tables'});
    expect(find.byType(ItemSubCategoryDetailsScreen), findsOneWidget);
    expect(find.text('IS-002'), findsWidgets);

    // ── Renamed ─────────────────────────────────────────────────────────────
    await fabStep(tester, 'Edit Subcategory');
    await tester.enterText(formField('Subcategory Name'), 'Desks');
    await tapStep(tester, submitButton('Save Changes'));

    expect(backend.writes.last.method, 'PATCH');
    expect(backend.writes.last.body, {'name': 'Desks'});
    expect(find.text('Desks'), findsWidgets);

    // ── Its category lists it, and makes another ────────────────────────────
    await clearToasts(tester);
    await closeFabStep(tester);
    await tapStep(tester, find.byTooltip('View Category'));
    expect(find.byType(ItemCategoryDetailsScreen), findsOneWidget);
    await tapStep(tester, find.text('Subcategories'));
    expect(find.text('Desks'), findsOneWidget);

    await tester.tap(find.byTooltip('Create Subcategory'));
    await settle(tester);
    await tester.enterText(formField('Subcategory Name'), 'Stools');
    await tapStep(tester, submitButton('Create Subcategory'));

    expect(backend.writes.last.body, {'category': 'k-2', 'name': 'Stools'});
    expect(find.byType(ItemSubCategoryDetailsScreen), findsOneWidget);

    await _back(tester);
    expect(find.text('Stools'), findsOneWidget);
    await _back(tester);
    await _back(tester);

    // ── The list has read both ──────────────────────────────────────────────
    expect(find.text('Desks'), findsOneWidget);
    expect(find.text('Stools'), findsOneWidget);
    await closeFabStep(tester);

    // ── One with items stays, an empty one goes ─────────────────────────────
    await tapStep(tester, find.byTooltip('Actions for Phones'));
    await tapStep(tester, find.text('Delete'));
    await clearToasts(tester);
    await tester.tap(dialogButton('Delete'));
    await settle(tester);
    expect(find.textContaining('has associated items'), findsOneWidget);
    expect(find.text('Phones'), findsOneWidget);

    await tapStep(tester, find.byTooltip('Actions for Stools'));
    await tapStep(tester, find.text('Delete'));
    await tapStep(tester, dialogButton('Delete'));

    expect(backend.writes.last.method, 'DELETE');
    expect(backend.subCategories.map((s) => s['name']), ['Phones', 'Desks']);
    expect(find.text('Stools'), findsNothing);
    await clearToasts(tester);
  });
}
