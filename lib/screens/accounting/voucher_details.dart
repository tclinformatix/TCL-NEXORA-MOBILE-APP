import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_voucher_repository.dart';
import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';
import 'package:nexora/models/accounting_config_fiscal_models.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:provider/provider.dart';

import '../../models/accounting_voucher_type_models.dart';
import '../../routes/app_routes.dart';
import '../../widgets/general/text_item_display_widgets.dart';

class VoucherDetails extends StatefulWidget {
  final String voucherUuid;
  const VoucherDetails({super.key, required this.voucherUuid});

  @override
  State<VoucherDetails> createState() => _VoucherDetailsState();
}

class _VoucherDetailsState extends State<VoucherDetails> {
  final GlobalKey<FormState> _voucherInfoFormKey = GlobalKey<FormState>();

  bool _isEditingVoucherInfo = false;

  DateTime? _selectedDate;
  String? _selectedPeriodUuid;

  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();
  final TextEditingController _narrationController = TextEditingController();

  int? _newLineAccountId;
  String? _newLineCostCenterId;
  final TextEditingController _newLineDescriptionController = TextEditingController();
  final TextEditingController _newLineDebitController = TextEditingController(text: '0');
  final TextEditingController _newLineCreditController = TextEditingController(text: '0');

  final TextEditingController _linesSearchController = TextEditingController();

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _refresh();
      if (!mounted) return;
      await context.read<AccountingVoucherDetailsProvider>().fetchCanResubmit(voucherUuid: widget.voucherUuid);
      if (!mounted) return;
      _hydrateVoucherInfoForm();
    });
    super.initState();
  }

  @override
  void dispose() {
    _dateController.dispose();
    _referenceController.dispose();
    _narrationController.dispose();
    _newLineDescriptionController.dispose();
    _newLineDebitController.dispose();
    _newLineCreditController.dispose();
    _linesSearchController.dispose();
    super.dispose();
  }

  _refresh() async {
    await context.read<AccountingVoucherDetailsProvider>().fetchVoucherEntryById(voucherUuid: widget.voucherUuid);
    if (!mounted) return;
    await context.read<AccountingVoucherDetailsProvider>().fetchUtils();
  }

  void _hydrateVoucherInfoForm() {
    final details = context.read<AccountingVoucherDetailsProvider>().voucherDetails;
    if (details == null) return;
    _selectedDate = details.date;
    _selectedPeriodUuid = details.periodUuid;
    _dateController.text = DateFormat('dd/MM/yyyy').format(details.date);
    _referenceController.text = details.reference;
    _narrationController.text = details.narration;
    if (mounted) setState(() {});
  }

  Future<void> _pickDate() async {
    final current = _selectedDate ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 5),
    );
    if (date == null) return;
    setState(() {
      _selectedDate = date;
      _dateController.text = DateFormat('dd/MM/yyyy').format(date);
    });
  }

  String _periodLabel(FiscalPeriodModel p) {
    final f = DateFormat('dd/MM/yyyy');
    return '${p.name} (${f.format(p.startDate)} - ${f.format(p.endDate)})';
  }

  List<FiscalPeriodModel> _allPeriods(List<UtilsCompanyFiscalPeriodModel> groups) {
    final out = <FiscalPeriodModel>[];
    for (final g in groups) {
      final list = g.fiscalPeriods;
      if (list != null) out.addAll(list);
    }
    return out;
  }

  List<String> _periodLabels(List<UtilsCompanyFiscalPeriodModel> groups) {
    final out = <String>[];
    for (final g in groups) {
      final list = g.fiscalPeriods;
      if (list == null) continue;
      for (final p in list) {
        out.add(_periodLabel(p));
      }
    }
    return out;
  }

  Future<void> _saveVoucherInfo() async {
    final ok = _voucherInfoFormKey.currentState?.validate() ?? true;
    if (!ok) return;

    final provider = context.read<AccountingVoucherDetailsProvider>();
    final details = provider.voucherDetails;
    if (details == null) return;

    final date = _selectedDate;
    if (date == null) return;

    final payload = <String, dynamic>{
      'company': details.companyUuid,
      'journal': details.voucherTypeUuid,
      'currency': details.currencyId,
      'date': DateFormat('yyyy-MM-dd').format(date),
      if ((_selectedPeriodUuid ?? '').isNotEmpty) 'period': _selectedPeriodUuid,
      'reference_id': "",
      'reference': _referenceController.text.trim(),
      'narration': _narrationController.text.trim(),
    };

    // TODO: Getting 'This field is required' message from backend. Investigate
    log(payload.toString(), name: 'VoucherDetails.saveVoucherInfo.payload');

    await provider.updateVoucherInformation(voucherUuid: details.uuid, data: payload);
    if (!mounted) return;
    setState(() {
      _isEditingVoucherInfo = false;
    });
  }

  Future<void> _confirmDeleteLine({required String lineUuid}) async {
    final provider = context.read<AccountingVoucherDetailsProvider>();
    final details = provider.voucherDetails;
    if (details == null) return;

    await showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete voucher line?'
        ,
        subtitle: 'This will remove the line from the voucher.'
        ,
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(context);
          await provider.deleteVoucherLine(voucherUuid: details.uuid, voucherLineUuid: lineUuid);
        },
      ),
    );
  }

  String _accountLabel(dynamic a) => '${a.name} (Code: ${a.code})';
  String _costCenterLabel(dynamic c) => c.name;

  String? _accountLabelById(AccountingVoucherDetailsProvider provider, int? id) {
    if (id == null) return null;
    for (final a in provider.companyVoucherAccountsFromUtils) {
      if (a.id == id) return _accountLabel(a);
    }
    return null;
  }

  String? _costCenterLabelById(AccountingVoucherDetailsProvider provider, String? id) {
    if (id == null) return null;
    for (final c in provider.companyVoucherCostCentersFromUtils) {
      if (c.id == id) return _costCenterLabel(c);
    }
    return null;
  }

  int? _accountIdFromLabel(AccountingVoucherDetailsProvider provider, String label) {
    for (final a in provider.companyVoucherAccountsFromUtils) {
      if (_accountLabel(a) == label) return a.id;
    }
    return null;
  }

  String? _costCenterIdFromLabel(AccountingVoucherDetailsProvider provider, String label) {
    for (final c in provider.companyVoucherCostCentersFromUtils) {
      if (_costCenterLabel(c) == label) return c.id;
    }
    return null;
  }

  Future<void> _showEditLineDialog({required dynamic line}) async {
    final provider = context.read<AccountingVoucherDetailsProvider>();
    final details = provider.voucherDetails;
    if (details == null) return;

    int? selectedAccountId = line.accountNumber;
    String? selectedCostCenterId = line.costCenter;
    final TextEditingController desc = TextEditingController(text: line.description);
    final TextEditingController debit = TextEditingController(text: line.debit.toStringAsFixed(2));
    final TextEditingController credit = TextEditingController(text: line.credit.toStringAsFixed(2));

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Edit voucher line'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SearchFilterDropdown(
                    isDense: false,
                    label: 'Account',
                    isRequired: true,
                    icon: Icons.account_balance_wallet_outlined,
                    defaultValue: provider.companyVoucherAccountsFromUtils.isEmpty
                        ? 'No accounts'
                        : (_accountLabel(provider.companyVoucherAccountsFromUtils.first)),
                    selectedValue: _accountLabelById(provider, selectedAccountId),
                    values: provider.companyVoucherAccountsFromUtils.map((a) => _accountLabel(a)).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      selectedAccountId = _accountIdFromLabel(provider, value);
                    },
                  ),
                  const SizedBox(height: 12),
                  SearchFilterDropdown(
                    isDense: false,
                    label: 'Cost Center',
                    isRequired: true,
                    icon: Icons.apartment_rounded,
                    defaultValue: provider.companyVoucherCostCentersFromUtils.isEmpty
                        ? 'No cost centers'
                        : (_costCenterLabel(provider.companyVoucherCostCentersFromUtils.first)),
                    selectedValue: _costCenterLabelById(provider, selectedCostCenterId),
                    values: provider.companyVoucherCostCentersFromUtils.map((c) => _costCenterLabel(c)).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      selectedCostCenterId = _costCenterIdFromLabel(provider, value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: desc,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: textFormField(
                          context: context,
                          controller: debit,
                          label: 'Debit',
                          textInputType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: textFormField(
                          context: context,
                          controller: credit,
                          label: 'Credit',
                          textInputType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final d = double.tryParse(debit.text.trim()) ?? 0;
                final c = double.tryParse(credit.text.trim()) ?? 0;
                if (selectedAccountId == null || selectedCostCenterId == null) return;
                Navigator.pop(context);
                await provider.updateVoucherLine(
                  voucherUuid: details.uuid,
                  voucherLineUuid: line.uuid,
                  accountId: selectedAccountId,
                  costCenterId: selectedCostCenterId,
                  debit: d,
                  credit: c,
                  description: desc.text.trim(),
                );
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save'),
            )
          ],
        );
      },
    );

    desc.dispose();
    debit.dispose();
    credit.dispose();
  }

  Future<void> _addNewLine() async {
    final provider = context.read<AccountingVoucherDetailsProvider>();
    final details = provider.voucherDetails;
    if (details == null) return;
    final accountId = _newLineAccountId;
    final costCenterId = _newLineCostCenterId;
    if (accountId == null || costCenterId == null) return;

    final debit = double.tryParse(_newLineDebitController.text.trim()) ?? 0;
    final credit = double.tryParse(_newLineCreditController.text.trim()) ?? 0;

    await provider.createVoucherLine(
      voucherUuid: details.uuid,
      accountId: accountId,
      costCenterId: costCenterId,
      debit: debit,
      credit: credit,
      description: _newLineDescriptionController.text.trim().isEmpty ? null : _newLineDescriptionController.text.trim(),
    );

    if (!mounted) return;
    setState(() {
      _newLineAccountId = null;
      _newLineCostCenterId = null;
      _newLineDescriptionController.clear();
      _newLineDebitController.text = '0';
      _newLineCreditController.text = '0';
    });
  }

  Widget _buildVoucherInformationTab(AccountingVoucherDetailsProvider provider) {
    final details = provider.voucherDetails;
    if (provider.voucherStatus == AccountingVoucherTypeStatus.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.voucherStatus == AccountingVoucherTypeStatus.error) {
      return Center(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(provider.voucherError ?? 'Failed to load voucher'),
      ));
    }
    if (details == null) return const SizedBox.shrink();

    final voucherTypeLabel = '${details.voucherTypeName} (${details.voucherTypeCode})';

    final periods = provider.companyFiscalPeriods;
    final periodValues = _periodLabels(periods);
    final selectedPeriodModel = _allPeriods(periods).where((p) => p.id == _selectedPeriodUuid).isEmpty
        ? null
        : _allPeriods(periods).firstWhere((p) => p.id == _selectedPeriodUuid);
    final selectedPeriodLabel = selectedPeriodModel != null ? _periodLabel(selectedPeriodModel) : null;

    return RefreshIndicator(
      onRefresh: () async {
        await _refresh();
        if (!mounted) return;
        await provider.fetchCanResubmit(voucherUuid: widget.voucherUuid);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _isEditingVoucherInfo ? 'Edit Voucher Information' : 'Voucher Information',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          if (!_isEditingVoucherInfo) ...[
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitleValueText(title: 'Voucher No: ', value: details.voucherNumber),
                    const SizedBox(height: 8),
                    TitleValueText(title: 'Voucher Type: ', value: details.voucherTypeName),
                    const SizedBox(height: 8),
                    TitleValueText(title: 'Period: ', value: details.periodName),
                    const SizedBox(height: 8),
                    TitleValueText(title: 'Voucher Date: ', value: DateFormat('yyyy-MM-dd').format(details.date)),
                    const SizedBox(height: 8),
                    TitleValueText(title: 'Reference: ', value: details.reference.isEmpty ? 'N/A' : details.reference),
                    const SizedBox(height: 8),
                    TitleValueText(title: 'Narration: ', value: details.narration.isEmpty ? 'N/A' : details.narration),
                    const SizedBox(height: 8),
                    TitleValueText(title: 'Status: ', value: details.status),
                  ],
                ),
              ),
            ),
          ] else ...[
            Form(
              key: _voucherInfoFormKey,
              child: Column(
                children: [
                  SearchFilterDropdown(
                    isDense: false,
                    enabled: false,
                    label: 'Voucher',
                    isRequired: true,
                    icon: Icons.insert_drive_file_rounded,
                    defaultValue: voucherTypeLabel,
                    selectedValue: null,
                    values: const [],
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 16),
                  textFormField(
                    context: context,
                    controller: _dateController,
                    label: 'Voucher Date',
                    isRequired: true,
                    isReadOnly: true,
                    suffixIcon: const Icon(Icons.calendar_month_rounded, size: 20),
                    onTap: _pickDate,
                    validator: (value) {
                      if (_selectedDate == null) return 'This field is required';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  SearchFilterDropdown(
                    isDense: false,
                    enabled: periodValues.isNotEmpty,
                    label: 'Period',
                    isRequired: true,
                    icon: Icons.access_time_rounded,
                    defaultValue: selectedPeriodLabel ?? details.periodName,
                    selectedValue: selectedPeriodLabel,
                    values: periodValues,
                    validator: (value) {
                      return (_selectedPeriodUuid ?? '').isEmpty ? 'This field is required' : null;
                    },
                    onChanged: (value) {
                      if (value == null) return;
                      final all = _allPeriods(periods);
                      for (final p in all) {
                        if (_periodLabel(p) == value) {
                          setState(() {
                            _selectedPeriodUuid = p.id;
                          });
                          return;
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  SearchFilterDropdown(
                    isDense: false,
                    enabled: false,
                    label: 'Currency',
                    isRequired: true,
                    icon: Icons.attach_money_rounded,
                    defaultValue: details.currencyCode,
                    selectedValue: null,
                    values: const [],
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 16),
                  textFormField(
                    context: context,
                    controller: _referenceController,
                    label: 'Reference',
                    hint: 'e.g., INV-2024-001',
                  ),
                  const SizedBox(height: 16),
                  textFormField(
                    context: context,
                    controller: _narrationController,
                    label: 'Narration',
                    hint: 'Description or notes..',
                    maxLines: 6,
                    minLines: 1,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      ElevatedButton(
                        onPressed: () {
                          _hydrateVoucherInfoForm();
                          setState(() {
                            _isEditingVoucherInfo = false;
                          });
                        },
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _saveVoucherInfo,
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Save Changes'),
                      ),
                    ],
                  )
                ],
              ),
            )
          ],

          if (!_isEditingVoucherInfo)...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                _hydrateVoucherInfoForm();
                setState(() {
                  _isEditingVoucherInfo = true;
                });
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVoucherLinesTab(AccountingVoucherDetailsProvider provider) {
    final details = provider.voucherDetails;
    if (details == null) return const SizedBox.shrink();
    final lines = provider.filteredVoucherLines;

    return RefreshIndicator(
      onRefresh: () async {
        await _refresh();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          textFormField(
            context: context,
            controller: _linesSearchController,
            hint: 'Account, cost centre, description',
            prefixIcon: const Icon(Icons.search_rounded),
            suffix: _linesSearchController.text.isNotEmpty
                ? IconButton(
              onPressed: () {
                _linesSearchController.clear();
                provider.setVoucherLinesSearchText('');
                setState(() {});
              },
              icon: const Icon(Icons.close_rounded),
            )
                : null,
            onChanged: (value) {
              provider.setVoucherLinesSearchText(value!);
              setState(() {});
            },
          ),
          const SizedBox(height: 16),
          if (lines.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: Text('No lines found')),
            )
          else
            ...lines.map((l) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${l.accountName} (Code: ${l.accountCode})'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text('Cost Center: ${l.costCenterName}'),
                      if (l.description.isNotEmpty) Text('Description: ${l.description}'),
                      const SizedBox(height: 4),
                      Text('Debit: ${l.debit?.toStringAsFixed(2)}   Credit: ${l.credit?.toStringAsFixed(2)}'),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit',
                        onPressed: () => _showEditLineDialog(line: l),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        onPressed: () => _confirmDeleteLine(lineUuid: l.uuid),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Add New Line', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SearchFilterDropdown(
                          isDense: false,
                          label: 'Account',
                          isRequired: true,
                          icon: Icons.account_balance_wallet_outlined,
                          defaultValue: 'Select Account',
                          selectedValue: null,
                          values: provider.companyVoucherAccountsFromUtils.map((a) => _accountLabel(a)).toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              _newLineAccountId = _accountIdFromLabel(provider, value);
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SearchFilterDropdown(
                          isDense: false,
                          label: 'Cost Center',
                          isRequired: true,
                          icon: Icons.apartment_rounded,
                          defaultValue: 'Select Cost Center',
                          selectedValue: null,
                          values: provider.companyVoucherCostCentersFromUtils.map((c) => _costCenterLabel(c)).toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() {
                              _newLineCostCenterId = _costCenterIdFromLabel(provider, value);
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _newLineDescriptionController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: textFormField(
                          context: context,
                          controller: _newLineDebitController,
                          label: 'Debit',
                          textInputType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: textFormField(
                          context: context,
                          controller: _newLineCreditController,
                          label: 'Credit',
                          textInputType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: _addNewLine,
                        child: const Text('Add'),
                      )
                    ],
                  ),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color bg = Colors.grey;
    if (s.contains('approved')) bg = Colors.green;
    if (s.contains('rejected')) bg = Colors.red;
    if (s.contains('pending')) bg = Colors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg.withOpacity(0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(status, style: TextStyle(color: bg)),
    );
  }

  Widget _buildSignatoriesTab(AccountingVoucherDetailsProvider provider) {
    final details = provider.voucherDetails;
    if (details == null) return const SizedBox.shrink();

    final layers = details.signatoryDetails.keys.toList()..sort();

    return RefreshIndicator(
      onRefresh: () async {
        await _refresh();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Signatories', style: Theme.of(context).textTheme.titleMedium),
              ),
              Text('${layers.length}/${layers.length} layers', style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: 16),
          ...layers.map((layerNo) {
            final entries = details.signatoryDetails[layerNo] ?? const [];
            final layerStatus = entries.isEmpty ? '' : entries.first.layerFinalStatus;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Layer $layerNo  ·  ${entries.length} approvers', style: Theme.of(context).textTheme.titleSmall),
                        ),
                        if (layerStatus.isNotEmpty) _statusChip(layerStatus),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...entries.map((e) {
                      final approver = e.sequenceApproverInformation;
                      final st = e.status;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(approver.fullName, style: Theme.of(context).textTheme.bodyMedium),
                                  Text('ID: ${approver.id}', style: Theme.of(context).textTheme.labelLarge),
                                  if (approver.comments.isNotEmpty) Text('Comment: ${approver.comments}', style: Theme.of(context).textTheme.labelLarge),
                                ],
                              ),
                            ),
                            _statusChip(st),
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              tooltip: 'More',
                              onSelected: (_) {},
                              itemBuilder: (context) => const [
                                PopupMenuItem(value: 'history', child: Text('View history')),
                              ],
                              child: const Padding(
                                padding: EdgeInsets.all(8),
                                child: Icon(Icons.more_vert_rounded),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (entries.isNotEmpty) ...[
                      const Divider(),
                      Text(entries.first.actionAt, style: Theme.of(context).textTheme.labelLarge),
                    ]
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DefaultTabController(
          length: 3,
          child: Consumer<AccountingVoucherDetailsProvider>(
            builder: (context, provider, _) {
              final voucherDetails = provider.voucherDetails;
              return NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) => [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    leading: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      onPressed: () {
                        AppRoutes.navigatorKey.currentState?.pop();
                      },
                    ),
                    title: 'Voucher Details',
                    subtitle: voucherDetails?.voucherNumber,
                    actions: [
                      PopupMenuButton<String>(
                        tooltip: 'More',
                        onSelected: (value) async {
                          if (value == 'export') {
                            final details = provider.voucherDetails;
                            if (details == null) return;
                            await provider.exportVoucherPdf(voucherUuid: details.uuid, voucherNumber: details.voucherNumber);
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(value: 'export', child: Text('Export')),
                          if (provider.canResubmit)...[
                            PopupMenuItem(value: 'resubmit', child: Text('Resubmit')),
                          ],
                        ],
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.more_vert_rounded),
                        ),
                      ),
                    ],
                    appBarBottomWidget: const PreferredSize(
                      preferredSize: Size.fromHeight(kToolbarHeight - 14),
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        tabs: [
                          TabHeader(title: "Voucher Information", icon: Icons.info_outline_rounded),
                          TabHeader(title: "Voucher Lines", icon: Icons.list_rounded),
                          TabHeader(title: "Signatories", icon: Icons.groups_rounded),
                        ],
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    _buildVoucherInformationTab(provider),
                    _buildVoucherLinesTab(provider),
                    _buildSignatoriesTab(provider),
                  ],
                ),
              );
            }
          )
      ),
    );
  }
}


