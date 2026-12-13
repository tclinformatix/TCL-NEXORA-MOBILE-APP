import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/offboarding/modals/offboarding_policy_form_modal.dart';
import 'package:nexora/screens/offboarding/resignation_policy_details_screen.dart';
import 'package:nexora/screens/offboarding/resignation_policy_screen.dart';
import 'package:nexora/screens/offboarding/termination_policy_details_screen.dart';
import 'package:nexora/screens/offboarding/termination_policy_screen.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/offboarding_app.dart';
import '../helpers/offboarding_fixtures.dart';

/// Resignation Policy and Termination Policy are one implementation under two
/// names, so each case runs for both.
class _Kind {
  final String title;
  final String record;
  final String feature;
  final String detailsRoute;
  final Widget list;
  final Widget Function(int id) details;
  final FakePolicyApi Function(OffboardingFakes) repo;
  final OffboardingFakes Function() fakes;

  const _Kind({
    required this.title,
    required this.record,
    required this.feature,
    required this.detailsRoute,
    required this.list,
    required this.details,
    required this.repo,
    required this.fakes,
  });

  String get plural => '${record}s';
}

OffboardingFakes _resignationFakes() => OffboardingFakes();

OffboardingFakes _terminationFakes() => OffboardingFakes(
  terminationPolicy: FakeTerminationPolicyRepository()
    ..policies = [
      policyModel(id: 2, name: 'Probation', days: 7, termination: true),
      policyModel(id: 1, linked: 3, termination: true),
    ],
);

final _kinds = [
  _Kind(
    title: 'Resignation Policy',
    record: 'Resignation',
    feature: PermissionFeature.resignationPolicy,
    detailsRoute: AppRoutes.resignationPolicyDetails,
    list: const ResignationPolicyScreen(),
    details: (id) => ResignationPolicyDetailsScreen(policyId: id),
    repo: (f) => f.resignationPolicy,
    fakes: _resignationFakes,
  ),
  _Kind(
    title: 'Termination Policy',
    record: 'Termination',
    feature: PermissionFeature.terminationPolicy,
    detailsRoute: AppRoutes.terminationPolicyDetails,
    list: const TerminationPolicyScreen(),
    details: (id) => TerminationPolicyDetailsScreen(policyId: id),
    repo: (f) => f.terminationPolicy,
    fakes: _terminationFakes,
  ),
];

Future<void> _openMenu(WidgetTester tester, String item) async {
  await tester.tap(offboardingMenuButtons.first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  for (final kind in _kinds) {
    group(kind.title, () {
      group('list', () {
        testWidgets('lists the company\'s policies as cards', (tester) async {
          await openOffboarding(tester, kind.list, fakes: kind.fakes());

          expect(find.text(kind.title), findsOneWidget);
          expect(find.text('Tanvir Constructions'), findsOneWidget);
          expect(find.text('Probation'), findsOneWidget);
          expect(find.text('Standard'), findsOneWidget);
          expect(find.text('7 Days'), findsOneWidget);
          expect(find.text('30 Days'), findsOneWidget);
          expect(find.text('0 ${kind.plural}'), findsOneWidget);
          expect(find.text('3 ${kind.plural}'), findsOneWidget);
          // Both seeded policies carry the same note.
          expect(
            find.textContaining('The usual one month', findRichText: true),
            findsNWidgets(2),
          );
        });

        testWidgets('asks for the first company\'s list with no search', (
          tester,
        ) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );

          final query = kind.repo(fakes).listQueries.single;
          expect(query['company_id'], 7);
          expect(query['search'], anyOf(isNull, isEmpty));
          expect(query['page_size'], 20);
        });

        testWidgets('says so when there are none, and offers to create', (
          tester,
        ) async {
          final fakes = kind.fakes();
          kind.repo(fakes).policies = [];
          await openOffboarding(tester, kind.list, fakes: fakes);

          expect(find.text('No Notice Period Policies'), findsOneWidget);
          expect(
            find.text(
              'No ${kind.record.toLowerCase()} policies have been set up for the selected company.',
            ),
            findsOneWidget,
          );
          expect(find.text('Create Policy'), findsOneWidget);
        });

        testWidgets('a failed load shows the backend\'s message', (
          tester,
        ) async {
          final fakes = kind.fakes();
          kind.repo(fakes).listError = offboardingError('The server is down');
          await openOffboarding(tester, kind.list, fakes: fakes);

          expect(find.text('The server is down'), findsOneWidget);
        });

        testWidgets('without view permission nothing is asked for', (
          tester,
        ) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: const {'view'},
          );

          expect(find.byType(NoPermissionDialog), findsOneWidget);
          expect(find.text('Probation'), findsNothing);
          expect(kind.repo(fakes).listQueries, isEmpty);
        });

        testWidgets('search is debounced and sent', (tester) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );

          await tester.enterText(find.byType(TextField).first, 'prob');
          await tester.pump(const Duration(milliseconds: 900));
          await tester.pumpAndSettle();

          expect(kind.repo(fakes).listQueries.last['search'], 'prob');
        });

        testWidgets('the company switch asks for the other company\'s list', (
          tester,
        ) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );

          await openOffboardingFilters(tester, '${kind.title} Filters');
          await pickOffboarding(
            tester,
            'Tanvir Constructions',
            'Tanvir Textiles',
          );

          expect(kind.repo(fakes).listQueries.last['company_id'], 8);
        });

        testWidgets('tapping a card opens that policy', (tester) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );

          await tester.tap(find.text('Probation'));
          await tester.pumpAndSettle();

          expect(fakes.pushed.last.name, kind.detailsRoute);
          expect(fakes.pushed.last.arguments, 2);
        });

        testWidgets('the card menu has edit, delete and history', (
          tester,
        ) async {
          await openOffboarding(tester, kind.list, fakes: kind.fakes());

          await tester.tap(offboardingMenuButtons.first);
          await tester.pumpAndSettle();

          expect(find.text('Edit'), findsOneWidget);
          expect(find.text('Delete'), findsOneWidget);
          expect(find.text('View History'), findsOneWidget);
        });

        testWidgets('has no menu when no action is permitted', (tester) async {
          await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: const {'update', 'delete', 'audit-view'},
          );

          expect(offboardingMenuButtons, findsNothing);
          expect(find.text('Probation'), findsOneWidget);
        });

        testWidgets('history is asked for the card\'s policy', (tester) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );

          await _openMenu(tester, 'View History');

          expect(find.text('${kind.title} History'), findsOneWidget);
          expect(kind.repo(fakes).historyRequests, [2]);
        });

        testWidgets('the model history sits next to create', (tester) async {
          await openOffboarding(tester, kind.list, fakes: kind.fakes());

          await expandOffboardingFab(tester);

          expect(
            find.byTooltip('View ${kind.title} Audit History'),
            findsOneWidget,
          );
          expect(find.byTooltip('New ${kind.title}'), findsOneWidget);
        });

        testWidgets('create is the one button without the model history', (
          tester,
        ) async {
          await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: const {'audit-view-model'},
          );

          expect(find.byType(ExpandableFab), findsNothing);
          expect(find.byTooltip('New ${kind.title}'), findsOneWidget);
        });

        testWidgets('without create permission there is no create button', (
          tester,
        ) async {
          await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: const {'create', 'audit-view-model'},
          );

          expect(find.byTooltip('New ${kind.title}'), findsNothing);
        });

        testWidgets('one policy\'s permissions are not the other\'s', (
          tester,
        ) async {
          final other = kind.feature == PermissionFeature.resignationPolicy
              ? PermissionFeature.terminationPolicy
              : PermissionFeature.resignationPolicy;
          await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            deniedPairs: {'$other|view', '$other|delete'},
          );

          expect(find.text('Probation'), findsOneWidget);
          await tester.tap(offboardingMenuButtons.first);
          await tester.pumpAndSettle();
          expect(find.text('Delete'), findsOneWidget);
        });
      });

      group('create', () {
        const onlyCreate = {'audit-view-model'};

        testWidgets('files the policy under the company and reloads', (
          tester,
        ) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: onlyCreate,
          );
          final asked = kind.repo(fakes).listQueries.length;

          await tester.tap(find.byTooltip('New ${kind.title}'));
          await tester.pumpAndSettle();
          expect(find.text('New ${kind.title}'), findsOneWidget);
          // The list's company is the one the form starts on.
          expect(find.text('Tanvir Constructions'), findsWidgets);

          await tester.enterText(
            offboardingField('Notice Period Name'),
            'Senior',
          );
          await tester.enterText(
            offboardingField('Notice Period (Days)'),
            '60',
          );
          await tester.enterText(
            offboardingField('Description (optional)'),
            'Two months',
          );
          await tester.tap(find.text('Create Policy'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          expect(kind.repo(fakes).created.single, {
            'company': 7,
            'notice_period_name': 'Senior',
            'notice_period_days': 60,
            'description': 'Two months',
          });
          expect(kind.repo(fakes).listQueries, hasLength(asked + 1));
          expect(kind.repo(fakes).listQueries.last['page'], 1);
          await settleOffboardingToasts(tester);
        });

        testWidgets('a blank description is sent as none', (tester) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: onlyCreate,
          );

          await tester.tap(find.byTooltip('New ${kind.title}'));
          await tester.pumpAndSettle();
          await tester.enterText(
            offboardingField('Notice Period Name'),
            'Senior',
          );
          await tester.tap(find.text('Create Policy'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          final payload = kind.repo(fakes).created.single;
          expect(payload['notice_period_days'], 30);
          expect(payload['description'], isNull);
          await settleOffboardingToasts(tester);
        });

        testWidgets('nothing is sent without a name', (tester) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: onlyCreate,
          );

          await tester.tap(find.byTooltip('New ${kind.title}'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Create Policy'));
          await tester.pumpAndSettle();

          expect(kind.repo(fakes).created, isEmpty);
          expect(find.byType(OffboardingPolicyFormModal), findsOneWidget);
          await settleOffboardingToasts(tester);
        });

        testWidgets('more than a year of notice is refused', (tester) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
            denied: onlyCreate,
          );

          await tester.tap(find.byTooltip('New ${kind.title}'));
          await tester.pumpAndSettle();
          await tester.enterText(
            offboardingField('Notice Period Name'),
            'Forever',
          );
          await tester.enterText(
            offboardingField('Notice Period (Days)'),
            '400',
          );
          await tester.tap(find.text('Create Policy'));
          await tester.pumpAndSettle();

          expect(kind.repo(fakes).created, isEmpty);
          await settleOffboardingToasts(tester);
        });

        testWidgets('a refused create keeps what was typed out of the list', (
          tester,
        ) async {
          final fakes = kind.fakes();
          kind.repo(fakes).mutationError = offboardingError(
            'Name already exists',
          );
          await openOffboarding(
            tester,
            kind.list,
            fakes: fakes,
            denied: onlyCreate,
          );
          final asked = kind.repo(fakes).listQueries.length;

          await tester.tap(find.byTooltip('New ${kind.title}'));
          await tester.pumpAndSettle();
          await tester.enterText(
            offboardingField('Notice Period Name'),
            'Standard',
          );
          await tester.tap(find.text('Create Policy'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          expect(kind.repo(fakes).created, isEmpty);
          expect(kind.repo(fakes).listQueries, hasLength(asked));
          await settleOffboardingToasts(tester);
        });
      });

      group('edit and delete from the list', () {
        testWidgets('edit starts from the policy and never sends the company', (
          tester,
        ) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );

          await _openMenu(tester, 'Edit');
          expect(find.text('Edit ${kind.title}'), findsOneWidget);
          expect(find.text('Save Changes'), findsOneWidget);
          expect(
            tester
                .widget<TextField>(offboardingField('Notice Period Name'))
                .controller
                ?.text,
            'Probation',
          );

          await tester.enterText(
            offboardingField('Notice Period (Days)'),
            '14',
          );
          await tester.tap(find.text('Save Changes'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          final (id, payload) = kind.repo(fakes).updated.single;
          expect(id, 2);
          expect(payload.containsKey('company'), isFalse);
          expect(payload['notice_period_name'], 'Probation');
          expect(payload['notice_period_days'], 14);
          await settleOffboardingToasts(tester);
        });

        testWidgets('delete asks first, then deletes and reloads', (
          tester,
        ) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );
          final asked = kind.repo(fakes).listQueries.length;

          await _openMenu(tester, 'Delete');
          expect(find.text('Delete ${kind.title}'), findsOneWidget);
          expect(find.text('Probation — 7 Days'), findsOneWidget);
          expect(kind.repo(fakes).deleted, isEmpty);

          await tester.tap(offboardingDialogButton('Delete'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          expect(kind.repo(fakes).deleted, [2]);
          expect(kind.repo(fakes).listQueries, hasLength(asked + 1));
          expect(find.text('Probation'), findsNothing);
          await settleOffboardingToasts(tester);
        });

        testWidgets('a policy in use cannot be deleted and stays listed', (
          tester,
        ) async {
          final fakes = kind.fakes();
          kind.repo(fakes).mutationError = offboardingError(
            'This policy is in use',
          );
          await openOffboarding(tester, kind.list, fakes: fakes);

          await _openMenu(tester, 'Delete');
          await tester.tap(offboardingDialogButton('Delete'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          expect(kind.repo(fakes).deleted, isEmpty);
          expect(find.text('Probation'), findsOneWidget);
          await settleOffboardingToasts(tester);
        });

        testWidgets('backing out of the confirmation deletes nothing', (
          tester,
        ) async {
          final fakes = await openOffboarding(
            tester,
            kind.list,
            fakes: kind.fakes(),
          );

          await _openMenu(tester, 'Delete');
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          expect(kind.repo(fakes).deleted, isEmpty);
        });
      });

      group('details', () {
        testWidgets('shows the policy and how many records use it', (
          tester,
        ) async {
          await openOffboardingDetails(
            tester,
            kind.details(1),
            fakes: kind.fakes(),
          );

          expect(find.text('Policy Specifications'), findsOneWidget);
          expect(find.text('Notice Period Name'), findsOneWidget);
          expect(find.text('30 Days'), findsOneWidget);
          expect(find.text('Tanvir Constructions'), findsWidgets);
          expect(find.text('3 ${kind.plural}'), findsOneWidget);
          expect(find.text('The usual one month'), findsOneWidget);
        });

        testWidgets('a policy with no description says so', (tester) async {
          final fakes = kind.fakes();
          kind.repo(fakes).policies = [
            policyModel(
              id: 1,
              description: null,
              termination: kind.record == 'Termination',
            ),
          ];
          await openOffboardingDetails(tester, kind.details(1), fakes: fakes);

          expect(find.text('No description provided.'), findsOneWidget);
        });

        testWidgets('a failed load shows the backend\'s message', (
          tester,
        ) async {
          final fakes = kind.fakes();
          kind.repo(fakes).detailError = offboardingError(
            'Not found',
            statusCode: 404,
          );
          await openOffboardingDetails(tester, kind.details(1), fakes: fakes);

          expect(find.text('Not found'), findsOneWidget);
        });

        testWidgets('without view permission nothing is asked for', (
          tester,
        ) async {
          await openOffboardingDetails(
            tester,
            kind.details(1),
            fakes: kind.fakes(),
            denied: const {'view'},
          );

          expect(find.byType(NoPermissionDialog), findsOneWidget);
          expect(find.text('Policy Specifications'), findsNothing);
        });

        testWidgets('history, delete and edit are the page\'s actions', (
          tester,
        ) async {
          await openOffboardingDetails(
            tester,
            kind.details(1),
            fakes: kind.fakes(),
          );

          await expandOffboardingFab(tester);

          expect(find.byTooltip('View Audit History'), findsOneWidget);
          expect(find.byTooltip('Delete ${kind.title}'), findsOneWidget);
          expect(find.byTooltip('Edit ${kind.title}'), findsOneWidget);
        });

        testWidgets('each action needs its permission', (tester) async {
          await openOffboardingDetails(
            tester,
            kind.details(1),
            fakes: kind.fakes(),
            denied: const {'delete', 'audit-view'},
          );

          // Only edit is left, so the lone button is the plain FAB.
          expect(find.byType(ExpandableFab), findsNothing);
          expect(find.byTooltip('Edit ${kind.title}'), findsOneWidget);
          expect(find.byTooltip('Delete ${kind.title}'), findsNothing);
        });

        testWidgets('edit sends the change and re-reads the policy', (
          tester,
        ) async {
          final fakes = await openOffboardingDetails(
            tester,
            kind.details(1),
            fakes: kind.fakes(),
          );

          await expandOffboardingFab(tester);
          await tester.tap(find.byTooltip('Edit ${kind.title}'));
          await tester.pumpAndSettle();
          await tester.enterText(
            offboardingField('Notice Period (Days)'),
            '45',
          );
          await tester.tap(find.text('Save Changes'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          final (id, payload) = kind.repo(fakes).updated.single;
          expect(id, 1);
          expect(payload['notice_period_days'], 45);
          expect(payload.containsKey('company'), isFalse);
          // Read once on opening, once more to show what the server now holds.
          expect(kind.repo(fakes).detailRequests, [1, 1]);
          await settleOffboardingToasts(tester);
        });

        testWidgets('delete asks first, then leaves the page', (tester) async {
          final fakes = await openOffboardingDetails(
            tester,
            kind.details(1),
            fakes: kind.fakes(),
          );

          await expandOffboardingFab(tester);
          await tester.tap(find.byTooltip('Delete ${kind.title}'));
          await tester.pumpAndSettle();
          expect(find.text('Delete ${kind.title}'), findsOneWidget);
          expect(kind.repo(fakes).deleted, isEmpty);

          await tester.tap(offboardingDialogButton('Delete'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          expect(kind.repo(fakes).deleted, [1]);
          expect(find.text('Policy Specifications'), findsNothing);
          expect(find.text('open'), findsOneWidget);
          await settleOffboardingToasts(tester);
        });

        testWidgets('a policy in use stays and the page says why', (
          tester,
        ) async {
          final fakes = kind.fakes();
          await openOffboardingDetails(tester, kind.details(1), fakes: fakes);
          kind.repo(fakes).mutationError = offboardingError(
            'This policy is in use',
          );

          await expandOffboardingFab(tester);
          await tester.tap(find.byTooltip('Delete ${kind.title}'));
          await tester.pumpAndSettle();
          await tester.tap(offboardingDialogButton('Delete'));
          await tester.pumpAndSettle(const Duration(milliseconds: 100));

          expect(kind.repo(fakes).deleted, isEmpty);
          expect(find.text('Policy Specifications'), findsOneWidget);
          await settleOffboardingToasts(tester);
        });

        testWidgets('history is asked for this policy', (tester) async {
          final fakes = await openOffboardingDetails(
            tester,
            kind.details(1),
            fakes: kind.fakes(),
          );

          await expandOffboardingFab(tester);
          await tester.tap(find.byTooltip('View Audit History'));
          await tester.pumpAndSettle();

          expect(find.text('${kind.title} History'), findsOneWidget);
          expect(kind.repo(fakes).historyRequests, [1]);
        });
      });
    });
  }
}
