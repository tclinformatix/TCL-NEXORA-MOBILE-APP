import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/leaveManagementProviders/paged_option_list.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_form_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_line_form_provider.dart';
import 'package:nexora/repositories/requisitionManagementRepositories/requisition_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/requisitionManagement/modals/requisition_form_modal.dart';
import 'package:nexora/screens/requisitionManagement/modals/requisition_line_form_modal.dart';
import 'package:nexora/screens/requisitionManagement/requisition_details_screen.dart';
import 'package:nexora/screens/requisitionManagement/requisition_list_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../helpers/requisition_fixtures.dart';
import '../helpers/requisition_test_app.dart';

/// Opens the dropdown showing [placeholder] and picks [option].
Future<void> _pick(
  WidgetTester tester,
  String placeholder,
  String option,
) async {
  await tap(tester, find.text(placeholder).last);
  await tap(tester, find.text(option).last);
}

/// The text input labelled [label].
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextFormField),
);

Future<void> _openAddLine(WidgetTester tester, FakeRequisitionApi api) async {
  await openRequisitionPage(
    tester,
    api,
    const RequisitionDetailsScreen(requisitionId: 'r-1'),
  );
  await openTab(tester, 'Line Items');
  await tapFabAction(tester, 'Add Line Item');
}

Future<void> _toGeneralItem(WidgetTester tester) => tap(
  tester,
  find.descendant(
    of: find.byType(RequisitionLineFormModal),
    matching: find.text('General'),
  ),
);

/// The inputs of the line form, in order: quantity, price, specification,
/// remarks.
Future<void> _enter(WidgetTester tester, int input, String text) async {
  final fields = find.descendant(
    of: find.byType(RequisitionLineFormModal),
    matching: find.byType(TextFormField),
  );
  await tester.enterText(fields.at(input), text);
  await tester.pumpAndSettle();
}

Future<void> _expectWarning(
  WidgetTester tester,
  String button,
  String message,
) async {
  await tester.tap(find.text(button).last);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsOneWidget);
  await settleToasts(tester);
}

void main() {
  group('creating a requisition', () {
    testWidgets('sends what was picked and opens the new one', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, const RequisitionListScreen());
      await tapFabAction(tester, 'Create Requisition');

      await _pick(tester, 'Select Project', 'Rampura (RMP)');
      await _pick(tester, 'Select Cost Center', 'Civil Works');
      await _pick(tester, 'Select To Store', 'Site Store (SITE)');
      await tester.enterText(_field('Description'), 'Footing pour');
      await tap(
        tester,
        find.descendant(
          of: find.byType(RequisitionFormModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );

      final data = api.callsTo(ApiEndpoints.requisitionsCreate).single.data!;
      expect(data['project'], 'p-1');
      expect(data['cost_center'], 'c-1');
      expect(data['to_store'], 'w-2');
      expect(data['from_store'], isNull);
      expect(data['priority'], 'MEDIUM');
      expect(data['description'], 'Footing pour');
      await settleToasts(tester);
      expect(
        find.text('opened ${AppRoutes.requisitionDetails} r-new'),
        findsOneWidget,
      );
    });

    testWidgets('names what is missing and sends nothing', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, const RequisitionListScreen());
      await tapFabAction(tester, 'Create Requisition');

      await tester.tap(
        find.descendant(
          of: find.byType(RequisitionFormModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        find.text('Please select: Project, Cost Center, To Store'),
        findsOneWidget,
      );
      expect(api.callsTo(ApiEndpoints.requisitionsCreate), isEmpty);
      await settleToasts(tester);
    });

    testWidgets('the cost center and store wait for a project', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, const RequisitionListScreen());
      await tapFabAction(tester, 'Create Requisition');
      expect(find.text('Select a project first'), findsNWidgets(2));

      await _pick(tester, 'Select Project', 'Rampura (RMP)');

      expect(find.text('Select a project first'), findsNothing);
      expect(
        api.calls.any(
          (c) =>
              c.query['cost_center'] == 'true' &&
              c.query['project_code'] == 'RMP',
        ),
        isTrue,
      );
    });

    testWidgets('failed pickers can be retried', (tester) async {
      final api = FakeRequisitionApi();
      await openRequisitionPage(tester, api, const RequisitionListScreen());
      api.failures[ApiEndpoints.requisitionInfoUtils] = 'Options are down';
      await tapFabAction(tester, 'Create Requisition');
      expect(find.text('Options are down'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Options are down'), findsNothing);
    });
  });

  group('the pickers search on the server', () {
    test('of the requisition form, project lists within the project', () async {
      final api = FakeRequisitionApi();
      final form = RequisitionFormProvider(
        repository: RequisitionRepository(apiService: api),
        companyId: 'co-1',
      );
      await form.load();
      await form.selectProject('RMP');

      Future<Map<String, dynamic>> search<T>(
        PagedOptionList<T> list,
        PagedOptionFetcher<T> fetcher,
      ) async {
        await form.search(list, 'a', fetcher);
        return api.calls.last.query;
      }

      expect(
        await search(form.projects, form.projectsFetcher),
        containsPair('projects_search', 'a'),
      );
      expect(
        await search(form.employees, form.employeesFetcher),
        containsPair('employees_search', 'a'),
      );
      expect(
        await search(form.fromStores, form.fromStoresFetcher),
        containsPair('company_warehouse_search', 'a'),
      );
      for (final (list, fetcher, key) in [
        (form.toStores, form.toStoresFetcher, 'warehouse_search'),
        (form.costCenters, form.costCentersFetcher, 'cost_center_search'),
      ]) {
        final query = await search(list, fetcher);
        expect(query, containsPair(key, 'a'));
        expect(query, containsPair('project_code', 'RMP'));
      }
      form.dispose();
    });

    test('of the line form', () async {
      final api = FakeRequisitionApi();
      final form = RequisitionLineFormProvider(
        repository: RequisitionRepository(apiService: api),
        companyId: 'co-1',
        projectCode: 'RMP',
      );
      await form.load();

      await form.searchUnits('ba');
      expect(api.calls.last.query, containsPair('unit_search', 'ba'));
      await form.searchProjectWorks('fo');
      expect(api.calls.last.query, containsPair('project_works_search', 'fo'));
      form.dispose();
    });
  });

  group('adding a line item', () {
    testWidgets('a budgeted item is found through its BOQ', (tester) async {
      final api = FakeRequisitionApi();
      await _openAddLine(tester, api);

      // The only BOQ of the project work is picked by itself.
      await _pick(tester, 'Select Project Work', 'Foundation');
      await _pick(tester, 'Select BOQ Line', 'Concrete Works');
      await _pick(tester, 'Select Item', 'Cement (CEM-01)');

      // What the budget has left, and its rate filled in as the price.
      expect(find.byType(RequisitionBudgetPanel), findsOneWidget);
      expect(find.text('40 bag'), findsOneWidget);
      await _enter(tester, 0, '50');
      expect(
        find.text(
          'Over the remaining budget by 10 bag. It can still be requested.',
        ),
        findsOneWidget,
      );

      await tap(tester, find.text('Add Item'));

      final data = api
          .callsTo(ApiEndpoints.requisitionLineItemCreate)
          .single
          .data!;
      expect(data['requisition'], 'r-1');
      expect(data['requisition_item'], 'i-1');
      expect(data['boq_budgeting_line'], 'bg-1');
      expect(data['requisition_item_type'], 'BUDGETED_BOQ_ITEMS');
      expect(data['project_work'], 'pw-1');
      expect(data['requisition_quantity'], 50);
      expect(data['unit'], 'u-1');
      expect(data['unit_price'], 480);
      expect(find.byType(RequisitionLineFormModal), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a general item needs no BOQ', (tester) async {
      final api = FakeRequisitionApi();
      await _openAddLine(tester, api);
      await _toGeneralItem(tester);

      await _pick(tester, 'Select Item', 'Cement (CEM-01)');
      await _enter(tester, 0, '4');
      await _enter(tester, 1, '510.5');
      await tap(tester, find.text('Add Item'));

      final data = api
          .callsTo(ApiEndpoints.requisitionLineItemCreate)
          .single
          .data!;
      expect(data['requisition_item_type'], 'GENERAL_ITEMS');
      expect(data.containsKey('boq_budgeting_line'), isFalse);
      expect(data['project_work'], isNull);
      expect(data['unit_price'], 510.5);
      await settleToasts(tester);
    });

    testWidgets('Add and Start Another keeps the form open and clears it', (
      tester,
    ) async {
      final api = FakeRequisitionApi();
      await _openAddLine(tester, api);
      await _toGeneralItem(tester);
      await _pick(tester, 'Select Item', 'Cement (CEM-01)');
      await _enter(tester, 0, '4');
      await _enter(tester, 1, '500');

      await tap(tester, find.text('Add and Start Another'));

      expect(api.callsTo(ApiEndpoints.requisitionLineItemCreate), hasLength(1));
      expect(find.byType(RequisitionLineFormModal), findsOneWidget);
      expect(find.text('Select Item'), findsWidgets);
      expect(find.text('Line total: 0'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('says what is missing, one thing at a time', (tester) async {
      final api = FakeRequisitionApi();
      await _openAddLine(tester, api);

      await _expectWarning(tester, 'Add Item', 'Select a project work');
      await _toGeneralItem(tester);
      await _expectWarning(tester, 'Add Item', 'Select an item');
      await _pick(tester, 'Select Item', 'Cement (CEM-01)');
      await _expectWarning(tester, 'Add Item', 'Enter a quantity above zero');
      await _enter(tester, 0, '4');
      await _expectWarning(tester, 'Add Item', 'Enter a unit price above zero');

      expect(api.callsTo(ApiEndpoints.requisitionLineItemCreate), isEmpty);
    });

    testWidgets('a refused line stays on screen with what was typed', (
      tester,
    ) async {
      final api = FakeRequisitionApi()
        ..failures[ApiEndpoints.requisitionLineItemCreate] =
            'Item already on this requisition';
      await _openAddLine(tester, api);
      await _toGeneralItem(tester);
      await _pick(tester, 'Select Item', 'Cement (CEM-01)');
      await _enter(tester, 0, '4');
      await _enter(tester, 1, '500');

      await _expectWarning(
        tester,
        'Add Item',
        'Item already on this requisition',
      );

      expect(find.byType(RequisitionLineFormModal), findsOneWidget);
      expect(find.text('Line total: 2,000'), findsOneWidget);
    });
  });
}
