import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/leaveManagementProviders/signatory_layer_form_provider.dart';
import 'package:nexora/screens/leaveManagement/modals/signatory_layer_form_modals.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_signatory_layer_repository.dart';

class _Opened {
  Map<String, dynamic>? result;
}

Future<_Opened> _openModal(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final opened = _Opened();
  await tester.pumpWidget(
    ToastificationWrapper(
      child: ChangeNotifierProvider(
        create: (_) => SignatoryLayerFormProvider(
          repository: FakeSignatoryLayerRepository(),
        ),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  opened.result =
                      await showModalBottomSheet<Map<String, dynamic>>(
                        context: context,
                        useSafeArea: true,
                        isScrollControlled: true,
                        builder: (_) => const SignatoryLayerBulkCreateModal(
                          defaultCompany: kTestCompany,
                          defaultLocation: kTestLocation,
                          defaultLeaveType: kTestLeaveType,
                        ),
                      );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return opened;
}

/// Opens the picker whose closed field shows [hint], adds [name], closes it.
Future<void> _pickSignatory(
  WidgetTester tester, {
  required String hint,
  required String name,
}) async {
  await tester.tap(find.text(hint));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
  // Tap the overlay's backdrop to close the panel.
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts with a single layer that cannot be removed', (
    tester,
  ) async {
    await _openModal(tester);

    expect(find.text('Layer 1'), findsOneWidget);
    expect(find.text('Layer 2'), findsNothing);
    expect(find.text('Remove'), findsNothing);
  });

  testWidgets('preselects the leave type and lists layers newest first', (
    tester,
  ) async {
    await _openModal(tester);
    expect(find.text('Casual Leave'), findsOneWidget);

    await tester.tap(find.text('Add Layer'));
    await tester.pumpAndSettle();

    expect(find.text('Remove'), findsNWidgets(2));
    expect(
      tester.getTopLeft(find.text('Layer 2')).dy,
      lessThan(tester.getTopLeft(find.text('Layer 1')).dy),
    );

    await tester.tap(find.text('Remove').first);
    await tester.pumpAndSettle();

    expect(find.text('Layer 2'), findsNothing);
    expect(find.text('Layer 1'), findsOneWidget);
  });

  testWidgets('submitting an empty layer keeps the modal open', (tester) async {
    final opened = await _openModal(tester);

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    // Validation failed: nothing was returned and the form is still there.
    // (The warning toast itself doesn't render under `flutter test`.)
    expect(opened.result, isNull);
    expect(find.text('Bulk Create Signatory Layers'), findsOneWidget);
  });

  testWidgets('submits the layers in ascending order', (tester) async {
    final opened = await _openModal(tester);
    await tester.tap(find.text('Add Layer'));
    await tester.pumpAndSettle();

    await _pickSignatory(
      tester,
      hint: 'Search and select signatories for Layer 1…',
      name: 'Alice Smith',
    );
    await _pickSignatory(
      tester,
      hint: 'Search and select signatories for Layer 2…',
      name: 'Bob Jones',
    );

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(opened.result, {
      'leave_policies': [3],
      'signatory_location': 20,
      'layers': [
        {
          'signatories': ['E1'],
        },
        {
          'signatories': ['E2'],
        },
      ],
    });
  });

  testWidgets('removing a layer keeps the other layer\'s signatories', (
    tester,
  ) async {
    final opened = await _openModal(tester);
    await tester.tap(find.text('Add Layer'));
    await tester.pumpAndSettle();
    await _pickSignatory(
      tester,
      hint: 'Search and select signatories for Layer 2…',
      name: 'Bob Jones',
    );

    // Layer 1 sits below Layer 2; remove it (the last "Remove" button).
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();

    // Bob's layer is now the only one, renumbered to Layer 1.
    expect(find.text('Layer 2'), findsNothing);
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(opened.result?['layers'], [
      {
        'signatories': ['E2'],
      },
    ]);
  });
}
