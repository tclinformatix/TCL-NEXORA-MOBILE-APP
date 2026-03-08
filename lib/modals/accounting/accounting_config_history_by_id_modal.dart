import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/accounting_config_history_models.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/action_log_widgets.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../models/audit_history_models.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/timeline_entry.dart';

class AccountingConfigHistoryByIdModal extends StatefulWidget {
  final AccountingHistoryByIdType historyType;
  final String id;

  const AccountingConfigHistoryByIdModal({
    super.key,
    required this.historyType,
    required this.id,
  });

  @override
  State<AccountingConfigHistoryByIdModal> createState() => _AccountingConfigHistoryByIdModalState();
}

class _AccountingConfigHistoryByIdModalState extends State<AccountingConfigHistoryByIdModal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AccountingConfigurationProvider>().fetchHistoryById(
            widget.historyType,
            id: widget.id,
          );
    });
  }

  String _titleForType() {
    return switch (widget.historyType) {
      AccountingHistoryByIdType.currency => 'Currency History',
      AccountingHistoryByIdType.fxRate => 'FX Rate History',
      AccountingHistoryByIdType.fiscalYear => 'Fiscal Year History',
      AccountingHistoryByIdType.fiscalPeriod => 'Fiscal Period History',
    };
  }

  Widget _resolveHeader(dynamic response) {
    if(response == null) {
      return const SizedBox.shrink();
    }
    return switch (widget.historyType) {
      AccountingHistoryByIdType.currency => _currencyHeader(response as CurrencyHistoryByIdResponse),
      AccountingHistoryByIdType.fxRate => _fxRateHeader(response as FxRateHistoryByIdResponse),
      AccountingHistoryByIdType.fiscalYear => _fiscalYearHeader(response as FiscalYearHistoryByIdResponse),
      AccountingHistoryByIdType.fiscalPeriod => _fiscalPeriodHeader(response as FiscalPeriodHistoryByIdResponse),
    };
  }

  Widget _currencyHeader(CurrencyHistoryByIdResponse response) {
    final code = response.code ?? 'N/A';
    final name = response.name ?? 'N/A';
    final symbol = response.symbol ?? 'N/A';

    return Row(
      children: [
        CurrencyCodeChip(code: code),
        const SizedBox(width: 12),
        Text("$name ($symbol)"),
      ],
    );
  }

  Widget _fxRateHeader(FxRateHistoryByIdResponse response) {
    final fromCurrency = response.fromCurrency ?? 'N/A';
    final toCurrency = response.toCurrency ?? 'N/A';
    final rate = response.rate ?? 0.0;
    return RichText(
      text: TextSpan(
        text: fromCurrency,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        children: [
          TextSpan(
            text: ' to ',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          TextSpan(
            text: toCurrency,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          TextSpan(
            text: ' (Rate: $rate)',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _fiscalYearHeader(FiscalYearHistoryByIdResponse response) {
    final startDate = response.startDate;
    final endDate = response.endDate;
    return RichText(
      text: TextSpan(
        text: startDate != null ? DateFormat('dd MMM yyyy').format(startDate) : 'N/A',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
        children: [
          const WidgetSpan(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.arrow_right_alt_rounded),
            ),
            alignment: PlaceholderAlignment.middle,
          ),
          TextSpan(
            text: endDate != null ? DateFormat('dd MMM yyyy').format(endDate) : 'N/A',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            )
          )
        ],
      ),
    );
  }

  Widget _fiscalPeriodHeader(FiscalPeriodHistoryByIdResponse response) {
    final startDate = response.startDate;
    final endDate = response.endDate;
    return RichText(
      text: TextSpan(
        text: startDate != null ? DateFormat('dd MMM yyyy').format(startDate) : 'N/A',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
        children: [
          const WidgetSpan(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.arrow_right_alt_rounded),
            ),
            alignment: PlaceholderAlignment.middle,
          ),
          TextSpan(
            text: endDate != null ? DateFormat('dd MMM yyyy').format(endDate) : 'N/A',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            )
          )
        ],
      ),
    );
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
      child: changes.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('No field-level changes', style: Theme.of(context).textTheme.bodySmall),
            )
          : ListView.separated(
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

  Widget _timeline(BuildContext context, List<AuditHistoryByIdEntry> entries) {
    if (entries.isEmpty) {
      return const Center(child: Text('No history found'));
    }

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        final isLast = i == entries.length - 1;

        final actionString = (e.actionType ?? e.action ?? 'Action').toString();
        final actionType = resolveActionType(actionString);
        final accent = resolveActionColor(actionType);

        final timeLabel = e.timestamp != null ? DateFormat('dd MMM yyyy, h:mm:ss a').format(e.timestamp!) : null;

        return TimelineEntry(
          nodeSize: 22,
          connectorThickness: 3,
          isLastEntry: isLast,
          color: Colors.blueGrey,
          expandedColor: accent,
          backgroundColor: Theme.of(context).bottomSheetTheme.modalBackgroundColor,
          title: Row(
            children: [
              ActionBadge(type: actionType),
              if (timeLabel != null) ...[
                const SizedBox(width: 6),
                Text(timeLabel, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
          subtitle: e.performedBy != null
              ? RichText(
                  text: TextSpan(
                    text: 'Performed by: ',
                    style: Theme.of(context).textTheme.bodySmall,
                    children: [
                      TextSpan(
                        text: e.performedBy,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                )
              : null,
          titleTrailing: CountBadge(type: CountType.field, count: e.changesCount ?? e.changesMade.length),
          body: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((e.summary ?? '').isNotEmpty) ...[
                  Text(e.summary!, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                ] else if ((e.description ?? '').isNotEmpty) ...[
                  Text(e.description!, style: Theme.of(context).textTheme.bodySmall),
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

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Consumer<AccountingConfigurationProvider>(
          builder: (context, provider, _) {
            final status = provider.historyByIdStatus(widget.historyType);
            final error = provider.historyByIdError(widget.historyType);
            final data = provider.historyById(widget.historyType);

            final totalChanges = data?.totalChanges;

            return CustomScrollView(
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: Icons.history_rounded,
                  titleWidget: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(_titleForType()),
                      if (totalChanges != null)...[
                        _pill(
                          context,
                          label: '$totalChanges Total Changes',
                          color: AppTheme.secondaryColor,
                        ),
                      ],
                    ],
                  ),
                  onClose: () {
                    Navigator.pop(context);
                  },
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _resolveHeader(data?.moduleData),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            provider.fetchHistoryById(widget.historyType, id: widget.id, force: true);
                          },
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
                              : _timeline(context, data?.history ?? const []),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
