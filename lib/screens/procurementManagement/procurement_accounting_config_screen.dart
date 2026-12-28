import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/procurement_accounting_config_models.dart';
import '../../models/utils_company_model.dart';
import '../../providers/procurementManagementProviders/procurement_accounting_config_provider.dart';
import '../../repositories/procurementManagementRepositories/procurement_accounting_config_repository.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/procurement_accounting_config_modals.dart';

/// The accounts and journals procurement posts to, and the price tolerance of
/// the bill match: one configuration per company.
class ProcurementAccountingConfigScreen extends StatelessWidget {
  const ProcurementAccountingConfigScreen({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => ProcurementAccountingConfigProvider(
      context.read<ProcurementAccountingConfigRepository>(),
    ),
    child: const _ConfigPage(),
  );
}

class _ConfigPage extends StatefulWidget {
  const _ConfigPage();

  @override
  State<_ConfigPage> createState() => _ConfigPageState();
}

class _ConfigPageState extends State<_ConfigPage> {
  late final ProcurementAccountingConfigProvider _provider = context
      .read<ProcurementAccountingConfigProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.loadUtils();
  }

  void _openForm() => showErpSheet<void>(
    context,
    ProcurementAccountingConfigFormModal(
      options: _provider.options,
      record: _provider.record,
      onSave: _provider.saveConfig,
    ),
  );

  void _history(AccountingConfigRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.procurementConfigHistoryById(record.id),
    title: 'Procurement Accounting Config History',
    name: record.companyName,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProcurementAccountingConfigProvider>();
    final ready = provider.utilsStatus == DataUiStatus.loaded;
    final record = provider.record;

    return AppShell(
      currentRoute: AppRoutes.procurementAccountingConfig,
      endDrawer: _filters(),
      floatingActionButton: !ready
          ? null
          : erpFab([
              if (provider.canViewAllHistory)
                ActionButton(
                  icon: Icons.history_rounded,
                  color: AppTheme.secondaryColor,
                  tooltip: 'Feature Audit History',
                  onPressed: () => showAllErpHistory(
                    context,
                    endpoint: ApiEndpoints.procurementConfigHistory,
                    model: 'Procurement Accounting Config',
                  ),
                ),
              if (provider.canViewHistory && record != null)
                ActionButton(
                  icon: Icons.manage_search_rounded,
                  color: AppTheme.secondaryColor,
                  tooltip: 'Audit History',
                  onPressed: () => _history(record),
                ),
              if (provider.canSave &&
                  (record != null ||
                      provider.configStatus == DataUiStatus.empty))
                ActionButton(
                  icon: record == null
                      ? Icons.add_rounded
                      : Icons.edit_outlined,
                  color: AppTheme.primaryColor,
                  tooltip: record == null
                      ? 'Initialize Configuration'
                      : 'Edit Configuration',
                  onPressed: _openForm,
                ),
            ]),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Procurement Accounting Config',
                subtitle: provider.company?.companyName,
                actions: [
                  if (provider.canView)
                    IconButton(
                      tooltip: 'Filters',
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.filter_alt_rounded),
                    ),
                ],
              ),
              ..._body(provider),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(ProcurementAccountingConfigProvider provider) {
    const skeleton = SliverFillRemaining(
      child: GenericSkeletonLoader(itemCount: 4, itemHeight: 120),
    );
    bool waiting(DataUiStatus status) =>
        status == DataUiStatus.initial || status == DataUiStatus.loading;

    if (waiting(provider.permissionStatus)) return const [skeleton];
    if (!provider.canView) {
      return [
        erpCentredSliver(
          NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              ProcurementAccountingConfigProvider.feature,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (waiting(provider.utilsStatus)) return const [skeleton];
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        erpCentredSliver(
          ErpMessage(
            icon: Icons.error_outline_rounded,
            text: provider.utilsError!,
            onRetry: _load,
          ),
        ),
      ];
    }
    final record = provider.record;
    return switch (provider.configStatus) {
      DataUiStatus.error => [
        erpCentredSliver(
          ErpMessage(
            icon: Icons.error_outline_rounded,
            text: provider.configError ?? 'Something went wrong.',
            onRetry: provider.loadConfig,
          ),
        ),
      ],
      DataUiStatus.empty => [
        if (provider.noAccountingConfig)
          erpCardsSliver([_noAccountingNotice()]),
        erpCentredSliver(
          ErpMessage(
            icon: Icons.settings_suggest_outlined,
            text:
                'This company has no procurement accounting configuration '
                'yet.',
            actionLabel: provider.canSave ? 'Initialize Configuration' : null,
            actionIcon: Icons.add_rounded,
            onAction: provider.canSave ? _openForm : null,
          ),
        ),
      ],
      _ when record == null => const [skeleton],
      _ => [erpCardsSliver(_cards(provider, record))],
    };
  }

  Widget _filters() => LayoutBuilder(
    builder: (context, constraints) {
      final double width = constraints.maxWidth > 600
          ? 300
          : constraints.maxWidth;
      return Consumer<ProcurementAccountingConfigProvider>(
        builder: (context, provider, _) => FeatureFilterDrawer(
          width: width,
          maxHeight: constraints.maxHeight,
          utilsStatus: provider.utilsStatus,
          utilsError: provider.utilsError,
          onReset: null,
          children: [
            CompanyFilterDropdown<UtilsCompanyModel>(
              isDense: true,
              width: width,
              defaultValue: 'Select company',
              items: provider.choices.companies,
              displayText: (c) => c.companyName,
              idOf: (c) => c.id,
              selectedId: provider.companyId,
              filterLocally: true,
              onChanged: (id) => provider.selectCompany(id as String?),
            ),
          ],
        ),
      );
    },
  );

  // ── Cards ─────────────────────────────────────────────────────────────────

  List<Widget> _cards(
    ProcurementAccountingConfigProvider provider,
    AccountingConfigRecord record,
  ) {
    String value(String key) => erpOrDash(record.picks[key]?.label);
    InfoRow account(String key, String label) => InfoRow(
      icon: Icons.account_balance_outlined,
      label: label,
      value: value(key),
    );
    InfoRow journal(String key, String label) => InfoRow(
      icon: Icons.menu_book_outlined,
      label: label,
      value: value(key),
    );

    final tolerance = double.tryParse(record.priceTolerance ?? '');
    return [
      if (provider.noAccountingConfig) _noAccountingNotice(),
      ?_subledgerNotice(record),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.settings_suggest_outlined,
        color: AppTheme.secondaryColor,
        title: 'Configuration',
        rows: [
          InfoRow(
            icon: Icons.flag_outlined,
            label: 'Status',
            valueWidget: erpChipValue('Configured', Colors.green),
          ),
          InfoRow(
            icon: Icons.business_outlined,
            label: 'Company',
            value: erpOrDash(record.companyName),
          ),
          InfoRow(
            icon: Icons.update_rounded,
            label: 'Last Updated',
            value: erpDateTime(record.updatedAt ?? record.createdAt),
          ),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.receipt_long_outlined,
        color: AppTheme.primaryColor,
        title: 'AP & Purchase Accounts',
        rows: [
          account('default_ap_account', 'GR-IR Clearing'),
          account('grni_ap_account', 'Accounts Payable'),
          account('rejected_goods_loss_account', 'Rejected Goods Loss'),
          account('purchase_price_variance_account', 'Price Variance'),
          account('landed_cost_clearing_account', 'Landed Cost Clearing'),
          account('employee_purchase_account', 'Employee Purchase'),
          account('other_po_charges_account', 'PO Charges (not in cost)'),
          account('purchase_returns_account', 'Purchase Returns'),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.percent_rounded,
        color: Colors.indigo,
        title: 'Tax & VAT Accounts',
        rows: [
          account('input_vat_account', 'Input VAT'),
          account('ait_payable_account', 'AIT Payable'),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.menu_book_outlined,
        color: Colors.teal,
        title: 'Journals',
        rows: [
          journal('default_grn_journal', 'GRN Journal'),
          journal('debit_note_journal', 'Debit Note Journal'),
          journal('vendor_bill_journal', 'Vendor Bill Journal'),
        ],
      ),
      InfoCardDetailed(
        margin: erpCardMargin,
        icon: Icons.shield_outlined,
        color: Colors.orange,
        title: 'Controls & Tolerances',
        rows: [
          InfoRow(
            icon: Icons.compare_arrows_rounded,
            label: 'Price Tolerance',
            value: tolerance == null
                ? '—'
                : '${tolerance.toStringAsFixed(3)} %',
          ),
        ],
      ),
    ];
  }

  /// A paragraph in a card, for what the page has to warn about.
  Widget _notice({
    required IconData icon,
    required Color color,
    required String title,
    required String text,
    Widget? action,
  }) {
    final theme = Theme.of(context);
    return InfoCardDetailed(
      margin: erpCardMargin,
      icon: icon,
      color: color,
      title: title,
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(text, style: theme.textTheme.bodySmall),
                ?action,
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _noAccountingNotice() => _notice(
    icon: Icons.warning_amber_rounded,
    color: Colors.orange,
    title: 'No Accounting Configuration Found',
    text:
        'This company has no base Accounting Configuration yet, so accounts '
        'cannot be mapped. Configure it under Accounting Configuration before '
        'saving procurement accounting settings.',
    action: TextButton.icon(
      onPressed: () =>
          AppNavigation.switchTo(AppRoutes.accountingConfiguration),
      icon: const Icon(Icons.open_in_new_rounded),
      label: const Text('Open Accounting Configuration'),
    ),
  );

  Widget? _subledgerNotice(AccountingConfigRecord record) {
    final ready = record.employeeSubledgerReady;
    if (ready == null) return null;
    if (ready) {
      final strictness = record.employeeSubledgerStrictness;
      return _notice(
        icon: Icons.check_circle_outline_rounded,
        color: Colors.green,
        title: 'Employee Sub-ledger',
        text:
            'EMPLOYEE sub-ledger policy active on the Employee Purchase '
            'Account${strictness == null ? '' : ' (${strictness.toLowerCase()})'}'
            ': employee-settled purchases can post.',
      );
    }
    return _notice(
      icon: Icons.error_outline_rounded,
      color: AppTheme.dangerColor,
      title: 'Employee Sub-ledger',
      text:
          'The selected Employee Purchase Account has no active EMPLOYEE '
          'sub-ledger policy, so employee-settled receipts cannot be '
          'approved. Add one under Accounting Configuration, Sub-ledger '
          'Policies (allow Employee, strictness Required).',
    );
  }
}
