import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_management_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/action_log_widgets.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../models/audit_history_models.dart';
import '../../providers/accounting/accounting_voucher_management_provider.dart';
import '../../providers/projectManagementProviders/boq_header_line_items_provider.dart';
import '../../providers/projectManagementProviders/boq_management_provider.dart';
import '../../providers/projectManagementProviders/project_types_provider.dart';
import '../../providers/projectManagementProviders/project_works_provider.dart';
import '../../providers/projectManagementProviders/projects_provider.dart';
import '../../repositories/accountingRepositories/accounting_voucher_repository.dart';
import '../../repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/timeline_entry.dart';

enum HistoryFeature {
  accountingConfig,
  voucherType,
  voucherManagement,
  voucherDetailsSignatoryEntry,
  projectType,
  project,
  projectWork,
  boqManagement,
  boqItems,
  budgetManagement,
  budgetItems,
  budgetItemsFromHeader,
}

class AuditHistoryModal extends StatefulWidget {
  final AccountingHistoryType historyType;
  final HistoryFeature feature;

  const AuditHistoryModal({
    super.key,
    this.historyType = AccountingHistoryType.configuration,
    this.feature = HistoryFeature.accountingConfig,
  });

  @override
  State<AuditHistoryModal> createState() => _AuditHistoryModalState();
}

class _AuditHistoryModalState extends State<AuditHistoryModal> {
  final PageController _pageController = PageController();

  String? _selectedYear;
  String? _selectedMonth;
  String? _selectedDate;

  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.feature == HistoryFeature.accountingConfig) {
        context.read<AccountingConfigurationProvider>().fetchHistoryByType(widget.historyType);
      }
      if (widget.feature == HistoryFeature.voucherType) {
        context.read<AccountingVoucherTypeProvider>().fetchVoucherTypesModelHistory();
      }
      if (widget.feature == HistoryFeature.voucherManagement) {
        context.read<AccountingVoucherManagementProvider>().fetchVouchersModelHistory();
      }
      if (widget.feature == HistoryFeature.projectType) {
        context.read<ProjectTypesProvider>().fetchModelHistory();
      }
      if (widget.feature == HistoryFeature.project) {
        context.read<ProjectsProvider>().fetchModelHistory();
      }
      if (widget.feature == HistoryFeature.projectWork) {
        context.read<ProjectWorksProvider>().fetchModelHistory();
      }
      if (widget.feature == HistoryFeature.boqManagement) {
        context.read<BoqManagementProvider>().fetchModelHistory();
      }
      if (widget.feature == HistoryFeature.boqItems) {
        context.read<BoqHeaderLineItemsProvider>().fetchModelHistory();
      }
      if (widget.feature == HistoryFeature.budgetManagement) {
        context.read<BudgetManagementProvider>().fetchModelHistory();
      }
      if (widget.feature == HistoryFeature.budgetItems) {
        context.read<BudgetItemsProvider>().fetchModelHistory();
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _goTo(int idx) async {
    if (!mounted) return;
    setState(() {
      _pageIndex = idx;
    });
    await _pageController.animateToPage(
      idx,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _goBack() async {
    if (_pageIndex == 0) return;
    if (_pageIndex == 3) {
      setState(() {
        _selectedDate = null;
      });
      await _goTo(2);
      return;
    }
    if (_pageIndex == 2) {
      setState(() {
        _selectedMonth = null;
        _selectedDate = null;
      });
      await _goTo(1);
      return;
    }
    if (_pageIndex == 1) {
      setState(() {
        _selectedYear = null;
        _selectedMonth = null;
        _selectedDate = null;
      });
      await _goTo(0);
      return;
    }
  }

  String _pageTitle({AuditHistoryResponse? history, String? fallbackModelName}) {
    final modelName = history?.modelName ?? fallbackModelName ?? 'Accounting Configuration';
    return switch (_pageIndex) {
      0 => 'History - $modelName',
      1 => 'Year: ${_selectedYear ?? ''}',
      2 => 'Month: ${_selectedMonth ?? ''}',
      _ => 'Date: ${_selectedDateLabel()}',
    };
  }

  String _selectedDateLabel() {
    final y = _selectedYear;
    final m = _selectedMonth;
    final d = _selectedDate;
    if (y == null || m == null || d == null) return '';
    return '$m $d, $y';
  }

  Widget _pill(BuildContext context, {required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: ShapeDecoration(
        color: color.withAlpha(40),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).brightness == Brightness.dark ? color.toMaterialColor.shade300 : color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _pageIndex == 0,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop && _pageIndex > 0) {
          await _goBack();
        }
      },
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
          child: widget.feature == HistoryFeature.accountingConfig
              ? Consumer<AccountingConfigurationProvider>(
                  builder: (context, provider, _) {
                    final status = provider.historyStatusByType(widget.historyType);
                    final history = provider.historyByType(widget.historyType);

                    final title = _pageTitle(history: history, fallbackModelName: 'Accounting Configuration');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'Accounting Configuration',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: status,
                      error: provider.historyErrorByType(widget.historyType),
                      onRefresh: () {
                        provider.fetchHistoryByType(widget.historyType, force: true);
                      },
                      years: provider.historyYearsByType(widget.historyType),
                      countForYear: (y) => provider.historyCountForYearByType(widget.historyType, y),
                      months: (y) => provider.historyMonthsByType(widget.historyType, y),
                      countForMonth: ({required String year, required String month}) =>
                          provider.historyCountForMonthByType(widget.historyType, year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDatesByType(widget.historyType, year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDateByType(widget.historyType, year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntriesByType(widget.historyType, year: year, month: month, date: date),
                    );
                  },
                )
              : widget.feature == HistoryFeature.voucherType ? Consumer<AccountingVoucherTypeProvider>(
                  builder: (context, provider, _) {
                    final status = provider.voucherTypeHistoryStatus;
                    final history = provider.voucherTypesModelHistory;

                    final title = _pageTitle(history: history, fallbackModelName: 'Voucher Type');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'Voucher Type',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        AccountingVoucherTypeStatus.loading => AccountingConfigurationStatus.loading,
                        AccountingVoucherTypeStatus.error => AccountingConfigurationStatus.error,
                        AccountingVoucherTypeStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.voucherTypeHistoryError,
                      onRefresh: () {
                        provider.fetchVoucherTypesModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  },
                )
              : widget.feature == HistoryFeature.projectType ? Consumer<ProjectTypesProvider>(
                  builder: (context, provider, _) {
                    final status = provider.modelHistoryStatus;
                    final history = provider.modelHistory;

                    final title = _pageTitle(history: history, fallbackModelName: 'Project Type');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'Project Type',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        ProjectTypesStatus.loading => AccountingConfigurationStatus.loading,
                        ProjectTypesStatus.error => AccountingConfigurationStatus.error,
                        ProjectTypesStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.modelHistoryError,
                      onRefresh: () {
                        provider.fetchModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  },
                )
              : widget.feature == HistoryFeature.project ? Consumer<ProjectsProvider>(
                  builder: (context, provider, _) {
                    final status = provider.modelHistoryStatus;
                    final history = provider.modelHistory;

                    final title = _pageTitle(history: history, fallbackModelName: 'Project');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'Project',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        ProjectsStatus.loading => AccountingConfigurationStatus.loading,
                        ProjectsStatus.error => AccountingConfigurationStatus.error,
                        ProjectsStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.modelHistoryError,
                      onRefresh: () {
                        provider.fetchModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  },
                )
              : widget.feature == HistoryFeature.projectWork ? Consumer<ProjectWorksProvider>(
                  builder: (context, provider, _) {
                    final status = provider.modelHistoryStatus;
                    final history = provider.modelHistory;

                    final title = _pageTitle(history: history, fallbackModelName: 'Project Work');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'Project Work',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        ProjectWorksStatus.loading => AccountingConfigurationStatus.loading,
                        ProjectWorksStatus.error => AccountingConfigurationStatus.error,
                        ProjectWorksStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.modelHistoryError,
                      onRefresh: () {
                        provider.fetchModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  },
                )
              : widget.feature == HistoryFeature.boqManagement ? Consumer<BoqManagementProvider>(
                  builder: (context, provider, _) {
                    final status = provider.modelHistoryStatus;
                    final history = provider.modelHistory;

                    final title = _pageTitle(history: history, fallbackModelName: 'BOQ Header');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'BOQ Header',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        BoqManagementStatus.loading => AccountingConfigurationStatus.loading,
                        BoqManagementStatus.error => AccountingConfigurationStatus.error,
                        BoqManagementStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.modelHistoryError,
                      onRefresh: () {
                        provider.fetchModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  },
                )
              : widget.feature == HistoryFeature.boqItems ? Consumer<BoqHeaderLineItemsProvider>(
                  builder: (context, provider, _) {
                    final status = provider.modelHistoryStatus;
                    final history = provider.modelHistory;

                    final title = _pageTitle(history: history, fallbackModelName: 'BOQ Items');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'BOQ Items',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        BoqLineItemsStatus.loading => AccountingConfigurationStatus.loading,
                        BoqLineItemsStatus.error => AccountingConfigurationStatus.error,
                        BoqLineItemsStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.modelHistoryError,
                      onRefresh: () {
                        provider.fetchModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  },
                )
              : widget.feature == HistoryFeature.budgetManagement ? Consumer<BudgetManagementProvider>(
                  builder: (context, provider, _) {
                    final status = provider.modelHistoryStatus;
                    final history = provider.modelHistory;
                    final title = _pageTitle(history: history, fallbackModelName: 'Budget Management');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'Budget Management',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        BudgetManagementStatus.loading => AccountingConfigurationStatus.loading,
                        BudgetManagementStatus.error => AccountingConfigurationStatus.error,
                        BudgetManagementStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.modelHistoryError,
                      onRefresh: () {
                        provider.fetchModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  }
                )
              : widget.feature == HistoryFeature.budgetItems ? Consumer<BudgetItemsProvider>(
                  builder: (context, provider, _) {
                    final status = provider.modelHistoryStatus;
                    final history = provider.modelHistory;
                    final title = _pageTitle(history: history, fallbackModelName: 'Budget Items');
                    final totalChanges = history?.totalChanges;
                    final totalInstancesAffected = history?.totalInstancesAffected;

                    return _buildBody(
                      context,
                      title: title,
                      modelName: history?.modelName ?? 'Budget Items',
                      totalChanges: totalChanges,
                      totalInstancesAffected: totalInstancesAffected,
                      status: switch (status) {
                        BudgetItemsStatus.loading => AccountingConfigurationStatus.loading,
                        BudgetItemsStatus.error => AccountingConfigurationStatus.error,
                        BudgetItemsStatus.empty => AccountingConfigurationStatus.empty,
                        _ => AccountingConfigurationStatus.loaded,
                      },
                      error: provider.modelHistoryError,
                      onRefresh: () {
                        provider.fetchModelHistory(force: true);
                      },
                      years: provider.historyYears(),
                      countForYear: provider.historyCountForYear,
                      months: provider.historyMonths,
                      countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                      dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                      countForDate: ({required String year, required String month, required String date}) =>
                          provider.historyCountForDate(year: year, month: month, date: date),
                      entries: ({required String year, required String month, required String date}) =>
                          provider.historyEntries(year: year, month: month, date: date),
                    );
                  }
                )
              : Consumer<AccountingVoucherManagementProvider>(
            builder: (context, provider, _) {
              final status = provider.vouchersHistoryStatus;
              final history = provider.vouchersModelHistory;

              final title = _pageTitle(history: history, fallbackModelName: 'Voucher Management');
              final totalChanges = history?.totalChanges;
              final totalInstancesAffected = history?.totalInstancesAffected;

              return _buildBody(
                context,
                title: title,
                modelName: history?.modelName ?? 'Voucher Management',
                totalChanges: totalChanges,
                totalInstancesAffected: totalInstancesAffected,
                status: switch (status) {
                  AccountingVoucherTypeStatus.loading => AccountingConfigurationStatus.loading,
                  AccountingVoucherTypeStatus.error => AccountingConfigurationStatus.error,
                  AccountingVoucherTypeStatus.empty => AccountingConfigurationStatus.empty,
                  _ => AccountingConfigurationStatus.loaded,
                },
                error: provider.vouchersHistoryError,
                onRefresh: () {
                  provider.fetchVouchersModelHistory(force: true);
                },
                years: provider.historyYears(),
                countForYear: provider.historyCountForYear,
                months: provider.historyMonths,
                countForMonth: ({required String year, required String month}) => provider.historyCountForMonth(year: year, month: month),
                dates: ({required String year, required String month}) => provider.historyDates(year: year, month: month),
                countForDate: ({required String year, required String month, required String date}) =>
                    provider.historyCountForDate(year: year, month: month, date: date),
                entries: ({required String year, required String month, required String date}) =>
                    provider.historyEntries(year: year, month: month, date: date),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required String title,
    required String modelName,
    required int? totalChanges,
    required int? totalInstancesAffected,
    required AccountingConfigurationStatus status,
    required String? error,
    required VoidCallback onRefresh,
    required List<String> years,
    required int Function(String year) countForYear,
    required List<String> Function(String year) months,
    required int Function({required String year, required String month}) countForMonth,
    required List<String> Function({required String year, required String month}) dates,
    required int Function({required String year, required String month, required String date}) countForDate,
    required List<AuditHistoryEntry> Function({required String year, required String month, required String date}) entries,
  }) {
    return CustomScrollView(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.history_rounded,
          title: title,
          onClose: () {
            Navigator.pop(context);
          },
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                if (_pageIndex > 0) ...[
                  Tooltip(
                    message: 'Go Back',
                    child: InkWell(
                      onTap: _goBack,
                      customBorder: const CircleBorder(),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Model: $modelName',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (totalChanges != null)
                            _pill(
                              context,
                              label: '$totalChanges Total Changes',
                              color: AppTheme.secondaryColor,
                            ),
                          if (totalInstancesAffected != null) ...[
                            const SizedBox(width: 6),
                            _pill(
                              context,
                              label: '$totalInstancesAffected Instances Affected',
                              color: AppTheme.primaryColor,
                            ),
                          ]
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onRefresh,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        SliverFillRemaining(
          child: status == AccountingConfigurationStatus.loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: CircularProgressIndicator(),
                  ),
                )
              : status == AccountingConfigurationStatus.error
                  ? Center(child: Text(error ?? 'Failed to load history'))
                  : status == AccountingConfigurationStatus.empty
                      ? const Center(child: Text('No history found'))
                      : PageView(
                          controller: _pageController,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            _YearsPage(
                              years: years,
                              countForYear: countForYear,
                              onSelect: (y) async {
                                setState(() {
                                  _selectedYear = y;
                                  _selectedMonth = null;
                                  _selectedDate = null;
                                });
                                await _goTo(1);
                              },
                            ),
                            _MonthsPage(
                              year: _selectedYear,
                              months: _selectedYear == null ? const [] : months(_selectedYear!),
                              countForMonth: (m) => _selectedYear == null ? 0 : countForMonth(year: _selectedYear!, month: m),
                              onSelect: (m) async {
                                setState(() {
                                  _selectedMonth = m;
                                  _selectedDate = null;
                                });
                                await _goTo(2);
                              },
                            ),
                            _DatesPage(
                              year: _selectedYear,
                              month: _selectedMonth,
                              dates: (_selectedYear == null || _selectedMonth == null)
                                  ? const []
                                  : dates(year: _selectedYear!, month: _selectedMonth!),
                              countForDate: (d) {
                                if (_selectedYear == null || _selectedMonth == null) return 0;
                                return countForDate(year: _selectedYear!, month: _selectedMonth!, date: d);
                              },
                              onSelect: (d) async {
                                setState(() {
                                  _selectedDate = d;
                                });
                                await _goTo(3);
                              },
                            ),
                            _TimelinePage(
                              year: _selectedYear,
                              month: _selectedMonth,
                              date: _selectedDate,
                              entries: (_selectedYear == null || _selectedMonth == null || _selectedDate == null)
                                  ? const []
                                  : entries(year: _selectedYear!, month: _selectedMonth!, date: _selectedDate!),
                            ),
                          ],
                        ),
        ),
      ],
    );
  }
}

class _YearsPage extends StatelessWidget {
  final List<String> years;
  final int Function(String year) countForYear;
  final ValueChanged<String> onSelect;

  const _YearsPage({
    required this.years,
    required this.countForYear,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: years.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final y = years[i];
        final cnt = countForYear(y);
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.calendar_today_outlined),
          title: Text(y, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: CountBadge(type: CountType.record, count: cnt),
          onTap: () => onSelect(y),
        );
      },
    );
  }
}

class _MonthsPage extends StatelessWidget {
  final String? year;
  final List<String> months;
  final int Function(String month) countForMonth;
  final ValueChanged<String> onSelect;

  const _MonthsPage({
    required this.year,
    required this.months,
    required this.countForMonth,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (year == null) {
      return const Center(child: Text('Select a year'));
    }

    return ListView.separated(
      itemCount: months.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final m = months[i];
        final cnt = countForMonth(m);
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text(m, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: CountBadge(type: CountType.record, count: cnt),
          onTap: () => onSelect(m),
        );
      },
    );
  }
}

class _DatesPage extends StatelessWidget {
  final String? year;
  final String? month;
  final List<String> dates;
  final int Function(String date) countForDate;
  final ValueChanged<String> onSelect;

  const _DatesPage({
    required this.year,
    required this.month,
    required this.dates,
    required this.countForDate,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (year == null || month == null) {
      return const Center(child: Text('Select a month'));
    }

    return ListView.separated(
      itemCount: dates.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final d = dates[i];
        final cnt = countForDate(d);
        return ListTile(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          tileColor: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
          leading: const Icon(Icons.event_outlined),
          title: Text('$month $d, $year', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold)),
          trailing: CountBadge(type: CountType.record, count: cnt),
          onTap: () => onSelect(d),
        );
      },
    );
  }
}

class _TimelinePage extends StatelessWidget {
  final String? year;
  final String? month;
  final String? date;
  final List<AuditHistoryEntry> entries;

  const _TimelinePage({
    required this.year,
    required this.month,
    required this.date,
    required this.entries,
  });

  Widget _changeItem(BuildContext context, AuditHistoryChange c) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    final valueStyle = Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold);
    final fieldName = c.fieldName ?? c.field ?? 'N/A';
    final oldValue = c.oldValue != null && c.oldValue?.isNotEmpty == true ? c.oldValue! : 'N/A';
    final newValue = c.newValue != null && c.newValue?.isNotEmpty == true ? c.newValue! : 'N/A';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleValueText(
            title: 'Field: ',
            value: fieldName,
            style: labelStyle,
            valueStyle: valueStyle,
          ),
          const SizedBox(width: 10),
          TitleValueText(
            title: 'Old Value: ',
            value: oldValue,
            style: labelStyle,
            valueStyle: valueStyle?.copyWith(color: AppTheme.dangerColor),
          ),
          const SizedBox(width: 10),
          TitleValueText(
            title: 'New Value: ',
            value: newValue,
            style: labelStyle,
            valueStyle: valueStyle?.copyWith(color: Colors.green),
          ),

        ],
      ),
    );
  }

  Widget _changesTable(BuildContext context, List<AuditHistoryChange> changes) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: ShapeDecoration(
        color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: changes.isEmpty ?
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text('No field-level changes', style: Theme.of(context).textTheme.bodySmall),
      ) :
      ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: changes.length,
        itemBuilder: (context, index) {
          return _changeItem(context, changes[index]);
        },
        separatorBuilder: (context, index) => const Divider(height: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (year == null || month == null || date == null) {
      return const Center(child: Text('Select a date'));
    }

    if (entries.isEmpty) {
      return const Center(child: Text('No entries found for selected date'));
    }

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        final isLast = i == entries.length - 1;
        final actionString = e.actionDisplay ?? e.action ?? 'Action';
        final accent = resolveActionColor(resolveActionType(actionString));

        return TimelineEntry(
          nodeSize: 22,
          connectorThickness: 3,
          isLastEntry: isLast,
          color: Colors.blueGrey,
          expandedColor: accent,
          backgroundColor: Theme.of(context).bottomSheetTheme.modalBackgroundColor,
          title: Row(
            children: [
              ActionBadge(
                type: ActionType.values.firstWhere((value) {
                  return value.name.toUpperCase() == e.action?.toUpperCase();
                }, orElse: () => ActionType.action),
              ),
              if(e.time != null)...[
                const SizedBox(width: 6),
                Text(
                  DateFormat('h:mm:ss a').format(
                    DateFormat('HH:mm:ss').tryParse(e.time ?? '') ?? DateTime.now(),
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],

            ],
          ),
          subtitle: e.performedBy != null ? RichText(
            text: TextSpan(
              text: 'Performed by: ',
              style: Theme.of(context).textTheme.bodySmall,
              children: [
                TextSpan(
                  text: e.performedBy,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                )
              ],
            ),
          ) : null,
          titleTrailing: CountBadge(type: CountType.field, count: e.changesCount ?? e.changesMade.length),
          body: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (e.summary != null) ...[
                  Text(e.summary!, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                ],
                _changesTable(context, e.changesMade),
              ],
            ),
          ),
        );
      },
    );
  }
}