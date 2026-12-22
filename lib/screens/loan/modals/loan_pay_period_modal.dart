import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:provider/provider.dart';

import '../../../models/loan/loan_management_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/loanProviders/loan_management_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';

/// "Pay Period Detail" — `GET /loan/company-statistics/` for the pay period the
/// list is filtered to. Mirrors the web's Repayment Analytics panel: one line
/// per loan, showing what payroll *will* deduct for the period (not yet
/// processed) or what it *did* (processed), with the balance left after it. The
/// location filter and the employee search are applied here on the returned
/// entries, as the web does.
///
/// Loans whose deduction payroll suspended for the period are listed after the
/// entries, with what they would have paid.
class LoanPayPeriodModal extends StatefulWidget {
  /// Opens the tapped loan's details (the modal closes first).
  final ValueChanged<int> onOpenLoan;

  const LoanPayPeriodModal({super.key, required this.onOpenLoan});

  @override
  State<LoanPayPeriodModal> createState() => _LoanPayPeriodModalState();
}

class _LoanPayPeriodModalState extends State<LoanPayPeriodModal> {
  final _searchController = TextEditingController();
  final _expansibleController = ExpansibleController();
  String _search = '';
  String? _location;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<LoanManagementProvider>().fetchPayPeriodStatistics(
        force: true,
      );
    });
  }

  @override
  void dispose() {
    _expansibleController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LoanManagementProvider>(
      builder: (context, provider, _) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.94,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: ModalHeaderSliverAppBar(
                      icon: Icons.calculate_outlined,
                      title: 'Pay Period Detail',
                      onClose: () => Navigator.pop(context),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 16,
                    ),
                    sliver: _buildBody(context, provider),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, LoanManagementProvider provider) {
    final status = provider.payPeriodStatsStatus;
    if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final stats = provider.payPeriodStats;
    if (status == DataUiStatus.error || stats == null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Text(
                provider.payPeriodStatsError ??
                    'No details available for this pay period',
                textAlign: TextAlign.center,
              ),
              ElevatedButton(
                onPressed: () => provider.fetchPayPeriodStatistics(force: true),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return _buildContent(context, stats);
  }

  bool _matches(SalaryAdvanceStatsEmployeeModel employee, String term) {
    if (_location != null && employee.location != _location) return false;
    if (term.isEmpty) return true;
    return [
      employee.fullName,
      employee.employeeId,
      employee.department,
      employee.designation,
    ].any((v) => v.toLowerCase().contains(term));
  }

  Widget _buildContent(BuildContext context, LoanPayPeriodStatistics stats) {
    final textTheme = Theme.of(context).textTheme;
    final locations = {
      for (final e in stats.entries)
        if (e.employee.location.isNotEmpty) e.employee.location,
    }.toList()..sort();

    final term = _search.trim().toLowerCase();
    final entries = stats.entries
        .where((e) => _matches(e.employee, term))
        .toList();
    final skipped = stats.skippedEntries
        .where((e) => _matches(e.employee, term))
        .toList();

    final amountTotal = entries.fold<double>(
      0,
      (sum, e) => sum + (double.tryParse(e.amount) ?? 0),
    );
    final balanceTotal = entries.fold<double>(
      0,
      (sum, e) => sum + (double.tryParse(e.balance) ?? 0),
    );
    final amountLabel = stats.isProcessed ? 'Recovered' : 'Expected Deduction';
    final balanceLabel = stats.isProcessed ? 'Balance After' : 'Remaining';

    return SliverList.list(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Repayment Analytics for ${stats.name.isEmpty ? 'Selected Period' : stats.name}',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SolidColorChip(
              label: stats.isProcessed ? 'Processed' : 'Unprocessed',
              color: stats.isProcessed ? Colors.green : Colors.orange,
              fontSize: textTheme.labelLarge?.fontSize,
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (stats.startDate != null || stats.endDate != null) ...[
          Text(
            '${formatDate(stats.startDate)} to ${formatDate(stats.endDate)}',
            style: textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 8),

        Expansible(
          controller: _expansibleController,
          headerBuilder: (context, animation) {
            return CustomTextFormField(
              isDense: true,
              controller: _searchController,
              hint: 'Search employee...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffix: _search.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _search = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
              suffixIcon: locations.isNotEmpty
                  ? IconButton(
                      tooltip: 'Filter by location',
                      onPressed: () {
                        if (_expansibleController.isExpanded) {
                          _expansibleController.collapse();
                        } else {
                          _expansibleController.expand();
                        }
                      },
                      icon: Badge(
                        isLabelVisible: _location != null,
                        label: const Text('1'),
                        child: const Icon(Icons.filter_alt_rounded),
                      ),
                    )
                  : null,
              onChanged: (v) => setState(() => _search = v ?? ''),
              maxLines: 1,
            );
          },
          bodyBuilder: (context, animation) {
            if (locations.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: EntityFilterDropdown<String>(
                isDense: true,
                label: 'Location',
                icon: Icons.location_on_outlined,
                defaultValue: 'All Locations',
                items: locations,
                displayText: (l) => l,
                idOf: (l) => l,
                selectedId: _location,
                onChanged: (id) => setState(() => _location = id as String?),
              ),
            );
          },
          expansibleBuilder: (context, header, body, animation) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [header, body],
            );
          },
        ),
        const SizedBox(height: 8),

        if (term.isNotEmpty) ...[
          Text(
            'Showing ${entries.length} of ${stats.entries.length} active loans',
            style: textTheme.labelLarge,
          ),
        ],
        const SizedBox(height: 8),

        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No matching loans scheduled for recovery.',
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          )
        else ...[
          for (final entry in entries) ...[
            _EntryCard(
              employee: entry.employee,
              primary: '$amountLabel: ${formatAmount(entry.amount)}',
              primaryColor: Colors.blue,
              secondary: '$balanceLabel: ${formatAmount(entry.balance)}',
              onTap: () => widget.onOpenLoan(entry.loanId),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            color: Theme.of(context).colorScheme.surfaceContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text(
                    'Total $amountLabel: ${formatAmount(amountTotal.toString())}',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Total $balanceLabel: ${formatAmount(balanceTotal.toString())}',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        if (skipped.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Deduction skipped this period',
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text(
            'Payroll suspended these loans\' deductions — they would have paid ${formatAmount(stats.skippedTotal)} in all.',
            style: textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          for (final entry in skipped) ...[
            _EntryCard(
              employee: entry.employee,
              primary: 'Would have paid: ${formatAmount(entry.wouldBeDue)}',
              primaryColor: Colors.blueGrey,
              secondary: 'Balance: ${formatAmount(entry.remainingBalance)}',
              onTap: () => widget.onOpenLoan(entry.loanId),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  final SalaryAdvanceStatsEmployeeModel employee;
  final String primary;
  final Color primaryColor;
  final String secondary;
  final VoidCallback onTap;

  const _EntryCard({
    required this.employee,
    required this.primary,
    required this.primaryColor,
    required this.secondary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final subline = [
      employee.department,
      employee.designation,
      employee.location,
    ].where((v) => v.isNotEmpty).join('  •  ');

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Colors.blueGrey.withAlpha(60),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            spacing: 6,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedChip(
                          label: employee.employeeId,
                          color: AppTheme.secondaryColor,
                        ),
                        Text(
                          employee.fullName,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    if (subline.isNotEmpty)
                      Text(subline, style: textTheme.labelLarge),
                    const SizedBox(height: 2),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 16,
                      runSpacing: 2,
                      children: [
                        Text(
                          primary,
                          style: textTheme.labelLarge?.copyWith(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(secondary, style: textTheme.labelLarge),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: textTheme.bodyMedium?.fontSize,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
