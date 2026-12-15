import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/assetManagement/asset_maintenance_plan_models.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/assetManagement/asset_work_log_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/providers/assetManagementProviders/asset_details_provider.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/color_utils.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../utils/string_transformations.dart';
import 'asset_screen.dart';
import 'asset_maintenance_plan_screen.dart';
import 'asset_meter_reading_screen.dart';
import 'asset_fuel_log_screen.dart';
import 'asset_work_log_screen.dart';
import '../../utils/date_formats.dart';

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

class _AssetDetailsScreenState extends State<AssetDetailsScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  List<_TabConfig> _tabs = [];

  void _onTabChanged() => setState(() {});

  @override
  void initState() {
    super.initState();
    _tabs = [_detailsTabConfig()];
    _tabController = TabController(length: 1, vsync: this)
      ..addListener(_onTabChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<AssetDetailsProvider>();
      provider.resetDataAndState(companyId: widget.companyId, assetId: widget.assetId);
      await provider.checkActionPermissions(context: context);
      if (!mounted || !provider.hasViewPermission) return;

      await Future.wait([
        provider.fetchAssetDetails(id: widget.assetId),
        if (provider.hasPlanViewPermission) provider.fetchMaintenancePlans(),
      ]);

      if (!mounted) return;
      unawaited(provider.fetchUtils());

      final details = provider.assetDetails;
      if (details != null) {
        final tasks = <Future>[];
        if (provider.hasMeterViewPermission && details.requiresMeterLog == true) {
          tasks.add(provider.fetchMeterReadings());
        }
        if (provider.hasFuelViewPermission && details.requiresFuelLog == true) {
          tasks.add(provider.fetchFuelLogs());
        }
        if (provider.hasWorkViewPermission && details.requiresWorkLog == true) {
          tasks.add(provider.fetchWorkLogs());
        }
        if (tasks.isNotEmpty) await Future.wait(tasks);
      }

      if (!mounted) return;
      _rebuildTabs(context.read<AssetDetailsProvider>());
    });
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  _TabConfig _detailsTabConfig() => _TabConfig(
        id: 'details',
        tab: const TabHeader(title: 'Asset Details', icon: Icons.info_outline_rounded),
        view: _AssetDetailsTab(assetId: widget.assetId, companyId: widget.companyId),
      );

  void _rebuildTabs(AssetDetailsProvider provider) {
    final details = provider.assetDetails;
    final newTabs = <_TabConfig>[_detailsTabConfig()];

    if (details != null) {
      if (provider.hasMeterViewPermission && details.requiresMeterLog == true) {
        newTabs.add(_TabConfig(
          id: 'meter',
          tab: const TabHeader(title: 'Meter Readings', icon: Icons.speed_outlined),
          view: _MeterReadingsTab(assetId: widget.assetId, companyId: widget.companyId),
        ));
      }
      if (provider.hasFuelViewPermission && details.requiresFuelLog == true) {
        newTabs.add(_TabConfig(
          id: 'fuel',
          tab: const TabHeader(title: 'Fuel Logs', icon: Icons.local_gas_station_outlined),
          view: _FuelLogsTab(assetId: widget.assetId, companyId: widget.companyId),
        ));
      }
      if (provider.hasWorkViewPermission && details.requiresWorkLog == true) {
        newTabs.add(_TabConfig(
          id: 'work',
          tab: const TabHeader(title: 'Work Logs', icon: Icons.work_history_outlined),
          view: _WorkLogsTab(assetId: widget.assetId, companyId: widget.companyId),
        ));
      }
    }

    if (provider.hasPlanViewPermission) {
      newTabs.add(_TabConfig(
        id: 'plan',
        tab: const TabHeader(title: 'Maintenance Plans', icon: Icons.build_circle_outlined),
        view: _MaintenancePlansTab(assetId: widget.assetId, companyId: widget.companyId),
      ));
    }

    if (newTabs.length == _tabs.length) {
      setState(() => _tabs = newTabs);
      return;
    }

    final oldIndex = _tabController.index;
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _tabController = TabController(
      length: newTabs.length,
      vsync: this,
      initialIndex: oldIndex.clamp(0, newTabs.length - 1),
    )..addListener(_onTabChanged);
    setState(() => _tabs = newTabs);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            ),
            title: 'Asset Details',
            subtitle: context.watch<AssetDetailsProvider>().assetDetails?.name,
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: _tabs.map((t) => t.tab).toList(),
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: _tabs.map((t) => t.view).toList(),
        ),
      ),
    );
  }
}

class _TabConfig {
  final String id;
  final Widget tab;
  final Widget view;
  const _TabConfig({required this.id, required this.tab, required this.view});
}

class _FabAction {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;
  const _FabAction({required this.icon, required this.color, required this.tooltip, required this.onPressed});
}

// ── Asset Details Tab ─────────────────────────────────────────────────────────

class _AssetDetailsTab extends StatefulWidget {
  final String assetId;
  final String companyId;
  const _AssetDetailsTab({required this.assetId, required this.companyId});

  @override
  State<_AssetDetailsTab> createState() => _AssetDetailsTabState();
}

class _AssetDetailsTabState extends State<_AssetDetailsTab> {
  final statusChangeSearchController = TextEditingController();

  @override
  void dispose() {
    statusChangeSearchController.dispose();
    super.dispose();
  }

  // ── History dialogs ───────────────────────────────────────────────────────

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
              tooltip: 'Close',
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
            SearchableDropdown(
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
        onPressed: () => _openChangeStatusDialog(context, provider.assetDetails!.status),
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
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<AssetDetailsProvider, Object?>(
      (p) => (
        p.assetDetails,
        p.assetStatusMap,
        p.assetDetailsStatus,
        p.hasAuditViewPermission,
        p.hasEditPermission,
        p.assetId,
        p.assetDetailsError,
      ),
    );
    final provider = context.read<AssetDetailsProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(context, provider),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchAssetDetails(id: provider.assetId ?? '', force: true),
        child: _buildBody(context, provider),
      ),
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
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            for (int i = 0; i < rows.length; i++) ...[
              _buildDetailRow(context, rows[i]),
              if (i < rows.length - 1) const Divider(height: 1),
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
                    child: _StatusChip(display: row.value ?? row.statusKey!, statusKey: row.statusKey!),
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
      'year_of_manufacture' => detail.yearOfManufacture?.toString() ?? '—',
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
      'purchase_date' => detail.purchaseDate != null ? dateFormat('yyyy-MM-dd').format(detail.purchaseDate!) : null,
      'purchase_cost' => detail.purchaseCost?.toStringAsFixed(2),
      'warranty_end_date' => detail.warrantyEndDate != null ? dateFormat('yyyy-MM-dd').format(detail.warrantyEndDate!) : null,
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

// ── Meter Readings Tab ────────────────────────────────────────────────────────

class _MeterReadingsTab extends StatefulWidget {
  final String assetId;
  final String companyId;
  const _MeterReadingsTab({required this.assetId, required this.companyId});

  @override
  State<_MeterReadingsTab> createState() => _MeterReadingsTabState();
}

class _MeterReadingsTabState extends State<_MeterReadingsTab> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _debounce;
  String? _lastSearch;

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted || value == _lastSearch) return;
      _lastSearch = value;
      context.read<AssetDetailsProvider>().fetchMeterReadings(search: value.isEmpty ? null : value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    _lastSearch = null;
    setState(() {});
    context.read<AssetDetailsProvider>().fetchMeterReadings();
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMeterReadingModal(
        mode: AssetMeterReadingModalMode.view,
        itemId: id,
        fetchUtils: provider.fetchMeterUtilsForModal,
        fetchById: (pk) => provider.fetchMeterDetailById(pk.toString()),
        canEdit: provider.hasMeterEditPermission,
        meterTypeMap: provider.meterTypes,
        onUpdate: (pk, data) async {
          await provider.updateMeterReading(pk, data);
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    provider.fetchMeterHistoryById(id: id.toString(), force: true);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetDetailsProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => p.fetchMeterHistoryById(id: id.toString(), force: true),
          title: 'Meter Reading History',
          moduleHeaderWidget: _meterHistoryHeader(context, p.meterHistoryById?.moduleData),
          data: p.meterHistoryById,
          status: p.meterHistoryByIdStatus,
          error: p.meterHistoryByIdError,
        ),
      ),
    );
  }

  Widget _meterHistoryHeader(BuildContext context, AssetMeterReadingHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (data?.meterType != null)
              GenericChip(
                label: data!.meterType!,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.secondaryColor.toMaterialColor.shade700
                    : AppTheme.secondaryColor,
              ),
            if (data?.readingValue != null)
              GenericChip(
                label: 'Reading: ${data!.readingValue?.toStringAsFixed(3)}',
                labelStyle: Theme.of(context).textTheme.bodySmall,
                color: Colors.blueGrey,
              ),
          ],
        ),
        Text(
          data?.assetName ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context, AssetMeterReadingListItem item, AssetDetailsProvider provider) {
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Meter Reading',
        subtitle: 'Are you sure you want to delete this meter reading?',
        content: Text(
          '${provider.meterTypes[item.meterType] ?? item.meterType} Reading: ${item.readingValue} for ${item.assetName} (${item.assetCode})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deleteMeterReading(item.id.toString());
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openCreate(BuildContext context) {
    final provider = context.read<AssetDetailsProvider>();
    final assetId = int.tryParse(widget.assetId);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMeterReadingModal(
        mode: AssetMeterReadingModalMode.create,
        initialCompanyId: widget.companyId,
        initialAssetId: assetId,
        fetchUtils: provider.fetchMeterUtilsForModal,
        onCreate: (data) async {
          await provider.createMeterReading(data);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<AssetDetailsProvider, Object?>(
      (p) => (
        p.hasMeterEditPermission,
        p.meterTypes,
        p.meterListStatus,
        p.meterItems,
        p.meterCurrentPage,
        p.meterTotalPages,
        p.hasMeterCreatePermission,
        p.meterPageSize,
        p.meterCanGoPrevious,
        p.meterCanGoNext,
        p.meterListError,
        p.hasMeterDeletePermission,
        p.hasMeterAuditViewPermission,
      ),
    );
    final provider = context.read<AssetDetailsProvider>();
    final isLoading = provider.meterListStatus == DataUiStatus.loading;
    final hasItems = provider.meterItems.isNotEmpty;
    final hasPagination = hasItems && provider.meterCurrentPage != null && provider.meterTotalPages != null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: provider.hasMeterCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
              onPressed: () => _openCreate(context),
              tooltip: 'Create Meter Reading',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      bottomNavigationBar: hasPagination
          ? PaginationNavigationWidget(
              currentPage: provider.meterCurrentPage!,
              totalPages: provider.meterTotalPages!,
              pageSize: provider.meterPageSize,
              onPageSizeChanged: provider.changeMeterPageSize,
              canGoPrevious: provider.meterCanGoPrevious,
              canGoNext: provider.meterCanGoNext,
              onPrevious: provider.goMeterPrevious,
              onNext: provider.goMeterNext,
              onFirst: provider.goMeterFirst,
              onLast: provider.goMeterLast,
              jumpToPage: provider.goMeterToPage,
              isLoading: isLoading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchMeterReadings(),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search meter readings...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: _searchController.text.isNotEmpty
                      ? IconButton(onPressed: _clearSearch, icon: const Icon(Icons.close_rounded))
                      : null,
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
              ),
            ),

            if (isLoading && !hasItems) ...[
              const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 5, itemHeight: 100)),
            ] else if (provider.meterListStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(provider.meterListError ?? 'Failed to load meter readings', textAlign: TextAlign.center))),
              ),
            ] else if (provider.meterListStatus == DataUiStatus.empty) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.speed_outlined, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          _searchController.text.isNotEmpty ? 'No Results Found' : 'No Meter Readings',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _searchController.text.isNotEmpty ? 'Try adjusting your search.' : 'No meter readings recorded for this asset.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        if (_searchController.text.isEmpty && provider.hasMeterCreatePermission) ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openCreate(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Create Meter Reading'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (hasItems) ...[
              SliverList.builder(
                itemCount: provider.meterItems.length,
                itemBuilder: (context, index) {
                  final item = provider.meterItems[index];
                  return AssetMeterReadingListCard(
                    item: item,
                    meterTypeMap: provider.meterTypes,
                    hasDeletePermission: provider.hasMeterDeletePermission,
                    hasAuditViewPermission: provider.hasMeterAuditViewPermission,
                    onTap: () => _openViewModal(context, item.id),
                    onDelete: provider.hasMeterDeletePermission && item.canDelete
                        ? () => _confirmDelete(context, item, provider)
                        : null,
                    onViewHistory: provider.hasMeterAuditViewPermission
                        ? () => _openHistoryModal(context, item.id)
                        : null,
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 88)),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Fuel Logs Tab ─────────────────────────────────────────────────────────────

class _FuelLogsTab extends StatefulWidget {
  final String assetId;
  final String companyId;
  const _FuelLogsTab({required this.assetId, required this.companyId});

  @override
  State<_FuelLogsTab> createState() => _FuelLogsTabState();
}

class _FuelLogsTabState extends State<_FuelLogsTab> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _debounce;
  String? _lastSearch;

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted || value == _lastSearch) return;
      _lastSearch = value;
      context.read<AssetDetailsProvider>().fetchFuelLogs(search: value.isEmpty ? null : value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    _lastSearch = null;
    setState(() {});
    context.read<AssetDetailsProvider>().fetchFuelLogs();
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetFuelLogModal(
        mode: AssetFuelLogModalMode.view,
        itemId: id,
        initialCompanyId: widget.companyId,
        fetchUtils: provider.fetchFuelUtilsForModal,
        fetchById: (pk) => provider.fetchFuelDetailById(pk.toString()),
        canEdit: provider.hasFuelEditPermission,
        fuelTypeMap: provider.fuelTypes,
        fuelUnitMap: provider.fuelUnits,
        onUpdate: (pk, data) async {
          await provider.updateFuelLog(pk, data);
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    provider.fetchFuelHistoryById(id: id.toString(), force: true);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetDetailsProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => p.fetchFuelHistoryById(id: id.toString(), force: true),
          title: 'Fuel Log History',
          moduleHeaderWidget: _fuelHistoryHeader(context, p.fuelHistoryById?.moduleData),
          data: p.fuelHistoryById,
          status: p.fuelHistoryByIdStatus,
          error: p.fuelHistoryByIdError,
        ),
      ),
    );
  }

  Widget _fuelHistoryHeader(BuildContext context, AssetFuelLogHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.fuelType != null)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              GenericChip(label: 'Slip # ${data!.slipNo}', color: Colors.blueGrey),
              GenericChip(
                label: data.fuelType!,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.secondaryColor.toMaterialColor.shade700
                    : AppTheme.secondaryColor,
              ),
            ],
          ),
        Text(
          data?.assetName ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context, AssetFuelLogListItem item, AssetDetailsProvider provider) {
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Fuel Log',
        subtitle: 'Are you sure you want to delete this fuel log?',
        content: Text(
          'Fuel entry (Slip #${item.slipNo}) of value ${item.totalCost} for ${item.assetName} (${item.assetCode})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deleteFuelLog(item.id.toString());
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openCreate(BuildContext context) {
    final provider = context.read<AssetDetailsProvider>();
    final assetId = int.tryParse(widget.assetId);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetFuelLogModal(
        mode: AssetFuelLogModalMode.create,
        initialCompanyId: widget.companyId,
        initialAssetId: assetId,
        fetchUtils: provider.fetchFuelUtilsForModal,
        onCreate: (data) async {
          await provider.createFuelLog(data);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<AssetDetailsProvider, Object?>(
      (p) => (
        p.hasFuelEditPermission,
        p.fuelTypes,
        p.fuelUnits,
        p.fuelListStatus,
        p.fuelItems,
        p.fuelCurrentPage,
        p.fuelTotalPages,
        p.hasFuelCreatePermission,
        p.fuelPageSize,
        p.fuelCanGoPrevious,
        p.fuelCanGoNext,
        p.fuelListError,
        p.hasFuelDeletePermission,
        p.hasFuelAuditViewPermission,
      ),
    );
    final provider = context.read<AssetDetailsProvider>();
    final isLoading = provider.fuelListStatus == DataUiStatus.loading;
    final hasItems = provider.fuelItems.isNotEmpty;
    final hasPagination = hasItems && provider.fuelCurrentPage != null && provider.fuelTotalPages != null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: provider.hasFuelCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
              onPressed: () => _openCreate(context),
              tooltip: 'Create Fuel Log',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      bottomNavigationBar: hasPagination
          ? PaginationNavigationWidget(
              currentPage: provider.fuelCurrentPage!,
              totalPages: provider.fuelTotalPages!,
              pageSize: provider.fuelPageSize,
              onPageSizeChanged: provider.changeFuelPageSize,
              canGoPrevious: provider.fuelCanGoPrevious,
              canGoNext: provider.fuelCanGoNext,
              onPrevious: provider.goFuelPrevious,
              onNext: provider.goFuelNext,
              onFirst: provider.goFuelFirst,
              onLast: provider.goFuelLast,
              jumpToPage: provider.goFuelToPage,
              isLoading: isLoading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchFuelLogs(),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search fuel logs...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: _searchController.text.isNotEmpty
                      ? IconButton(onPressed: _clearSearch, icon: const Icon(Icons.close_rounded))
                      : null,
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
              ),
            ),

            if (isLoading && !hasItems) ...[
              const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 5, itemHeight: 110)),
            ] else if (provider.fuelListStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(provider.fuelListError ?? 'Failed to load fuel logs', textAlign: TextAlign.center))),
              ),
            ] else if (provider.fuelListStatus == DataUiStatus.empty) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.local_gas_station_outlined, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          _searchController.text.isNotEmpty ? 'No Results Found' : 'No Fuel Logs',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _searchController.text.isNotEmpty ? 'Try adjusting your search.' : 'No fuel logs recorded for this asset.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        if (_searchController.text.isEmpty && provider.hasFuelCreatePermission) ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openCreate(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Create Fuel Log'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (hasItems) ...[
              SliverList.builder(
                itemCount: provider.fuelItems.length,
                itemBuilder: (context, index) {
                  final item = provider.fuelItems[index];
                  return AssetFuelLogListCard(
                    item: item,
                    fuelTypeMap: provider.fuelTypes,
                    fuelUnitMap: provider.fuelUnits,
                    hasDeletePermission: provider.hasFuelDeletePermission,
                    hasAuditViewPermission: provider.hasFuelAuditViewPermission,
                    onTap: () => _openViewModal(context, item.id),
                    onDelete: provider.hasFuelDeletePermission && item.canDelete
                        ? () => _confirmDelete(context, item, provider)
                        : null,
                    onViewHistory: provider.hasFuelAuditViewPermission
                        ? () => _openHistoryModal(context, item.id)
                        : null,
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 88)),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Work Logs Tab ─────────────────────────────────────────────────────────────

class _WorkLogsTab extends StatefulWidget {
  final String assetId;
  final String companyId;
  const _WorkLogsTab({required this.assetId, required this.companyId});

  @override
  State<_WorkLogsTab> createState() => _WorkLogsTabState();
}

class _WorkLogsTabState extends State<_WorkLogsTab> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _debounce;
  String? _lastSearch;

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted || value == _lastSearch) return;
      _lastSearch = value;
      context.read<AssetDetailsProvider>().fetchWorkLogs(search: value.isEmpty ? null : value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    _lastSearch = null;
    setState(() {});
    context.read<AssetDetailsProvider>().fetchWorkLogs();
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetWorkLogModal(
        mode: AssetWorkLogModalMode.view,
        itemId: id,
        initialCompanyId: widget.companyId,
        fetchUtils: provider.fetchWorkUtilsForModal,
        fetchById: (pk) => provider.fetchWorkDetailById(pk),
        fetchMeterReadingById: (pk) => provider.fetchWorkRelatedMeterReading(pk),
        fetchFuelLogById: (pk) => provider.fetchWorkRelatedFuelLog(pk),
        canEdit: provider.hasWorkEditPermission,
        onUpdate: (pk, data) async {
          await provider.updateWorkLog(pk, data);
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    provider.fetchWorkHistoryById(id: id.toString(), force: true);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetDetailsProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => p.fetchWorkHistoryById(id: id.toString(), force: true),
          title: 'Work Log History',
          moduleHeaderWidget: _workHistoryHeader(context, p.workHistoryById?.moduleData),
          data: p.workHistoryById,
          status: p.workHistoryByIdStatus,
          error: p.workHistoryByIdError,
        ),
      ),
    );
  }

  Widget _workHistoryHeader(BuildContext context, AssetWorkLogHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.workDate != null)
          GenericChip(
            label: data!.workDate!,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.secondaryColor.toMaterialColor.shade700
                : AppTheme.secondaryColor,
          ),
        Text(
          data?.assetName ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context, AssetWorkLogListItem item, AssetDetailsProvider provider) {
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Work Log',
        subtitle: 'Are you sure you want to delete this work log?',
        content: Text(
          'Work log on ${DateFormat('dd MMM yyyy').format(item.workDate)} for ${item.assetName} (${item.assetCode})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deleteWorkLog(item.id.toString());
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openCreate(BuildContext context) {
    final provider = context.read<AssetDetailsProvider>();
    final assetId = int.tryParse(widget.assetId);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetWorkLogModal(
        mode: AssetWorkLogModalMode.create,
        initialCompanyId: widget.companyId,
        initialAssetId: assetId,
        fetchUtils: provider.fetchWorkUtilsForModal,
        onCreate: (data) async {
          await provider.createWorkLog(data);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<AssetDetailsProvider, Object?>(
      (p) => (
        p.hasWorkEditPermission,
        p.workListStatus,
        p.workItems,
        p.workCurrentPage,
        p.workTotalPages,
        p.hasWorkCreatePermission,
        p.workPageSize,
        p.workCanGoPrevious,
        p.workCanGoNext,
        p.workListError,
        p.hasWorkDeletePermission,
        p.hasWorkAuditViewPermission,
      ),
    );
    final provider = context.read<AssetDetailsProvider>();
    final isLoading = provider.workListStatus == DataUiStatus.loading;
    final hasItems = provider.workItems.isNotEmpty;
    final hasPagination = hasItems && provider.workCurrentPage != null && provider.workTotalPages != null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: provider.hasWorkCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
              onPressed: () => _openCreate(context),
              tooltip: 'Create Work Log',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      bottomNavigationBar: hasPagination
          ? PaginationNavigationWidget(
              currentPage: provider.workCurrentPage!,
              totalPages: provider.workTotalPages!,
              pageSize: provider.workPageSize,
              onPageSizeChanged: provider.changeWorkPageSize,
              canGoPrevious: provider.workCanGoPrevious,
              canGoNext: provider.workCanGoNext,
              onPrevious: provider.goWorkPrevious,
              onNext: provider.goWorkNext,
              onFirst: provider.goWorkFirst,
              onLast: provider.goWorkLast,
              jumpToPage: provider.goWorkToPage,
              isLoading: isLoading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchWorkLogs(),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search work logs...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: _searchController.text.isNotEmpty
                      ? IconButton(onPressed: _clearSearch, icon: const Icon(Icons.close_rounded))
                      : null,
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
              ),
            ),

            if (isLoading && !hasItems) ...[
              const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 5, itemHeight: 110)),
            ] else if (provider.workListStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(provider.workListError ?? 'Failed to load work logs', textAlign: TextAlign.center))),
              ),
            ] else if (provider.workListStatus == DataUiStatus.empty) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.work_history_outlined, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          _searchController.text.isNotEmpty ? 'No Results Found' : 'No Work Logs',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _searchController.text.isNotEmpty ? 'Try adjusting your search.' : 'No work logs recorded for this asset.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        if (_searchController.text.isEmpty && provider.hasWorkCreatePermission) ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openCreate(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Create Work Log'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (hasItems) ...[
              SliverList.builder(
                itemCount: provider.workItems.length,
                itemBuilder: (context, index) {
                  final item = provider.workItems[index];
                  return AssetWorkLogListCard(
                    item: item,
                    hasDeletePermission: provider.hasWorkDeletePermission,
                    hasAuditViewPermission: provider.hasWorkAuditViewPermission,
                    onTap: () => _openViewModal(context, item.id),
                    onDelete: provider.hasWorkDeletePermission
                        ? () => _confirmDelete(context, item, provider)
                        : null,
                    onViewHistory: provider.hasWorkAuditViewPermission
                        ? () => _openHistoryModal(context, item.id)
                        : null,
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 88)),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Maintenance Plans Tab ─────────────────────────────────────────────────────

class _MaintenancePlansTab extends StatefulWidget {
  final String assetId;
  final String companyId;
  const _MaintenancePlansTab({required this.assetId, required this.companyId});

  @override
  State<_MaintenancePlansTab> createState() => _MaintenancePlansTabState();
}

class _MaintenancePlansTabState extends State<_MaintenancePlansTab> {
  final _searchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _debounce;
  String? _lastSearch;

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted || value == _lastSearch) return;
      _lastSearch = value;
      context.read<AssetDetailsProvider>().fetchMaintenancePlans(search: value.isEmpty ? null : value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    _lastSearch = null;
    setState(() {});
    context.read<AssetDetailsProvider>().fetchMaintenancePlans();
  }

  void _openViewModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMaintenancePlanModal(
        mode: AssetMaintenancePlanModalMode.view,
        itemId: id,
        initialCompanyId: widget.companyId,
        fetchUtils: provider.fetchPlanUtilsForModal,
        fetchById: (pk) => provider.fetchPlanDetailById(pk),
        canEdit: provider.hasPlanEditPermission,
        onUpdate: (pk, data) async {
          await provider.updateMaintenancePlan(pk, data);
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, int id) {
    final provider = context.read<AssetDetailsProvider>();
    provider.fetchPlanHistoryById(id: id.toString(), force: true);
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AssetDetailsProvider>(
        builder: (context, p, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => p.fetchPlanHistoryById(id: id.toString(), force: true),
          title: 'Maintenance Plan History',
          moduleHeaderWidget: _planHistoryHeader(context, p.planHistoryById?.moduleData),
          data: p.planHistoryById,
          status: p.planHistoryByIdStatus,
          error: p.planHistoryByIdError,
        ),
      ),
    );
  }

  Widget _planHistoryHeader(BuildContext context, AssetMaintenancePlanHistoryData? data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Text(
          data?.planName ?? data?.assetName ?? 'N/A',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context, AssetMaintenancePlanListItem item, AssetDetailsProvider provider) {
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Maintenance Plan',
        subtitle: 'Are you sure you want to delete this maintenance plan?',
        content: Text(
          '${item.name} for ${item.assetName} (${item.assetCode})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deleteMaintenancePlan(item.id.toString());
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openCreate(BuildContext context) {
    final provider = context.read<AssetDetailsProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => AssetMaintenancePlanModal(
        mode: AssetMaintenancePlanModalMode.create,
        initialCompanyId: widget.companyId,
        fetchUtils: provider.fetchPlanUtilsForModal,
        onCreate: (data) async {
          await provider.createMaintenancePlan(data);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<AssetDetailsProvider, Object?>(
      (p) => (
        p.hasPlanEditPermission,
        p.planListStatus,
        p.planItems,
        p.planCurrentPage,
        p.planTotalPages,
        p.hasPlanCreatePermission,
        p.planPageSize,
        p.planCanGoPrevious,
        p.planCanGoNext,
        p.planListError,
        p.planStatuses,
        p.hasPlanDeletePermission,
        p.hasPlanAuditViewPermission,
      ),
    );
    final provider = context.read<AssetDetailsProvider>();
    final isLoading = provider.planListStatus == DataUiStatus.loading;
    final hasItems = provider.planItems.isNotEmpty;
    final hasPagination = hasItems && provider.planCurrentPage != null && provider.planTotalPages != null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: provider.hasPlanCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
              onPressed: () => _openCreate(context),
              tooltip: 'Create Maintenance Plan',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      bottomNavigationBar: hasPagination
          ? PaginationNavigationWidget(
              currentPage: provider.planCurrentPage!,
              totalPages: provider.planTotalPages!,
              pageSize: provider.planPageSize,
              onPageSizeChanged: provider.changePlanPageSize,
              canGoPrevious: provider.planCanGoPrevious,
              canGoNext: provider.planCanGoNext,
              onPrevious: provider.goPlanPrevious,
              onNext: provider.goPlanNext,
              onFirst: provider.goPlanFirst,
              onLast: provider.goPlanLast,
              jumpToPage: provider.goPlanToPage,
              isLoading: isLoading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchMaintenancePlans(),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search maintenance plans...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: _searchController.text.isNotEmpty
                      ? IconButton(onPressed: _clearSearch, icon: const Icon(Icons.close_rounded))
                      : null,
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
              ),
            ),

            if (isLoading && !hasItems) ...[
              const SliverFillRemaining(child: GenericSkeletonLoader(itemCount: 5, itemHeight: 110)),
            ] else if (provider.planListStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Padding(padding: const EdgeInsets.all(16), child: Text(provider.planListError ?? 'Failed to load maintenance plans', textAlign: TextAlign.center))),
              ),
            ] else if (provider.planListStatus == DataUiStatus.empty) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.build_circle_outlined, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          _searchController.text.isNotEmpty ? 'No Results Found' : 'No Maintenance Plans',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _searchController.text.isNotEmpty ? 'Try adjusting your search.' : 'No maintenance plans for this asset.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        if (_searchController.text.isEmpty && provider.hasPlanCreatePermission) ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openCreate(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Create Maintenance Plan'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (hasItems) ...[
              SliverList.builder(
                itemCount: provider.planItems.length,
                itemBuilder: (context, index) {
                  final item = provider.planItems[index];
                  return AssetMaintenancePlanListCard(
                    item: item,
                    statusLabels: provider.planStatuses,
                    hasDeletePermission: provider.hasPlanDeletePermission,
                    hasAuditViewPermission: provider.hasPlanAuditViewPermission,
                    onTap: () => _openViewModal(context, item.id),
                    onDelete: provider.hasPlanDeletePermission
                        ? () => _confirmDelete(context, item, provider)
                        : null,
                    onViewHistory: provider.hasPlanAuditViewPermission
                        ? () => _openHistoryModal(context, item.id)
                        : null,
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 88)),
            ],
          ],
        ),
      ),
    );
  }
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
            if (history.isEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('No custodian history available')),
              ),
            ] else ...[
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: history.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final item = history[i];
                    final info = item.custodianInformation;
                    final from = item.assignedFrom != null ? dateFormat('dd MMM yyyy').format(item.assignedFrom!) : 'N/A';
                    final to = item.assignedTo != null ? dateFormat('dd MMM yyyy').format(item.assignedTo!) : 'N/A';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            '${info.employeeFullName} (${info.employeeId})',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          if (info.designationTitle != null) ...[
                            Text(info.designationTitle!, style: Theme.of(context).textTheme.labelLarge),
                          ],
                          const SizedBox(height: 2),
                          TitleValueText(
                            title: 'Assigned:',
                            value: '$from -→ $to',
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
                    final date = item.createdAt != null ? dateFormat('dd MMM yyyy, hh:mm:ss a').format(item.createdAt!) : '—';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        spacing: 12,
                        children: [
                          _StatusChip(display: item.currentStatus.capitalize(), statusKey: item.currentStatus),
                          Text(date, style: Theme.of(context).textTheme.labelLarge),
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
                    final from = dateFormat('yyyy-MM-dd').format(item.assignedFrom);
                    final to = item.assignedTo != null ? dateFormat('yyyy-MM-dd').format(item.assignedTo!) : 'Present';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          _AssignmentRow('Assigned', '$from -→ $to'),
                          if (item.location != null) _AssignmentRow('Location', item.location!),
                          if (item.project != null) _AssignmentRow('Project', item.project!),
                          if (item.operator != null) _AssignmentRow('Operator', item.operator!.isNotEmpty ? item.operator! : '—'),
                          if (item.status != null) _AssignmentRow('Status', item.status!.isNotEmpty ? item.status!.capitalize() : '—'),
                          if (item.condition != null) _AssignmentRow('Condition', item.condition!.isNotEmpty ? item.condition! : '—'),
                          if (item.notes != null) _AssignmentRow('Notes', item.notes!.isNotEmpty ? item.notes! : '—'),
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
        Expanded(flex: 1, child: Text(label, style: Theme.of(context).textTheme.labelLarge)),
        Expanded(
          flex: 3,
          child: Text(value, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold)),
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
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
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
            if (assetCode != null)
              GenericChip(
                label: assetCode!,
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.secondaryColor.toMaterialColor.shade700
                    : AppTheme.secondaryColor,
              ),
            if (assetName != null)
              Text(assetName!, style: Theme.of(context).textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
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
