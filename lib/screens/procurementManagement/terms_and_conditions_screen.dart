import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/terms_and_conditions_models.dart';
import '../../providers/procurementManagementProviders/terms_and_conditions_list_provider.dart';
import '../../repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/erp/erp_paged_list_view.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/terms_and_conditions_modals.dart';
import 'utils/terms_and_conditions_widgets.dart';

/// Opens a template's own page.
Future<Object?> openTermsAndConditions(String id, {String? companyId}) async =>
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.termsAndConditionsDetails,
      arguments: (id: id, companyId: companyId),
    );

/// The reusable terms a purchase order starts from.
class TermsAndConditionsScreen extends StatelessWidget {
  const TermsAndConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => TermsAndConditionsListProvider(
      context.read<TermsAndConditionsRepository>(),
    ),
    child: const _ListPage(),
  );
}

class _ListPage extends StatefulWidget {
  const _ListPage();

  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> {
  late final TermsAndConditionsListProvider _provider = context
      .read<TermsAndConditionsListProvider>();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _open(String id) async {
    await openTermsAndConditions(id, companyId: _provider.companyId);
    // It may have been changed or deleted there.
    if (mounted) await _provider.fetch(silent: true);
  }

  Future<void> _create() async {
    TermsRecord? created;
    await showErpSheet<void>(
      context,
      TermsFormModal(
        repository: _provider.repository,
        companyId: _provider.companyId!,
        onSave: (draft) async {
          created = await _provider.create(draft);
          return created != null;
        },
      ),
    );
    // As on the web, the new template opens.
    final id = created?.id;
    if (id != null && id.isNotEmpty && mounted) await _open(id);
  }

  Future<void> _delete(TermsRow row) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Terms & Conditions',
      subtitle: 'Delete "${row.title}"? Orders already made keep their text.',
    );
    if (confirmed && mounted) await _provider.delete(row.id);
  }

  void _history(TermsRow row) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.termsHistoryById(row.id),
    title: 'Terms & Conditions History',
    name: row.title,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ErpPagedListView<TermsRow, TermsAndConditionsListProvider>(
        route: AppRoutes.termsAndConditions,
        title: 'Terms & Conditions',
        searchHint: 'Search by title or text...',
        emptyIcon: Icons.gavel_rounded,
        emptyText: 'No Terms & Conditions Found.',
        filteredEmptyText: 'No Terms & Conditions match these filters.',
        canView: (p) => p.canView,
        viewPermission: PermissionCheckRequest(
          PermissionFeature.termsAndConditions,
          PermissionAction.view,
        ),
        pickers: const {},
        filters: _filters,
        actions: (p) => [
          if (p.canViewAllHistory)
            ActionButton(
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View All History',
              onPressed: () => showAllErpHistory(
                context,
                endpoint: ApiEndpoints.termsHistory,
                model: 'TermsandConditions',
              ),
            ),
          if (p.canCreate)
            ActionButton(
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Terms & Conditions',
              onPressed: _create,
            ),
        ],
        card: _card,
      );

  List<Widget> _filters(
    TermsAndConditionsListProvider provider,
    double width,
  ) => [
    ErpChoiceField(
      label: 'Status',
      hint: 'All Statuses',
      icon: Icons.flag_outlined,
      isDense: true,
      width: width,
      choices: TermsAndConditionsListProvider.activeChoices,
      value: provider.filter(TermsAndConditionsListProvider.activeFilter),
      onChanged: (v) =>
          provider.setFilter(TermsAndConditionsListProvider.activeFilter, v),
    ),
  ];

  Widget _card(TermsAndConditionsListProvider provider, TermsRow row) =>
      ErpCard(
        title: row.title,
        onTap: () => _open(row.id),
        status: termsStatus(row.isActive),
        details: [
          if (row.companyName.isNotEmpty)
            CardDetail('Company', row.companyName),
        ],
        footer: row.createdAt == null
            ? null
            : 'Created ${erpDateTime(row.createdAt)}',
        actions: [
          if (provider.canViewHistory)
            (
              icon: Icons.history_rounded,
              label: 'View History',
              onTap: () => _history(row),
            ),
          if (provider.canDelete)
            (
              icon: Icons.delete_outline_rounded,
              label: 'Delete',
              onTap: () => _delete(row),
            ),
        ],
      );
}
