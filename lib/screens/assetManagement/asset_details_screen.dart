import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_details_provider.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../utils/string_transformations.dart';
import 'asset_screen.dart';

class AssetDetailsScreen extends StatefulWidget {
  final String assetId;
  final String companyId;

  const AssetDetailsScreen({
    super.key,
    required this.assetId,
    required this.companyId,
  });

  @override
  State<AssetDetailsScreen> createState() => _AssetDetailsScreenState();
}

class _AssetDetailsScreenState extends State<AssetDetailsScreen> {
  final statusChangeSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<AssetDetailsProvider>();
      provider.resetDataAndState(companyId: widget.companyId, assetId: widget.assetId);
      await provider.checkActionPermissions(context: context);
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchAssetDetails(id: widget.assetId);
      if (!mounted) return;
      provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    super.dispose();
    statusChangeSearchController.dispose();
  }

  void _openHistoryTypeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        titlePadding: const EdgeInsets.fromLTRB(24, 12, 8, 0),
        contentPadding: const EdgeInsets.all(16),
        title: Row(
          children: [
            Expanded(child: Text('View History', style: Theme.of(ctx).textTheme.titleSmall)),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        children: [
          _historyDialogOption(ctx, Icons.track_changes_rounded, 'Audit Trail', () => _openAuditHistoryModal(context)),
          _historyDialogOption(ctx, Icons.person_outlined, 'Custodian History', () => _openCustodianHistoryModal(context)),
          _historyDialogOption(ctx, Icons.flag_outlined, 'Status History', () => _openStatusHistoryModal(context)),
          _historyDialogOption(ctx, Icons.assignment_turned_in_outlined, 'Assignment History', () => _openAssignmentHistoryModal(context)),
        ],
      ),
    );
  }

  Widget _historyDialogOption(BuildContext ctx, IconData icon, String label, VoidCallback onTap) {
    return SimpleDialogOption(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
      onPressed: () {
        Navigator.pop(ctx);
        onTap();
      },
      child: Row(
        spacing: 12,
        children: [
          Icon(icon, size: 20),
          Text(label, style: Theme.of(ctx).textTheme.bodyMedium),
        ],
      ),
    );
  }

  void _openAuditHistoryModal(BuildContext context) {
    final provider = context.read<AssetDetailsProvider>();
    provider.fetchHistoryById(id: widget.assetId, force: true);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetDetailsProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => p.fetchHistoryById(id: widget.assetId, force: true),
          title: 'Audit Trail',
          moduleHeaderWidget: _historyHeader(context, p.historyById?.moduleData),
          data: p.historyById,
          status: p.historyByIdStatus,
          error: p.historyByIdError,
        ),
      ),
    );
  }

  void _openCustodianHistoryModal(BuildContext context) {
    final details = context.read<AssetDetailsProvider>().assetDetails;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => _CustodianHistoryModal(
        assetName: details?.name,
        assetCode: details?.assetCode,
        history: details?.assetCustodianHistory ?? [],
      ),
    );
  }

  void _openStatusHistoryModal(BuildContext context) {
    final details = context.read<AssetDetailsProvider>().assetDetails;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => _StatusHistoryModal(
        assetName: details?.name,
        assetCode: details?.assetCode,
        history: details?.assetStatusHistory ?? [],
      ),
    );
  }

  void _openAssignmentHistoryModal(BuildContext context) {
    final details = context.read<AssetDetailsProvider>().assetDetails;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => _AssignmentHistoryModal(
        assetName: details?.name,
        assetCode: details?.assetCode,
        history: details?.assetAssignmentHistory ?? [],
      ),
    );
  }

  Widget _historyHeader(BuildContext context, AssetHistoryByIdData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.assetCode != null)
          GenericChip(
            label: data!.assetCode,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.secondaryColor.toMaterialColor.shade700
                : AppTheme.secondaryColor,
          ),
        Text(
          data?.name ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Future<void> _openUpdateModal(BuildContext context) async {
    final provider = context.read<AssetDetailsProvider>();
    final details = provider.assetDetails;
    if (details == null) return;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AssetFormModal(
        mode: AssetFormMode.edit,
        companyId: widget.companyId,
        fetchUtils: provider.fetchUtilsForModal,
        existingItem: details,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateAsset(widget.assetId, result);
  }

  void _openChangeStatusDialog(BuildContext context, String existingStatus) {
    final provider = context.read<AssetDetailsProvider>();
    final statusMap = provider.assetStatusMap;

    if (statusMap.isEmpty) {
      CustomToast.showToast('Status options not loaded yet. Please wait.', type: ToastType.warning);
      return;
    }

    String? selectedStatusKey = statusMap.entries.firstWhere((e) => e.key.toString() == existingStatus, orElse: () => statusMap.entries.first).key;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change Status'),
        titleTextStyle: Theme.of(context).textTheme.titleSmall,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SearchFilterDropdown(
              isDense: false,
              label: 'Status',
              searchController: statusChangeSearchController,
              selectedValue: statusMap[selectedStatusKey],
              defaultValue: statusMap[selectedStatusKey] ?? statusMap.values.first.toString(),
              values: statusMap.values.map((v) => v.toString()).toList(),
              onChanged: (value) {
                if (value == null) return;
                selectedStatusKey = statusMap.entries
                    .firstWhere(
                      (e) => e.value.toString() == value,
                      orElse: () => statusMap.entries.first,
                    )
                    .key;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (selectedStatusKey != null) {
                provider.changeAssetStatus(widget.assetId, selectedStatusKey!);
              }
            },
            style: ElevatedButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget? _buildFab(BuildContext context, AssetDetailsProvider provider) {
    if (provider.assetDetailsStatus != DataUiStatus.loaded || provider.assetDetails == null) {
      return null;
    }

    final fabActions = <_FabAction>[];

    if (provider.hasAuditViewPermission) {
      fabActions.add(_FabAction(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'View History',
        onPressed: () => _openHistoryTypeDialog(context),
      ));
    }
    if (provider.hasEditPermission) {
      fabActions.add(_FabAction(
        icon: Icons.edit_outlined,
        color: Colors.orangeAccent,
        tooltip: 'Update Asset',
        onPressed: () => _openUpdateModal(context),
      ));
      fabActions.add(_FabAction(
        icon: Icons.flag_outlined,
        color: AppTheme.primaryColor,
        tooltip: 'Change Status',
        onPressed: () {
          _openChangeStatusDialog(context, provider.assetDetails!.status);
        },
      ));
    }

    if (fabActions.isEmpty) return null;

    if (fabActions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: fabActions.first.onPressed,
        tooltip: fabActions.first.tooltip,
        child: Icon(fabActions.first.icon),
      );
    }

    return ExpandableFab(
      distance: fabActions.length == 2 ? 70 : 112,
      children: fabActions
          .map((a) => ActionButton(
                onPressed: a.onPressed,
                icon: a.icon,
                color: a.color,
                tooltip: a.tooltip,
              ))
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetDetailsProvider>();

    return Scaffold(
      floatingActionButton: _buildFab(context, provider),
      body: DefaultTabController(
        length: 1,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
              ),
              title: 'Asset Details',
              subtitle: provider.assetDetails?.name,
              appBarBottomWidget: const PreferredSize(
                preferredSize: Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    TabHeader(title: 'Asset Details', icon: Icons.info_outline_rounded),
                  ],
                ),
              ),
            ),
          ],
          body: const TabBarView(
            children: [_AssetDetailsTab()],
          ),
        ),
      ),
    );
  }
}

class _FabAction {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;
  const _FabAction({required this.icon, required this.color, required this.tooltip, required this.onPressed});
}

// ── Asset Details Tab ─────────────────────────────────────────────────────────

class _AssetDetailsTab extends StatelessWidget {
  const _AssetDetailsTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetDetailsProvider>();

    return RefreshIndicator(
      onRefresh: () => provider.fetchAssetDetails(id: provider.assetId ?? '', force: true),
      child: _buildBody(context, provider),
    );
  }

  Widget _buildBody(BuildContext context, AssetDetailsProvider provider) {
    final details = provider.assetDetails;

    return CustomScrollView(
      slivers: [
        SliverList.list(
          children: [
            if (provider.assetDetailsStatus == DataUiStatus.initial ||
                provider.assetDetailsStatus == DataUiStatus.loading) ...[
              const SkeletonLoaderCard(height: 220),
              const SkeletonLoaderCard(height: 120),
              const SkeletonLoaderCard(height: 160),
              const SkeletonLoaderCard(height: 200),
            ] else if (provider.assetDetailsStatus == DataUiStatus.error) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    provider.assetDetailsError ?? 'Failed to load asset details',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ] else if (details == null) ...[
              const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No details available'))),
            ] else ...[
              _buildIdentitySection(context, details),
              _buildSpecificationSection(context, details),
              _buildAssignmentSection(context, details),
              _buildDepreciationSection(context, details),
              const SizedBox(height: 88),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildSection(BuildContext context, String title, List<_DetailRow> rows) {
    // if (rows.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8,),

            for (int i = 0; i < rows.length; i++) ...[
              _buildDetailRow(context, rows[i]),
              if (i < rows.length - 1)
                const Divider(height: 1,),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, _DetailRow row) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              row.label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.65),
                  ),
            ),
          ),
          Expanded(
            flex: 4,
            child: row.statusKey != null
              ? Align(
                alignment: Alignment.centerLeft,
                child: _StatusChip(display: row.value ?? row.statusKey!, statusKey: row.statusKey!)
              )
              : Text(
                row.value?.isNotEmpty == true ? row.value! : '—',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
              ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentitySection(BuildContext context, AssetDetailModel d) {
    return _buildSection(context, 'Identity', [
      _DetailRow('Asset Code', d.assetCode),
      _DetailRow('Name', d.name),
      _DetailRow('Company', d.companyName),
      _DetailRow('Category', d.categoryName),
      _DetailRow('Sub Category', d.subCategoryName),
      _DetailRow('Status', d.statusDisplay.isNotEmpty ? d.statusDisplay : d.status.capitalize(), statusKey: d.status),
    ]);
  }

  Widget _buildSpecificationSection(BuildContext context, AssetDetailModel detail) {
    final rows = <_DetailRow>[];

    for (final entry in detail.fieldRequirements.entries) {
      if (entry.value.toLowerCase() == 'hidden') continue;
      final fieldReqTitle = fieldKeyAliases.entries.where((e) => e.value == entry.key).firstOrNull?.key.capitalizeEach();
      final value = _resolveFieldValue(detail, entry.key);
      rows.add(_DetailRow(fieldReqTitle ?? entry.key, value ?? '—'));
    }

    // if (rows.isEmpty) return const SizedBox.shrink();
    return _buildSection(context, 'Specification', rows);
  }

  Widget _buildAssignmentSection(BuildContext context, AssetDetailModel d) {
    return _buildSection(context, 'Assignment & Audit', [
      _DetailRow('Current Location', d.currentLocationName),
      _DetailRow('Project', d.projectName),
      _DetailRow('Custodian', d.custodianName),
    ]);
  }

  Widget _buildDepreciationSection(BuildContext context, AssetDetailModel d) {
    final dep = d.assetDepreciation;
    return _buildSection(context, 'Depreciation Information', [
      _DetailRow('Depreciation Method', dep.depreciationMethod.isNotEmpty ? dep.depreciationMethod : null),
      _DetailRow('Useful Life (months)', dep.usefulLifeMonths > 0 ? dep.usefulLifeMonths.toString() : null),
      _DetailRow('Residual Percent (%)', dep.residualPercent.toString()),
      const _DetailRow('Depreciation Rate (%)', null),
      _DetailRow('Convention', dep.convention.isNotEmpty ? dep.convention : null),
    ]);
  }

  String? _resolveFieldValue(AssetDetailModel detail, String fieldReqKey) {
    return switch (fieldReqKey) {
      'brand' => detail.brand,
      'model' => detail.model,
      'serial_no' => detail.serialNumber,
      'year_of_manufacture' => detail.yearOfManufacture.toString(),
      'chassis_no' => detail.chassisNumber,
      'engine_no' => detail.engineNumber,
      'registration_no' => detail.registrationNumber,
      'registration_expiry' => detail.registrationExpiryDate,
      'address' => detail.address,
      'land_area' => detail.landArea != null && detail.landAreaUnitDisplay != null
          ? '${detail.landArea} ${detail.landAreaUnitDisplay}'
          : detail.landArea,
      'land_area_unit' => detail.landAreaUnitDisplay,
      'gps_coordinates' => detail.gpsCoordinates,
      'ip_address' => detail.ipAddress,
      'mac_address' => detail.macAddress,
      'hostname' => detail.hostName,
      'os_version' => detail.osVersion,
      'capacity' => detail.capacity != null && detail.capacityUnit != null
          ? '${detail.capacity} ${detail.capacityUnit}'
          : detail.capacity,
      'capacity_unit' => detail.capacityUnit,
      'purchase_date' => detail.purchaseDate != null ? DateFormat('yyyy-MM-dd').format(detail.purchaseDate!) : null,
      'purchase_cost' => detail.purchaseCost?.toStringAsFixed(2),
      'warranty_end_date' => detail.warrantyEndDate != null ? DateFormat('yyyy-MM-dd').format(detail.warrantyEndDate!) : null,
      'insurance_policy_no' => detail.insurancePolicyNumber,
      'insurance_expiry' => detail.insuranceExpiryDate,
      'insured_value' => detail.insuredValue,
      'requires_fuel_log' => detail.requiresFuelLog == null ? null : (detail.requiresFuelLog! ? 'Yes' : 'No'),
      'requires_meter_log' => detail.requiresMeterLog == null ? null : (detail.requiresMeterLog! ? 'Yes' : 'No'),
      'requires_work_log' => detail.requiresWorkLog == null ? null : (detail.requiresWorkLog! ? 'Yes' : 'No'),
      _ => null,
    };
  }
}

class _DetailRow {
  final String label;
  final String? value;
  final String? statusKey;
  const _DetailRow(this.label, this.value, {this.statusKey});
}

// ── Custodian History Modal ───────────────────────────────────────────────────

class _CustodianHistoryModal extends StatelessWidget {
  final String? assetName;
  final String? assetCode;
  final List<AssetCustodianHistoryModel> history;
  const _CustodianHistoryModal({this.assetName, this.assetCode, required this.history});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _HistoryModalHeader(title: 'Custodian History', assetName: assetName, assetCode: assetCode),
            const Divider(height: 16),
            if (history.isEmpty)...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No custodian history available')),
              ),
            ]
            else...[
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: history.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final item = history[i];
                    final info = item.custodianInformation;
                    final from = item.assignedFrom != null ? DateFormat('dd MMM yyyy').format(item.assignedFrom!) : 'N/A';
                    final to = item.assignedTo != null ? DateFormat('dd MMM yyyy').format(item.assignedTo!) : 'N/A';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            "${info.employeeFullName} (${info.employeeId})",
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                          ),

                          if (info.designationTitle != null)...[
                            Text(
                              info.designationTitle!,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],

                          if (info.designationTitle == null)...[
                            Text(
                              info.designationTitle!,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],

                          const SizedBox(height: 2),
                          TitleValueText(
                            title: 'Assigned:',
                            value: "$from -→ $to",
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Status History Modal ──────────────────────────────────────────────────────

class _StatusHistoryModal extends StatelessWidget {
  final String? assetName;
  final String? assetCode;
  final List<AssetStatusHistoryModel> history;
  const _StatusHistoryModal({this.assetName, this.assetCode, required this.history});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _HistoryModalHeader(title: 'Status History', assetName: assetName, assetCode: assetCode),
            const Divider(height: 16),
            if (history.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No status history available')),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: history.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final item = history[i];
                    final date = item.createdAt != null ? DateFormat('dd MMM yyyy, hh:mm:ss a').format(item.createdAt!) : '—';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        spacing: 12,
                        children: [
                          _StatusChip(
                            display: item.currentStatus.capitalize(),
                            statusKey: item.currentStatus,
                          ),
                          Text(
                            date,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Assignment History Modal ──────────────────────────────────────────────────

class _AssignmentHistoryModal extends StatelessWidget {
  final String? assetName;
  final String? assetCode;
  final List<AssetAssignmentHistoryModel> history;
  const _AssignmentHistoryModal({this.assetName, this.assetCode, required this.history});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _HistoryModalHeader(title: 'Assignment History', assetName: assetName, assetCode: assetCode),
            const Divider(height: 16),
            if (history.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No assignment history available')),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: history.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final item = history[i];
                    final from = DateFormat('yyyy-MM-dd').format(item.assignedFrom);
                    final to = item.assignedTo != null ? DateFormat('yyyy-MM-dd').format(item.assignedTo!) : 'Present';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          _AssignmentRow('Assigned', "$from -→ $to"),
                          if (item.location != null)
                            _AssignmentRow('Location', item.location!),
                          if (item.project != null)
                            _AssignmentRow('Project', item.project!),
                          if (item.operator != null)
                            _AssignmentRow('Operator', item.operator!.isNotEmpty ? item.operator! : '—'),
                          if (item.status != null)
                            _AssignmentRow('Status', item.status!.isNotEmpty ? item.status!.capitalize() : '—'),
                          if (item.condition != null)
                            _AssignmentRow('Condition', item.condition!.isNotEmpty ? item.condition! : '—'),
                          if (item.notes != null)
                            _AssignmentRow('Notes', item.notes!.isNotEmpty ? item.notes! : '—'),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AssignmentRow extends StatelessWidget {
  final String label;
  final String value;
  const _AssignmentRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(
          flex: 1,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
            )
          ),
        ),
      ],
    );
  }
}

class _HistoryModalHeader extends StatelessWidget {
  final String title;
  final String? assetName;
  final String? assetCode;
  const _HistoryModalHeader({required this.title, this.assetName, this.assetCode});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold
                ),
              )
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),

        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (assetCode != null)...[
              GenericChip(
                label: assetCode!,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.secondaryColor.toMaterialColor.shade700
                    : AppTheme.secondaryColor,
              ),
            ],

            if (assetName != null)...[
              Text(
                assetName!,
                style: Theme.of(context).textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),

      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String display;
  final String statusKey;
  const _StatusChip({required this.display, required this.statusKey});

  @override
  Widget build(BuildContext context) {
    return SolidColorChip(
      label: display,
      color: ColorResolver.assetStatusColor(statusKey),
    );
  }
}
