import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/terms_and_conditions_models.dart';
import '../../providers/procurementManagementProviders/terms_and_conditions_details_provider.dart';
import '../../repositories/procurementManagementRepositories/terms_and_conditions_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/rich_text/rich_text_view.dart';
import 'modals/terms_and_conditions_modals.dart';
import 'utils/terms_and_conditions_widgets.dart';

/// One terms and conditions template: its text, the suppliers it is meant for
/// and who wrote it.
class TermsAndConditionsDetailsScreen extends StatelessWidget {
  final String id;

  /// Whose suppliers the edit form offers; the record says so itself, so this
  /// is only a hint from the page that led here.
  final String? companyId;

  const TermsAndConditionsDetailsScreen({
    super.key,
    required this.id,
    this.companyId,
  });

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => TermsAndConditionsDetailsProvider(
      repository: context.read<TermsAndConditionsRepository>(),
      id: id,
    ),
    child: _DetailsPage(companyId: companyId),
  );
}

class _DetailsPage extends StatefulWidget {
  final String? companyId;

  const _DetailsPage({this.companyId});

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage> {
  late final TermsAndConditionsDetailsProvider _provider = context
      .read<TermsAndConditionsDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _edit(TermsRecord record) => showErpSheet<void>(
    context,
    TermsFormModal(
      repository: _provider.repository,
      // The record names its company; the opener's is only a fallback.
      companyId: record.companyId.isEmpty
          ? widget.companyId ?? ''
          : record.companyId,
      record: record,
      onSave: _provider.update,
    ),
  );

  Future<void> _delete(TermsRecord record) async {
    final confirmed = await confirmErpDelete(
      context,
      title: 'Delete Terms & Conditions',
      subtitle:
          'Delete "${record.title}"? Orders already made keep their text.',
    );
    if (!confirmed || !mounted) return;
    if (await _provider.delete()) _back();
  }

  void _history(TermsRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.termsHistoryById(record.id),
    title: 'Terms & Conditions History',
    name: record.title,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TermsAndConditionsDetailsProvider>();
    final record = provider.record;

    return ErpRecordPage(
      fallbackTitle: 'Terms & Conditions',
      title: record?.title,
      subtitle: record?.companyName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.termsAndConditions,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      fab: record == null ? null : _fab(provider, record),
      cards: record == null ? const [] : _cards(record),
    );
  }

  Widget? _fab(
    TermsAndConditionsDetailsProvider provider,
    TermsRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    if (provider.canEdit)
      ActionButton(
        icon: Icons.edit_outlined,
        color: AppTheme.primaryColor,
        tooltip: 'Edit Terms & Conditions',
        onPressed: () => _edit(record),
      ),
    if (provider.canDelete)
      ActionButton(
        icon: Icons.delete_outline_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Delete Terms & Conditions',
        onPressed: () => _delete(record),
      ),
  ]);

  List<Widget> _cards(TermsRecord record) {
    final theme = Theme.of(context);
    final status = termsStatus(record.isActive);
    return [
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.gavel_rounded,
        color: AppTheme.secondaryColor,
        title: 'Template Specifications',
        rows: [
          InfoRow(
            icon: Icons.flag_outlined,
            label: 'Status',
            valueWidget: erpChipValue(status.label, status.color),
          ),
          InfoRow(
            icon: Icons.title_rounded,
            label: 'Title',
            value: erpOrDash(record.title),
          ),
          InfoRow(
            icon: Icons.business_outlined,
            label: 'Company',
            value: erpOrDash(record.companyName),
          ),
          InfoRow(
            icon: Icons.person_outline_rounded,
            label: 'Created By',
            value: erpOrDash(record.createdByName),
          ),
          InfoRow(
            icon: Icons.schedule_rounded,
            label: 'Created At',
            value: erpDateTime(record.createdAt),
          ),
          if (record.updatedAt != null || record.updatedByName.isNotEmpty) ...[
            InfoRow(
              icon: Icons.person_outline_rounded,
              label: 'Updated By',
              value: erpOrDash(record.updatedByName),
            ),
            InfoRow(
              icon: Icons.update_rounded,
              label: 'Updated At',
              value: erpDateTime(record.updatedAt),
            ),
          ],
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.description_outlined,
        color: Colors.indigo,
        title: 'Terms & Conditions',
        rows: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: double.infinity,
              child: RichTextView(
                html: record.termsText,
                style: theme.textTheme.bodySmall,
                empty: Text('—', style: theme.textTheme.bodySmall),
              ),
            ),
          ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.storefront_outlined,
        color: Colors.teal,
        title: 'Assigned Suppliers',
        rows: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: double.infinity,
              child: record.suppliers.isEmpty
                  ? Text(
                      'No suppliers assigned',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.textTheme.labelLarge?.color,
                      ),
                    )
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final supplier in record.suppliers)
                          GenericChip(
                            label: supplier.label,
                            color: Colors.teal,
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    ];
  }
}
