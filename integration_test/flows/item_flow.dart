// Items, end to end: one is made from the list, read on its own page, given a
// supplier, renamed, reached from the list again, cloned, switched off with
// others and deleted. A fake ERP keeps the items and their suppliers between
// the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/item_details_screen.dart';

import '../../test/helpers/fake_server.dart';
import 'app_flows.dart';
import 'erp_flow_steps.dart';
import 'item_sub_category_flow.dart';

/// The sub-categories' ERP, with one item under Phones, two units and two
/// suppliers.
class ItemBackend {
  final subCategories = ItemSubCategoryBackend();

  static const _units = [
    {'id': 'u-1', 'name': 'Piece', 'symbol': 'pc'},
    {'id': 'u-2', 'name': 'Box', 'symbol': 'bx'},
  ];
  static const _suppliers = {'p-1': 'Acme Traders', 'p-2': 'Delta Supplies'};

  late final items = <Map<String, dynamic>>[
    _item('i-1', 'SKU-001', {
      'name': 'Handset',
      'sub_category': 's-1',
      'base_uom': 'u-1',
      'purchase_uom': 'u-1',
      'sale_uom': 'u-1',
      'is_stock_item': true,
      'is_service': false,
      'is_producible': false,
      'is_tool': false,
    }),
  ];
  final links = <Map<String, dynamic>>[];
  final writes = <RecordedRequest>[];
  var _next = 2;

  Map<String, dynamic> _unit(Object? id) =>
      _units.firstWhere((u) => u['id'] == id);

  /// An item as both its list and its details read it.
  Map<String, dynamic> _item(String id, String sku, Map<String, dynamic> body) {
    final sub = subCategories.subCategories.firstWhere(
      (s) => s['id'] == body['sub_category'],
    );
    return {
      ...body,
      'id': id,
      'sku': sku,
      'company': 'c-1',
      'company_name': 'TCL',
      'category_id': sub['category'],
      'category_name': sub['category_name'],
      'category': {
        'id': sub['category'],
        'code': sub['category_code'],
        'name': sub['category_name'],
      },
      'sub_category_name': sub['name'],
      'sub_category_detail': {'id': sub['id'], 'name': sub['name']},
      for (final field in const ['base_uom', 'purchase_uom', 'sale_uom']) ...{
        '${field}_detail': _unit(body[field]),
        '${field}_name': _unit(body[field])['name'],
        '${field}_symbol': _unit(body[field])['symbol'],
      },
      'is_active': body['is_active'] ?? true,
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

  static FakeResponse _options(String key, List<Object?> rows) =>
      FakeResponse(200, {
        key: {'count': rows.length, 'next': null, 'results': rows},
      });

  FakeResponse? _utils(Map<String, String> query) {
    if (query['categories'] == 'true') {
      return _options('categories', [
        for (final c in subCategories.categories.categories)
          {'id': c['id'], 'code': c['code'], 'name': c['name']},
      ]);
    }
    if (query['sub_categories'] == 'true') {
      return _options('sub_categories', [
        for (final s in subCategories.subCategories)
          if (s['category'] == query['category_id'])
            {'id': s['id'], 'code': s['code'], 'name': s['name']},
      ]);
    }
    if (query['uom'] == 'true') return _options('uom', _units);
    if (query['supplier'] == 'true') {
      return _options('supplier', [
        for (final entry in _suppliers.entries)
          {'id': entry.key, 'supplier_name': entry.value},
      ]);
    }
    if (query['tax_codes'] == 'true') return _options('tax_codes', const []);
    if (query['warehouse'] == 'true') return _options('warehouse', const []);
    return const FakeResponse(200, {
      'valuation_method': {'WEIGHTED_AVG': 'Weighted Average', 'FIFO': 'FIFO'},
      'companies': [
        {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
      ],
    });
  }

  FakeResponse? _supplierWrite(RecordedRequest r, String item, String action) {
    final body = r.body is Map ? r.body as Map : const {};
    final linkId = body['link_id'] ?? r.uri.queryParameters['link_id'];
    writes.add(r);
    switch (action) {
      case 'add-supplier':
        links.add({
          'id': 'l-${links.length + 1}',
          'item': item,
          'supplier': body['supplier'],
          'supplier_name': _suppliers[body['supplier']],
          'supplier_sku': body['supplier_sku'],
          'last_purchase_price': body['last_purchase_price'],
          'lead_time_days': body['lead_time_days'],
          'is_preferred': body['is_preferred'],
        });
      case 'set-preferred-supplier':
        for (final link in links) {
          link['is_preferred'] = link['id'] == linkId;
        }
      case 'remove-supplier':
        links.removeWhere((l) => l['id'] == linkId);
      default:
        return null;
    }
    return const FakeResponse(200, {'message': 'ok'});
  }

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/inventory-management/item';
    final query = r.uri.queryParameters;
    if (r.path.endsWith('$base/utils/')) return _utils(query);
    if (r.path.endsWith('$base/fetch-items/')) {
      return _paged([
        for (final item in items)
          if (query['is_active'] == null ||
              '${item['is_active']}' == query['is_active'])
            item,
      ]);
    }
    if (r.path.endsWith('/stock/balance/fetch/')) return _paged(const []);
    // The units and conversions tabs of an item read these.
    if (r.path.endsWith('/uom/fetch-uoms/') ||
        r.path.endsWith('/uom-conversion/fetch-conversions/')) {
      return _paged(const []);
    }
    if (r.method == 'POST' && r.path.endsWith('$base/create-item/')) {
      writes.add(r);
      final number = _next++;
      final body = Map<String, dynamic>.from(r.body as Map);
      final item = _item('i-$number', 'SKU-00$number', body);
      items.add(item);
      return FakeResponse(201, item);
    }
    if (r.method == 'POST' && r.path.endsWith('$base/bulk-deactivate/')) {
      writes.add(r);
      final ids = (r.body as Map)['item_ids'] as List;
      for (final item in items) {
        if (ids.contains(item['id'])) item['is_active'] = false;
      }
      return const FakeResponse(200, {'message': 'ok'});
    }
    final record = RegExp('$base/([^/]+)/([a-z-]+)/\$').firstMatch(r.path);
    if (record == null) return null;
    final item = items.where((i) => i['id'] == record.group(1)).firstOrNull;
    if (item == null) {
      return const FakeResponse(404, {'error': 'Item not found.'});
    }
    final id = item['id'] as String;
    final action = record.group(2)!;
    switch (action) {
      case 'fetch-item-detail':
        return FakeResponse(200, {
          ...item,
          'preferred_supplier': links
              .where((l) => l['is_preferred'] == true && l['item'] == id)
              .firstOrNull,
        });
      case 'suppliers':
        return _paged([
          for (final link in links)
            if (link['item'] == id) link,
        ]);
      case 'update-item':
        writes.add(r);
        items[items.indexOf(item)] = _item(id, item['sku'] as String, {
          ...Map<String, dynamic>.from(r.body as Map),
        });
        return const FakeResponse(200, {'message': 'ok'});
      case 'clone-item':
        writes.add(r);
        final number = _next++;
        items.add({
          ...item,
          'id': 'i-$number',
          'sku': 'SKU-00$number',
          'name': (r.body as Map)['new_name'] ?? '${item['name']} (Copy)',
        });
        return const FakeResponse(201, {'message': 'ok'});
      case 'delete-item':
        writes.add(r);
        item['is_active'] = false;
        return const FakeResponse(200, {'message': 'ok'});
      default:
        return _supplierWrite(r, id, action);
    }
  }

  void install(FakeServer server) => server.handle(
    (r) =>
        _answer(r) ??
        subCategories.answer(r) ??
        subCategories.categories.answer(r),
  );
}

/// Leaves the page, once nothing lies over it.
Future<void> _back(WidgetTester tester) async {
  await clearToasts(tester);
  await closeFabStep(tester);
  AppRoutes.navigatorKey.currentState!.pop();
  await settle(tester);
}

Future<void> _tab(WidgetTester tester, String title) => tapStep(
  tester,
  find.descendant(of: find.byType(TabBar), matching: find.text(title)),
);

void itemFlows() {
  testWidgets('an item is made, supplied, renamed, cloned and switched off', (
    tester,
  ) async {
    final backend = ItemBackend();
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.item);
    await settle(tester);
    expect(find.text('Handset'), findsOneWidget);

    // ── One made from the list ──────────────────────────────────────────────
    await fabStep(tester, 'Create Item');
    await chooseOption(tester, 'Select category', 'Electronics (IC-001)');
    await chooseOption(tester, 'Select sub category', 'Phones (IC-001-IS-001)');
    await tester.enterText(formField('Item Name'), 'Charger');
    await chooseOption(tester, 'Select base UoM', 'Piece (pc)');
    await tapStep(tester, find.text('Type & Stock'));
    await tapStep(tester, find.text('Stock Item'));
    await tapStep(tester, submitButton('Create Item'));

    var body = backend.writes.last.body as Map;
    expect(body['name'], 'Charger');
    expect(body['sub_category'], 's-1');
    expect(body['purchase_uom'], 'u-1');
    expect(body['is_stock_item'], isTrue);
    expect(find.byType(ItemDetailsScreen), findsOneWidget);
    expect(find.text('SKU: SKU-002'), findsOneWidget);

    // ── Two suppliers, the second made the preferred one ────────────────────
    await _tab(tester, 'Suppliers');
    for (final name in ['Acme Traders', 'Delta Supplies']) {
      await clearToasts(tester);
      await tester.tap(find.byTooltip('Link Supplier'));
      await settle(tester);
      await chooseOption(tester, 'Select a supplier', name);
      await tapStep(tester, submitButton('Link Supplier'));
    }
    expect(backend.links.map((l) => l['supplier']), ['p-1', 'p-2']);

    await tapStep(tester, find.byTooltip('Actions for Delta Supplies'));
    await tapStep(tester, find.text('Set as Preferred'));
    expect(backend.writes.last.body, {'link_id': 'l-2'});
    await _tab(tester, 'Overview');
    expect(find.text('Delta Supplies'), findsOneWidget);

    // ── Renamed ─────────────────────────────────────────────────────────────
    await fabStep(tester, 'Edit Item');
    await tester.enterText(formField('Item Name'), 'Fast charger');
    await tapStep(tester, submitButton('Save Changes'));
    await tapStep(tester, dialogButton('Save'));

    body = backend.writes.last.body as Map;
    expect(backend.writes.last.method, 'PATCH');
    expect(body['name'], 'Fast charger');
    expect(body['is_active'], isTrue);
    expect(find.text('Fast charger'), findsWidgets);
    await _back(tester);

    // ── The list has read it, and clones it ─────────────────────────────────
    expect(find.text('Fast charger'), findsOneWidget);
    await closeFabStep(tester);
    await tapStep(tester, find.byTooltip('Actions for Fast charger'));
    await tapStep(tester, find.text('Clone'));
    await tester.enterText(formField('New Name (Optional)'), 'Car charger');
    await tapStep(tester, submitButton('Clone Item'));

    expect(backend.writes.last.body, {'new_name': 'Car charger'});
    expect(find.text('Car charger'), findsOneWidget);

    // ── Two switched off together ───────────────────────────────────────────
    await tapStep(tester, find.byTooltip('More actions'));
    await tapStep(tester, find.text('Select Items'));
    await tapStep(tester, find.text('Fast charger'));
    await tapStep(tester, find.text('Car charger'));
    await tapStep(tester, submitButton('Deactivate (2)'));
    await tapStep(tester, dialogButton('Deactivate'));

    expect(backend.writes.last.body, {
      'item_ids': ['i-2', 'i-3'],
    });
    expect(find.text('Inactive'), findsNWidgets(2));

    // ── And the first one deleted, which keeps it ───────────────────────────
    // Back to the top, past the ones ticked.
    await tester.drag(find.text('Car charger'), const Offset(0, 1500));
    await settle(tester);
    await tapStep(tester, find.byTooltip('Actions for Handset'));
    await tapStep(tester, find.text('Delete'));
    await tapStep(tester, dialogButton('Delete'));

    expect(backend.writes.last.method, 'DELETE');
    expect(backend.items, hasLength(3));
    expect(find.text('Inactive'), findsNWidgets(3));
    await clearToasts(tester);
  });
}
