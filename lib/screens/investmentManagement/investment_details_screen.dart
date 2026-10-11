import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/investmentManagement/investment_models.dart';
import '../../models/permission_models.dart';
import '../../providers/investmentManagementProviders/investment_details_provider_base.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import '../leaveManagement/utils/employee_leave_document_tile.dart';
import 'modals/investment_form_modal.dart';
import 'utils/investment_widgets.dart';

/// Asks before submitting the declaration for approval. True when confirmed.
Future<bool> confirmInvestmentSubmit(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.send_rounded,
      primaryColor: Colors.teal,
      title: 'Submit Investment Declaration',
      subtitle:
          'Submit this investment declaration for approval? You will not be able to edit it afterwards.',
      isIrreversible: true,
      confirmLabel: 'Submit',
      confirmIcon: Icons.send_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

/// Asks before cancelling the declaration. True when confirmed.
Future<bool> confirmInvestmentCancel(
  BuildContext context,
  InvestmentDetailModel details,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.cancel_outlined,
      primaryColor: AppTheme.dangerColor,
      title: 'Cancel Investment Declaration',
      subtitle: 'Are you sure you want to cancel this investment declaration?',
      content: Text(
        '${details.typeLabel} — ${formatInvestmentAmount(details.amount)}',
        style: Theme.of(
          dialogContext,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      isIrreversible: true,
      confirmLabel: 'Cancel Declaration',
      confirmIcon: Icons.cancel_outlined,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

/// Details page for one investment declaration, shared by My Investment Requests
/// and Employee Investment Management.
///
/// Update, cancel and submit are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories tab appears
/// once the declaration has been submitted and the backend returns approval
/// layers; the viewer only watches it, so no approve / reject / override is
/// offered.
///
/// Each feature supplies its own [provider] and [refreshList] (the list
/// provider's `refreshAfterChange`, which has to be handed in because the two
/// providers share no state), and may add [extraFabActions] (audit history). The
/// host rebuilds this when its provider notifies (it watches the provider).
class InvestmentDetailsScreen extends StatefulWidget {
  final InvestmentDetailsProviderBase provider;
  final int investmentId;
  final Future<void> Function() refreshList;

  /// Whether the edit form says whose declaration it is (the HR feature).
  final bool showEmployeeInForm;
  final List<ActionButton> extraFabActions;

  const InvestmentDetailsScreen({
    super.key,
    required this.provider,
    required this.investmentId,
    required this.refreshList,
    this.showEmployeeInForm = false,
    this.extraFabActions = const [],
  });

  @override
  State<InvestmentDetailsScreen> createState() =>
      _InvestmentDetailsScreenState();
}

class _InvestmentDetailsScreenState extends State<InvestmentDetailsScreen> {
  InvestmentDetailsProviderBase get _provider => widget.provider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !_provider.hasViewPermission) return;
    await _provider.fetchDetails(widget.investmentId, force: true);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  Future<void> _openEditModal(InvestmentDetailModel details) async {
    final types = await _provider.loadInvestmentTypes();
    if (types == null || !mounted) return;
    final result = await showModalBottomSheet<InvestmentFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => InvestmentFormModal.edit(
        investmentTypes: types,
        initialDetails: details,
        showEmployee: widget.showEmployeeInForm,
      ),
    );
    if (result == null || !mounted) return;
    final success = await _provider.updateInvestment(
      widget.investmentId,
      result,
    );
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmSubmit() async {
    if (!await confirmInvestmentSubmit(context) || !mounted) return;
    final success = await _provider.submitInvestment(widget.investmentId);
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  Future<void> _confirmCancel(InvestmentDetailModel details) async {
    if (!await confirmInvestmentCancel(context, details) || !mounted) return;
    final success = await _provider.cancelInvestment(widget.investmentId);
    if (!mounted || !success) return;
    await widget.refreshList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: _backBar(),
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: _backBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                provider.permissionFeature,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    final signatories = details?.signatoryDetails;
    final hasSignatories = signatories?.layers.isNotEmpty == true;

    return DefaultTabController(
      length: hasSignatories ? 2 : 1,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                onPressed: _goBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: details == null
                  ? 'Investment Details'
                  : 'Investment #${details.id}',
              subtitle: details == null
                  ? null
                  : '${widget.showEmployeeInForm ? '${details.employee.fullName} (${details.employee.employeeId})\n' : ''}'
                    'Fiscal Year: ${details.fiscalYear}  |  Declared: ${formatInvestmentDate(details.declarationDate)}',
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const TabHeader(
                      title: 'Details',
                      icon: Icons.info_outline_rounded,
                    ),
                    if (hasSignatories)
                      const TabHeader(
                        title: 'Signatories',
                        icon: Icons.groups_rounded,
                      ),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _InvestmentDetailsTab(
                provider: provider,
                investmentId: widget.investmentId,
                onEdit: _openEditModal,
                onSubmit: _confirmSubmit,
                onCancel: _confirmCancel,
                extraFabActions: widget.extraFabActions,
              ),
              if (hasSignatories && details != null && signatories != null)
                SignatoryDetailsSection(
                  taskType: SignatoryTaskType.employeeInvestment,
                  taskObjectId: signatories.taskObjectId.isEmpty
                      ? details.id.toString()
                      : signatories.taskObjectId,
                  title: 'Investment Signatories',
                  auditHistoryTitle: 'Signatory Audit History',
                  signatories: signatories.layers,
                  hasApprovePermission: false,
                  hasRejectPermission: false,
                  hasOverridePermission: false,
                  hasAuditViewPermission: false,
                  backend: BackendSource.hrm,
                  // Refetches the details only: re-running the permission check
                  // would flip the page to its spinner and reset the tab.
                  refreshData: () =>
                      provider.fetchDetails(widget.investmentId, force: true),
                ),
            ],
          ),
        ),
      ),
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: _goBack,
      ),
    );
  }
}

class _InvestmentDetailsTab extends StatefulWidget {
  final InvestmentDetailsProviderBase provider;
  final int investmentId;
  final Future<void> Function(InvestmentDetailModel details) onEdit;
  final Future<void> Function() onSubmit;
  final Future<void> Function(InvestmentDetailModel details) onCancel;
  final List<ActionButton> extraFabActions;

  const _InvestmentDetailsTab({
    required this.provider,
    required this.investmentId,
    required this.onEdit,
    required this.onSubmit,
    required this.onCancel,
    required this.extraFabActions,
  });

  @override
  State<_InvestmentDetailsTab> createState() => _InvestmentDetailsTabState();
}

class _InvestmentDetailsTabState extends State<_InvestmentDetailsTab> {
  bool _openingDocument = false;

  InvestmentDetailsProviderBase get _provider => widget.provider;

  Future<void> _openDocument(InvestmentDetailModel details) async {
    final url = details.documentUrl;
    if (url == null) return;
    setState(() => _openingDocument = true);
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: url,
        fileName: details.documentFileName ?? 'investment_document',
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        CustomToast.showToast('Requested Document not found in server', type: ToastType.error);
      }
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingDocument = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    final details = provider.details;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(details),
      body: RefreshIndicator(
        onRefresh: () =>
            provider.fetchDetails(widget.investmentId, force: true),
        child: CustomScrollView(
          slivers: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
              )
            else if (provider.detailsStatus == DataUiStatus.error)
              InvestmentMessageSliver(
                message:
                    provider.detailsError ??
                    'Failed to load investment declaration details',
              )
            else if (details == null)
              const InvestmentMessageSliver(message: 'No details available')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                sliver: SliverList.list(
                  children: [
                    _investmentCard(details),
                    const SizedBox(height: 12),
                    _employeeCard(details),
                    const SizedBox(height: 12),
                    _descriptionCard(context, details),
                    const SizedBox(height: 12),
                    _documentCard(context, details),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _investmentCard(InvestmentDetailModel details) {
    final color = investmentStatusColor(details.status);
    final textTheme = Theme.of(context).textTheme;
    return InfoCardDetailed(
      icon: Icons.trending_up_rounded,
      color: color,
      title: 'Investment Declaration',
      subtitle: details.typeLabel.isEmpty ? null : details.typeLabel,
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: investmentStatusLabel(details.status),
            color: color,
            fontSize: textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Investment Type',
          value: _orDash(details.typeLabel),
        ),
        InfoRow(
          icon: Icons.event_note_rounded,
          label: 'Fiscal Year',
          value: _orDash(details.fiscalYear),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Investment Amount',
          value: formatInvestmentAmount(details.amount),
        ),
        InfoRow(
          icon: Icons.calendar_today_outlined,
          label: 'Investment Date',
          value: formatInvestmentDate(details.investmentDate),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Maturity Date',
          value: formatInvestmentDate(details.maturityDate),
        ),
        if (details.maturityDate != null && _maturityLabel(details) != null)
          InfoRow(
            icon: Icons.hourglass_bottom_rounded,
            label: 'Maturity Status',
            valueWidget: GenericChip(
              label: _maturityLabel(details)!,
              color: details.isMatured == true ? Colors.green : Colors.orange,
              labelStyle: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: details.isMatured == true ? Colors.green : Colors.orange,
              ),
            ),
          ),
        InfoRow(
          icon: Icons.edit_calendar_outlined,
          label: 'Declaration Date',
          value: formatInvestmentDate(details.declarationDate),
        ),
        InfoRow(
          icon: Icons.person_add_alt_1_outlined,
          label: 'Declared By',
          value: details.createdByHr ? 'HR' : 'Employee',
        ),
      ],
    );
  }

  /// "Matured", "12 days to maturity", or null when the response says neither.
  String? _maturityLabel(InvestmentDetailModel details) {
    if (details.isMatured == true) return 'Matured';
    final days = details.daysToMaturity;
    if (days == null) return null;
    return days == 1 ? '1 day to maturity' : '$days days to maturity';
  }

  Widget _employeeCard(InvestmentDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.person_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Employee',
      subtitle: employee.fullName.isEmpty ? null : employee.fullName,
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: _orDash(employee.employeeId),
        ),
        InfoRow(
          icon: Icons.verified_user_outlined,
          label: 'Employee Status',
          value: _orDash(employee.status),
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Department',
          value: _orDash(employee.department),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: _orDash(employee.designation),
        ),
      ],
    );
  }

  Widget _descriptionCard(BuildContext context, InvestmentDetailModel details) {
    final textTheme = Theme.of(context).textTheme;
    final text = details.description;
    final hasText = text != null && text.isNotEmpty;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.teal,
      title: 'Description',
      rows: [
        SizedBox(
          width: double.infinity,
          child: Text(
            hasText ? text : 'No description provided.',
            style: hasText
                ? textTheme.bodySmall
                : textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }

  Widget _documentCard(BuildContext context, InvestmentDetailModel details) {
    final textTheme = Theme.of(context).textTheme;
    final url = details.documentUrl;
    final fileName = details.documentFileName ?? 'Investment document';
    return InfoCardDetailed(
      icon: Icons.attach_file_rounded,
      color: Colors.deepOrange,
      title: 'Supporting Document',
      rows: [
        if (url == null)
          SizedBox(
            width: double.infinity,
            child: Text(
              'No document attached.',
              style: textTheme.labelLarge?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            ),
          )
        else
          EmployeeLeaveDocumentTile(
            fileName: fileName,
            extension: employeeLeaveFileExtension(fileName),
            networkImageUrl: url,
            onView: () => _openDocument(details),
            isOpening: _openingDocument,
          ),
      ],
    );
  }

  Widget? _buildFab(InvestmentDetailModel? details) {
    final provider = _provider;
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      ...widget.extraFabActions,
      if (provider.hasCancelPermission && details.canCancel)
        ActionButton(
          onPressed: () => widget.onCancel(details),
          icon: Icons.cancel_outlined,
          color: AppTheme.dangerColor,
          tooltip: 'Cancel Declaration',
        ),
      if (provider.hasSubmitPermission && details.canSubmit)
        ActionButton(
          onPressed: widget.onSubmit,
          icon: Icons.send_rounded,
          color: Colors.teal,
          tooltip: 'Submit for Approval',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: () => widget.onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Declaration',
        ),
    ];

    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: actions.first.color,
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(distance: 140, children: actions);
  }
}

String _orDash(String value) => value.isEmpty ? '—' : value;
