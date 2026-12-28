import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/procurementManagement/terms_and_conditions_details_screen.dart';
import 'package:nexora/screens/procurementManagement/terms_and_conditions_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/rich_text/rich_text_editor.dart';
import 'package:nexora/widgets/rich_text/rich_text_view.dart';

import '../helpers/asset_setup_fixtures.dart' show ownCompanyId;
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;
import '../helpers/terms_fixtures.dart';

const _list = TermsAndConditionsScreen();
const _details = TermsAndConditionsDetailsScreen(id: termsId);
final _detailsEndpoint = ApiEndpoints.termsDetails(termsId);

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
  ),
  matching: find.byType(EditableText),
);

/// The text area of the rich text editor.
Finder get _termsInput => find.descendant(
  of: find.byType(RichTextEditor),
  matching: find.byType(EditableText),
);

Future<void> _enter(WidgetTester tester, Finder field, String text) async {
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester, String label) =>
    tap(tester, find.widgetWithText(ElevatedButton, label));

Future<void> _confirm(WidgetTester tester, String label) => tap(
  tester,
  find
      .descendant(of: find.byType(AlertDialog), matching: find.text(label))
      .last,
);

/// Taps [finder] and looks at the screen while a toast is on it.
Future<void> _tapForToast(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _confirmButton(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

/// Submits and expects the form's own refusal, with nothing sent.
Future<void> _expectRefused(
  WidgetTester tester,
  FakeTermsApi api,
  String submit,
  String message, {
  bool confirm = false,
}) async {
  await tester.tap(find.widgetWithText(ElevatedButton, submit));
  if (confirm) {
    // An edit asks before it checks.
    await tester.pumpAndSettle();
    await tester.tap(_confirmButton('Save'));
  }
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsOneWidget);
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

Future<void> _openCreate(WidgetTester tester, FakeTermsApi api) async {
  await openTermsPage(tester, api, _list);
  await tapFabAction(tester, 'Create Terms & Conditions');
}

Future<void> _openEdit(WidgetTester tester, FakeTermsApi api) async {
  await openTermsPage(tester, api, _details);
  await tapFabAction(tester, 'Edit Terms & Conditions');
}

/// Opens the supplier dropdown of the open form and picks [name].
Future<void> _pickSupplier(
  WidgetTester tester,
  String placeholder,
  String name,
) async {
  // The field's icon opens it, whether or not something is chosen already.
  await tap(tester, find.byIcon(Icons.storefront_outlined).last);
  await tap(tester, find.text(name).last);
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

void main() {
  group('Terms & Conditions list', () {
    testWidgets('shows the templates with their status', (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _list);

      expect(find.text('Standard Purchase Terms'), findsOneWidget);
      expect(find.text('Import Terms'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(
        find.text('Company: Tanvir Ltd', findRichText: true),
        findsNWidgets(2),
      );
      expect(find.textContaining('Created 1 Dec 2026'), findsNWidgets(2));
      expect(
        api.callsTo(ApiEndpoints.termsList).single.query['company_id'],
        ownCompanyId,
      );
    });

    testWidgets('opens a template', (tester) async {
      await openTermsPage(tester, FakeTermsApi(), _list);

      await tap(tester, find.text('Standard Purchase Terms'));

      expect(
        find.text(
          'opened ${AppRoutes.termsAndConditionsDetails} '
          '(companyId: $ownCompanyId, id: $termsId)',
        ),
        findsOneWidget,
      );
    });

    testWidgets('filters by status and clears the filter', (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _list);
      await tap(tester, find.byTooltip('Filters'));

      await tap(tester, find.text('All Statuses'));
      await tap(tester, find.text('Inactive').last);

      expect(
        api.callsTo(ApiEndpoints.termsList).last.query['is_active'],
        'false',
      );
      expect(find.text('Import Terms'), findsOneWidget);
      expect(find.text('Standard Purchase Terms'), findsNothing);

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(ApiEndpoints.termsList).last.query.keys,
        unorderedEquals(['company_id', 'page', 'page_size']),
      );
      expect(find.text('Standard Purchase Terms'), findsOneWidget);
    });

    testWidgets('reads an ERP without the utils refactor', (tester) async {
      final api = FakeTermsApi(legacy: true);
      await openTermsPage(tester, api, _list);

      expect(find.text('Standard Purchase Terms'), findsOneWidget);
    });

    testWidgets('deletes a template after asking', (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Standard Purchase Terms'));
      await tap(tester, find.text('Delete'));
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await tap(tester, find.byTooltip('Actions for Standard Purchase Terms'));
      await tap(tester, find.text('Delete'));
      await _confirm(tester, 'Delete');

      expect(api.writes.single.method, 'DELETE');
      expect(api.writes.single.endpoint, ApiEndpoints.termsDelete(termsId));
      expect(api.callsTo(ApiEndpoints.termsList), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('says why a template in use cannot be deleted', (tester) async {
      final api = FakeTermsApi()
        ..failures[ApiEndpoints.termsDelete(termsId)] =
            'It is used by a purchase order.';
      await openTermsPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Standard Purchase Terms'));
      await tap(tester, find.text('Delete'));
      await _tapForToast(tester, _confirmButton('Delete'));

      expect(find.text('It is used by a purchase order.'), findsOneWidget);
      expect(find.text('Standard Purchase Terms'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets("shows a template's history", (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _list);

      await tap(tester, find.byTooltip('Actions for Standard Purchase Terms'));
      await tap(tester, find.text('View History'));

      expect(api.callsTo(ApiEndpoints.termsHistoryById(termsId)), hasLength(1));
    });

    testWidgets("shows every template's history", (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _list);

      await tapFabAction(tester, 'View All History');

      expect(api.callsTo(ApiEndpoints.termsHistory), hasLength(1));
    });

    testWidgets('says so when there are none', (tester) async {
      await openTermsPage(tester, FakeTermsApi()..rows = [], _list);

      expect(find.text('No Terms & Conditions Found.'), findsOneWidget);
    });

    testWidgets('offers a retry when the list fails', (tester) async {
      final api = FakeTermsApi()
        ..failures[ApiEndpoints.termsList] = 'ERP is down';
      await openTermsPage(tester, api, _list);

      expect(find.text('ERP is down'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Standard Purchase Terms'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(
        tester,
        api,
        _list,
        denied: {'terms-and-conditions:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.termsList), isEmpty);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openTermsPage(
        tester,
        FakeTermsApi(),
        _list,
        denied: {
          'terms-and-conditions:create',
          'terms-and-conditions:delete',
          'terms-and-conditions:audit-view',
          'terms-and-conditions:audit-view-model',
        },
      );

      expect(find.byType(ExpandableFab), findsNothing);
      // Nothing is left for the card's menu.
      expect(
        find.byTooltip('Actions for Standard Purchase Terms'),
        findsNothing,
      );
    });
  });

  group('Create Terms & Conditions', () {
    testWidgets('needs a title', (tester) async {
      final api = FakeTermsApi();
      await _openCreate(tester, api);

      await _enter(tester, _termsInput, 'Net 30');
      await _expectRefused(
        tester,
        api,
        'Create Template',
        'Title is required.',
      );
    });

    testWidgets('needs text', (tester) async {
      final api = FakeTermsApi();
      await _openCreate(tester, api);

      await _enter(tester, _field('Title'), 'Standard Terms');
      await _expectRefused(
        tester,
        api,
        'Create Template',
        'Terms and Conditions text is required.',
      );
    });

    testWidgets('does not count formatting alone as text', (tester) async {
      final api = FakeTermsApi();
      await _openCreate(tester, api);

      await _enter(tester, _field('Title'), 'Standard Terms');
      await _enter(tester, _termsInput, '   \n  ');
      await _expectRefused(
        tester,
        api,
        'Create Template',
        'Terms and Conditions text is required.',
      );
    });

    testWidgets('creates a template for every supplier and opens it', (
      tester,
    ) async {
      final api = FakeTermsApi();
      await _openCreate(tester, api);

      await _enter(tester, _field('Title'), '  Standard Terms ');
      await _enter(tester, _termsInput, 'Net 30\nNo returns');
      await _submit(tester, 'Create Template');

      final write = api.writes.single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.termsCreate);
      expect(write.data, {
        'company': ownCompanyId,
        'title': 'Standard Terms',
        'terms_and_conditions': '<p>Net 30</p><p>No returns</p>',
        'for_supplier': <Object>[],
        'is_active': true,
      });
      // The list is read again, and the new template opens, as on the web.
      expect(api.callsTo(ApiEndpoints.termsList), hasLength(2));
      expect(
        find.text(
          'opened ${AppRoutes.termsAndConditionsDetails} '
          '(companyId: $ownCompanyId, id: terms-9)',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('keeps bold text and the suppliers chosen', (tester) async {
      final api = FakeTermsApi();
      await _openCreate(tester, api);

      await _enter(tester, _field('Title'), 'Standard Terms');
      await _enter(tester, _termsInput, 'Net 30');
      tester.widget<EditableText>(_termsInput).controller.selection =
          const TextSelection(baseOffset: 0, extentOffset: 6);
      await tap(tester, find.byTooltip('Bold'));
      await _pickSupplier(tester, 'Every supplier', 'Bright Supplies');
      expect(find.text('Selected: 1'), findsOneWidget);
      await tap(tester, find.byType(Switch));
      await _submit(tester, 'Create Template');

      expect(
        api.writes.single.data!['terms_and_conditions'],
        '<p><strong>Net 30</strong></p>',
      );
      expect(api.writes.single.data!['for_supplier'], ['sup-2']);
      expect(api.writes.single.data!['is_active'], isFalse);
      await settleToasts(tester);
    });

    testWidgets('offers the suppliers of the company', (tester) async {
      final api = FakeTermsApi();
      await _openCreate(tester, api);

      final query = api.callsTo(ApiEndpoints.termsUtils).last.query;
      expect(query['suppliers'], 'true');
      expect(query['company_id'], ownCompanyId);
      await tap(tester, find.text('Every supplier'));
      expect(find.text('Acme Traders'), findsOneWidget);
      expect(find.text('Bright Supplies'), findsOneWidget);
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeTermsApi()
        ..failures[ApiEndpoints.termsCreate] = 'Title already exists';
      await _openCreate(tester, api);

      await _enter(tester, _field('Title'), 'Standard Terms');
      await _enter(tester, _termsInput, 'Net 30');
      await _tapForToast(
        tester,
        find.widgetWithText(ElevatedButton, 'Create Template'),
      );

      expect(find.text('Title already exists'), findsOneWidget);
      expect(find.text('Create Terms & Conditions'), findsOneWidget);
      expect(find.text('Standard Terms'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Terms & Conditions page', () {
    testWidgets('shows the template, its formatted text and suppliers', (
      tester,
    ) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _details);

      expect(find.text('Standard Purchase Terms'), findsWidgets);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Tanvir Ltd'), findsWidgets);
      expect(find.text('Rahim Uddin'), findsOneWidget);
      expect(find.text('Salma Akter'), findsOneWidget);
      expect(find.byType(RichTextView), findsOneWidget);
      expect(find.text('Goods must match the sample'), findsOneWidget);
      expect(find.text('Acme Traders'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
    });

    testWidgets('leaves out the update of a template never changed', (
      tester,
    ) async {
      final api = FakeTermsApi()..record = termsRecordJson(updated: false);
      await openTermsPage(tester, api, _details);

      expect(find.text('Updated By'), findsNothing);
      expect(find.text('Updated At'), findsNothing);
    });

    testWidgets('says when no suppliers are assigned', (tester) async {
      final api = FakeTermsApi()
        ..record = termsRecordJson(suppliers: const [], active: false);
      await openTermsPage(tester, api, _details);

      expect(find.text('No suppliers assigned'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('shows the history', (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _details);

      await tapFabAction(tester, 'Audit History');

      expect(api.callsTo(ApiEndpoints.termsHistoryById(termsId)), hasLength(1));
    });

    testWidgets('deletes after asking and leaves the page', (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(tester, api, _details);

      await tapFabAction(tester, 'Delete Terms & Conditions');
      await _confirm(tester, 'Delete');

      expect(api.writes.single.method, 'DELETE');
      expect(api.writes.single.endpoint, ApiEndpoints.termsDelete(termsId));
      await settleToasts(tester);
    });

    testWidgets('stays when the delete is refused', (tester) async {
      final api = FakeTermsApi()
        ..failures[ApiEndpoints.termsDelete(termsId)] =
            'It is used by a purchase order.';
      await openTermsPage(tester, api, _details);

      await tapFabAction(tester, 'Delete Terms & Conditions');
      await _tapForToast(tester, _confirmButton('Delete'));

      expect(find.text('It is used by a purchase order.'), findsOneWidget);
      expect(find.byType(RichTextView), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('leaves out what the user may not do', (tester) async {
      await openTermsPage(
        tester,
        FakeTermsApi(),
        _details,
        denied: {
          'terms-and-conditions:update',
          'terms-and-conditions:delete',
          'terms-and-conditions:audit-view',
        },
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeTermsApi()..failures[_detailsEndpoint] = 'Not found';
      await openTermsPage(tester, api, _details);

      expect(find.text('Not found'), findsOneWidget);
      api.failures.clear();
      await tap(tester, find.text('Retry'));

      expect(find.text('Salma Akter'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeTermsApi();
      await openTermsPage(
        tester,
        api,
        _details,
        denied: {'terms-and-conditions:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), isEmpty);
    });
  });

  group('Edit Terms & Conditions', () {
    testWidgets('starts from the template as it is', (tester) async {
      await _openEdit(tester, FakeTermsApi());

      expect(find.text('Edit Terms & Conditions'), findsOneWidget);
      expect(
        tester.widget<EditableText>(_field('Title')).controller.text,
        'Standard Purchase Terms',
      );
      expect(
        tester.widget<EditableText>(_termsInput).controller.text,
        contains('Goods must match the sample'),
      );
      expect(find.text('Selected: 1'), findsOneWidget);
      expect(
        find.textContaining(
          'Changes apply to purchase orders made from now on',
        ),
        findsOneWidget,
      );
    });

    testWidgets('asks before saving, and sends the text untouched', (
      tester,
    ) async {
      final api = FakeTermsApi();
      await _openEdit(tester, api);

      await _enter(tester, _field('Title'), 'Renamed Terms');
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Cancel');
      expect(api.writes, isEmpty);

      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      final write = api.writes.single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.termsUpdate(termsId));
      expect(write.data, {
        'title': 'Renamed Terms',
        // Not edited, so as it came from the server.
        'terms_and_conditions': termsRecordJson()['terms_and_conditions'],
        'for_supplier': ['sup-1'],
        'is_active': true,
      });
      expect(write.data!.containsKey('company'), isFalse);
      expect(api.callsTo(_detailsEndpoint), hasLength(2));
      await settleToasts(tester);
    });

    testWidgets('changes the text, the suppliers and the status', (
      tester,
    ) async {
      final api = FakeTermsApi();
      await _openEdit(tester, api);

      await _enter(tester, _termsInput, 'Cash on delivery');
      await _pickSupplier(tester, 'Acme Traders', 'Bright Supplies');
      expect(find.text('Selected: 2'), findsOneWidget);
      await tap(tester, find.byType(Switch));
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      final data = api.writes.single.data!;
      expect(data['terms_and_conditions'], '<p>Cash on delivery</p>');
      expect(data['for_supplier'], ['sup-1', 'sup-2']);
      expect(data['is_active'], isFalse);
      await settleToasts(tester);
    });

    testWidgets('can take every supplier off', (tester) async {
      final api = FakeTermsApi();
      await _openEdit(tester, api);

      await tap(tester, find.byIcon(Icons.close_rounded).last);
      expect(find.text('Selected: 0'), findsOneWidget);
      await _submit(tester, 'Save Changes');
      await _confirm(tester, 'Save');

      expect(api.writes.single.data!['for_supplier'], isEmpty);
      await settleToasts(tester);
    });

    testWidgets('refuses an empty title or text, as the create form does', (
      tester,
    ) async {
      final api = FakeTermsApi();
      await _openEdit(tester, api);

      await _enter(tester, _field('Title'), '  ');
      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Title is required.',
        confirm: true,
      );

      await _enter(tester, _field('Title'), 'Standard Terms');
      await _enter(tester, _termsInput, '');
      await _expectRefused(
        tester,
        api,
        'Save Changes',
        'Terms and Conditions text is required.',
        confirm: true,
      );
    });

    testWidgets('keeps the form when the server refuses', (tester) async {
      final api = FakeTermsApi()
        ..failures[ApiEndpoints.termsUpdate(termsId)] = 'Not allowed';
      await _openEdit(tester, api);

      await _enter(tester, _field('Title'), 'Renamed Terms');
      await _submit(tester, 'Save Changes');
      await _tapForToast(tester, _confirmButton('Save'));

      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.text('Edit Terms & Conditions'), findsOneWidget);
      expect(api.callsTo(_detailsEndpoint), hasLength(1));
      await settleToasts(tester);
    });
  });
}
