import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_voucher_repository.dart';
import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';
import 'package:nexora/models/accounting_voucher_type_models.dart';
import 'package:nexora/models/accounting_voucher_management_models.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/widgets/sections/signatory_details_section.dart';
import 'package:provider/provider.dart';

import '../../models/accounting_config_fiscal_models.dart';
import '../../models/accounting_voucher_management_models.dart';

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

  final Map<String, bool> _editingLineUuids = {};
  final Map<String, TextEditingController> _lineDescControllers = {};
  final Map<String, TextEditingController> _lineDebitControllers = {};
  final Map<String, TextEditingController> _lineCreditControllers = {};
  final Map<String, int?> _lineEditingAccountIds = {};
  final Map<String, String?> _lineEditingCostCenterIds = {};

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _refresh();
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
    for (final c in _lineDescControllers.values) {
      c.dispose();
    }
    for (final c in _lineDebitControllers.values) {
      c.dispose();
    }
    for (final c in _lineCreditControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  _refresh() async {
    await context.read<AccountingVoucherDetailsProvider>().checkActionPermissions(context: context);
    if (!mounted) return;
    await context.read<AccountingVoucherDetailsProvider>().fetchVoucherEntryById(voucherUuid: widget.voucherUuid);
    if (!mounted) return;
    await context.read<AccountingVoucherDetailsProvider>().fetchUtils();
    if (!mounted) return;
    await context.read<AccountingVoucherDetailsProvider>().fetchCanResubmit(voucherUuid: widget.voucherUuid);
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

  void _startInlineEdit({required VoucherLineModel line, required AccountingVoucherDetailsProvider provider}) {
    _editingLineUuids[line.uuid] = true;
    _lineEditingAccountIds[line.uuid] = line.accountNumber;
    _lineEditingCostCenterIds[line.uuid] = line.costCenter;
    _lineDescControllers[line.uuid] = TextEditingController(text: line.description);
    _lineDebitControllers[line.uuid] = TextEditingController(text: line.debit?.toStringAsFixed(2) ?? '');
    _lineCreditControllers[line.uuid] = TextEditingController(text: line.credit?.toStringAsFixed(2) ?? '');
    setState(() {});
  }

  Future<void> _saveInlineEdit({required VoucherLineModel line, required AccountingVoucherDetailsProvider provider}) async {
    final debit = double.tryParse(_lineDebitControllers[line.uuid]?.text.trim() ?? '');
    final credit = double.tryParse(_lineCreditControllers[line.uuid]?.text.trim() ?? '');
    await provider.updateVoucherLine(
      voucherUuid: provider.voucherDetails!.uuid,
      voucherLineUuid: line.uuid,
      accountId: _lineEditingAccountIds[line.uuid],
      costCenterId: _lineEditingCostCenterIds[line.uuid],
      debit: debit,
      credit: credit,
      description: (_lineDescControllers[line.uuid]?.text.trim().isEmpty ?? true) ? null : _lineDescControllers[line.uuid]?.text.trim(),
    );
    _cancelInlineEdit(uuid: line.uuid);
  }

  void _cancelInlineEdit({required String uuid}) {
    _editingLineUuids.remove(uuid);
    _lineEditingAccountIds.remove(uuid);
    _lineEditingCostCenterIds.remove(uuid);
    _lineDescControllers[uuid]?.dispose();
    _lineDescControllers.remove(uuid);
    _lineDebitControllers[uuid]?.dispose();
    _lineDebitControllers.remove(uuid);
    _lineCreditControllers[uuid]?.dispose();
    _lineCreditControllers.remove(uuid);
    setState(() {});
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
                  spacing: 12,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitleValueText(title: 'Voucher No: ', value: details.voucherNumber),

                    TitleValueText(title: 'Voucher Type: ', value: details.voucherTypeName),

                    TitleValueText(title: 'Period: ', value: details.periodName),

                    TitleValueText(title: 'Voucher Date: ', value: DateFormat('yyyy-MM-dd').format(details.date)),

                    TitleValueText(title: 'Reference: ', value: details.reference.isEmpty ? 'N/A' : details.reference),

                    TitleValueText(title: 'Narration: ', value: details.narration.isEmpty ? 'N/A' : details.narration),

                    TitleValueText(
                      title: 'Status: ',
                      widgetValue: SolidColorChip(label: details.status, color: AppTheme.secondaryColor),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Form(
              key: _voucherInfoFormKey,
              child: Column(
                spacing: 16,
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

                  textFormField(
                    context: context,
                    controller: _referenceController,
                    label: 'Reference',
                    hint: 'e.g., INV-2024-001',
                  ),

                  textFormField(
                    context: context,
                    controller: _narrationController,
                    label: 'Narration',
                    hint: 'Description or notes..',
                    maxLines: 6,
                    minLines: 1,
                  ),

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

          if (!_isEditingVoucherInfo && provider.hasEditPermission && details.status == 'DRAFT')...[ 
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
          if (lines.isNotEmpty)...lines.map((l) => _buildLineCard(line: l, provider: provider)),

          if (provider.hasCreatePermission && details.status == 'DRAFT')...[
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Add New Line', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 12),
                    SearchFilterDropdown(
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

                    const SizedBox(height: 12),

                    SearchFilterDropdown(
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

                    const SizedBox(height: 12),
                    textFormField(
                        context: context,
                        controller: _newLineDescriptionController,
                        label: 'Description',
                        hint: 'Description',
                        maxLines: 4,
                        minLines: 1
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
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: textFormField(
                            context: context,
                            controller: _newLineCreditController,
                            label: 'Credit',
                            textInputType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _addNewLine,
                        child: const Text('Add'),
                      ),
                    )
                  ],
                ),
              ),
            )
          ],

        ],
      ),
    );
  }

  Widget _buildLineCard({required VoucherLineModel line, required AccountingVoucherDetailsProvider provider}) {
    final isEditing = _editingLineUuids[line.uuid] == true;

    if (isEditing) {
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Edit Line', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 12),
              SearchFilterDropdown(
                isDense: false,
                label: 'Account',
                isRequired: true,
                icon: Icons.account_balance_wallet_outlined,
                defaultValue: provider.companyVoucherAccountsFromUtils.isEmpty
                    ? 'No accounts'
                    : (_accountLabel(provider.companyVoucherAccountsFromUtils.first)),
                selectedValue: _accountLabelById(provider, _lineEditingAccountIds[line.uuid]),
                values: provider.companyVoucherAccountsFromUtils.map((a) => _accountLabel(a)).toList(),
                onChanged: (value) {
                  if (value == null) return;
                  _lineEditingAccountIds[line.uuid] = _accountIdFromLabel(provider, value);
                  setState(() {});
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
                selectedValue: _costCenterLabelById(provider, _lineEditingCostCenterIds[line.uuid]),
                values: provider.companyVoucherCostCentersFromUtils.map((c) => _costCenterLabel(c)).toList(),
                onChanged: (value) {
                  if (value == null) return;
                  _lineEditingCostCenterIds[line.uuid] = _costCenterIdFromLabel(provider, value);
                  setState(() {});
                },
              ),
              const SizedBox(height: 12),
              textFormField(
                context: context,
                label: 'Description',
                hint: 'Description',
                controller: _lineDescControllers[line.uuid]!,
                maxLines: 4,
                minLines: 1,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: textFormField(
                      context: context,
                      controller: _lineDebitControllers[line.uuid]!,
                      label: 'Debit',
                      textInputType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: textFormField(
                      context: context,
                      controller: _lineCreditControllers[line.uuid]!,
                      label: 'Credit',
                      textInputType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton(
                    onPressed: () => _cancelInlineEdit(uuid: line.uuid),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () => _saveInlineEdit(line: line, provider: provider),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save'),
                  ),
                ],
              )
            ],
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: EdgeInsets.only(
          left:12,
          top:8,
          right: provider.voucherDetails?.status == 'DRAFT' && provider.hasEditPermission ? 0 : 12,
          bottom: 8
        ),
        title: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  GenericChip(
                    label: '${line.accountName} (${line.accountCode})',
                    labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold
                    ),
                    color: Colors.blueGrey,
                  ),
                  if (line.costCenterName.isNotEmpty)
                    GenericChip(
                      label: line.costCenterName,
                      color: AppTheme.secondaryColor,
                    ),
                ],
              ),
            ),
          ],
        ),
        subtitle: Column(
          children: [
            const SizedBox(height: 4),
            if (line.description != null && line.description!.isNotEmpty)
              IconLeadingRow(
                icon: Icons.description_outlined,
                child: TitleValueText(
                  title: 'Description',
                  value: line.description!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(127)
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Debit', style: Theme.of(context).textTheme.labelLarge),
                        Text(
                          line.debit?.toStringAsFixed(2) ?? '0.00',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold
                          ),
                        )
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Credit', style: Theme.of(context).textTheme.labelLarge),
                        Text(
                          line.credit?.toStringAsFixed(2) ?? '0.00',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold
                          ),
                        )
                      ],
                    ),
                  ),
                ],
              ),
            )
          ],
        ),
        trailing: (provider.voucherDetails?.status == 'DRAFT' && provider.hasEditPermission) ?
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            onSelected: (value) async {
              if (value == 'edit') {
                _startInlineEdit(line: line, provider: provider);
              } else if (value == 'delete') {
                await _confirmDeleteLine(lineUuid: line.uuid);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ) : null,
      ),
    );
  }

  Widget _statusChip(String status) {
    final s = status.toLowerCase();
    Color bg = Colors.grey;
    if (s.contains('approved')) bg = Colors.green;
    if (s.contains('rejected')) bg = Colors.red;
    if (s.contains('pending')) bg = Colors.orange;
    return GenericChip(
      label: status,
      color: bg,
    );
  }

  Widget _statusAvatar(String status) {
    final s = status.toLowerCase();
    Color iconColor = Colors.grey;
    IconData icon = Icons.hourglass_top_rounded;
    if (s.contains('approved')) {
      iconColor = Colors.green;
      icon = Icons.check_rounded;
    }
    if (s.contains('rejected')) {
      iconColor = Colors.red;
      icon = Icons.close_rounded;
    }
    if (s.contains('pending')) {
      iconColor = Colors.orange;
      icon = Icons.hourglass_top_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: BoxBorder.all(color: iconColor, width: 2)
      ),
      child: Icon(
        icon,
        color: iconColor,
        size: 20,
      ),
    );
  }

  Widget _buildSignatoriesTab(AccountingVoucherDetailsProvider provider) {
    final details = provider.voucherDetails;
    if (details == null) return const SizedBox.shrink();

    final signatories = details.signatoryDetails;
    final layers = signatories.keys.toList()..sort();

    return RefreshIndicator(
      onRefresh: () async {
        await _refresh();
      },
      child: SignatoryDetailsSection(
        taskType: SignatoryTaskType.journalentry,
        taskObjectId: details.uuid,
        title: "Voucher Posting Signatory",
        signatories: signatories
      ),
      // child: ListView(
      //   padding: const EdgeInsets.all(16),
      //   children: [
      //     Row(
      //       children: [
      //         Expanded(
      //           child: Text('Signatories', style: Theme.of(context).textTheme.titleMedium),
      //         ),
      //         Text('${layers.length}/${layers.length} layers', style: Theme.of(context).textTheme.labelLarge),
      //       ],
      //     ),
      //
      //     const SizedBox(height: 8),
      //
      //     ...layers.map((layerNo) {
      //       final entries = signatoryDetails[layerNo] ?? const [];
      //       final layerStatus = entries.isEmpty ? '' : entries.first.status;
      //       return Card(
      //         margin: const EdgeInsets.only(bottom: 12),
      //         child: Column(
      //           crossAxisAlignment: CrossAxisAlignment.start,
      //           children: [
      //             Container(
      //               padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      //               decoration: ShapeDecoration(
      //                 shape: const RoundedSuperellipseBorder(
      //                   borderRadius: BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
      //                 ),
      //                 color: Theme.of(context).brightness == Brightness.dark
      //                     ? Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(127)
      //                     : AppTheme.primaryColor.withAlpha(30)
      //               ),
      //               child: Row(
      //                 children: [
      //                   Expanded(
      //                     child: Text('Layer $layerNo  ·  ${entries.length} approvers', style: Theme.of(context).textTheme.titleSmall),
      //                   ),
      //                   if (layerStatus.isNotEmpty) _statusChip(layerStatus),
      //                 ],
      //               ),
      //             ),
      //
      //             ...entries.map((signatoryDetailsEntry) {
      //               final approver = signatoryDetailsEntry.sequenceApproverInformation;
      //               final signatoryDetailsEntryStatus = signatoryDetailsEntry.status;
      //               return Column(
      //                 children: [
      //                   ListTile(
      //                     contentPadding: const EdgeInsets.fromLTRB(12, 0, 0, 0),
      //                     titleAlignment: ListTileTitleAlignment.titleHeight,
      //                     shape: Border(top: BorderSide(color: Theme.of(context).colorScheme.surfaceVariant.withAlpha(127))),
      //                     leading: _statusAvatar(signatoryDetailsEntryStatus),
      //                     title: Column(
      //                       crossAxisAlignment: CrossAxisAlignment.start,
      //                       children: [
      //                         Text(approver.fullName, style: Theme.of(context).textTheme.bodyMedium),
      //                         Text('ID: ${approver.id}', style: Theme.of(context).textTheme.labelLarge),
      //                       ],
      //                     ),
      //                     subtitle: Column(
      //                       crossAxisAlignment: CrossAxisAlignment.start,
      //                       children: [
      //                         if (approver.comments.isNotEmpty)...[
      //                           Text(
      //                             'Comment: ${approver.comments}',
      //                             style: Theme.of(context).textTheme.labelLarge
      //                           ),
      //                         ],
      //
      //                         Wrap(
      //                           spacing: 8,
      //                           children: [
      //                             if (signatoryDetailsEntry.canOverride.canOverride)...[
      //                               if (layerStatus.toLowerCase() == "rejected")...[
      //                                 _signatoryActionButton(
      //                                     label: "Override Approve",
      //                                     onPressed: () {}
      //                                 ),
      //                               ]
      //                               else if (layerStatus.toLowerCase() == "approved")...[
      //                                 _signatoryActionButton(
      //                                     label: "Override Reject",
      //                                     onPressed: () {}
      //                                 ),
      //                               ]
      //                               else...[
      //                                   _signatoryActionButton(
      //                                       label: "Override Approve",
      //                                       onPressed: () {}
      //                                   ),
      //                                   _signatoryActionButton(
      //                                       label: "Override Reject",
      //                                       onPressed: () {}
      //                                   ),
      //                                 ],
      //                             ]
      //                             else if (signatoryDetailsEntry.canApprove.canAction)...[
      //                               if (layerStatus.toLowerCase() == "rejected")...[
      //                                 _signatoryActionButton(
      //                                     label: "Approve",
      //                                     onPressed: () {}
      //                                 ),
      //                               ]
      //                               else if (layerStatus.toLowerCase() == "approved")...[
      //                                 _signatoryActionButton(
      //                                     label: "Reject",
      //                                     onPressed: () {}
      //                                 ),
      //                               ]
      //                               else...[
      //                                   _signatoryActionButton(
      //                                       label: "Approve",
      //                                       onPressed: () {}
      //                                   ),
      //                                   _signatoryActionButton(
      //                                       label: "Reject",
      //                                       onPressed: () {}
      //                                   ),
      //                                 ],
      //                             ],
      //                           ],
      //                         ),
      //                       ],
      //                     ),
      //                     trailing: IconButton(
      //                       tooltip: 'View history',
      //                       onPressed: () {},
      //                       icon: const Icon(Icons.history_rounded),
      //                     ),
      //                   ),
      //
      //                 ],
      //               );
      //             }),
      //             if (entries.isNotEmpty) ...[
      //               const Divider(height: 1, thickness: 2,),
      //               Padding(
      //                 padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      //                 child: Text(entries.first.actionAt, style: Theme.of(context).textTheme.labelLarge),
      //               ),
      //             ]
      //           ],
      //         ),
      //       );
      //     }),
      //   ],
      // ),
    );
  }

  Widget _signatoryActionButton({required String label, required VoidCallback onPressed}) {
    Color bg = Colors.grey;
    if (label.toLowerCase().contains('approve')) bg = Colors.green;
    if (label.toLowerCase().contains('reject')) bg = AppTheme.dangerColor;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Colors.white
          ),
        )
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
                          final details = provider.voucherDetails;
                          if (details == null) return;
                          if (value == 'export') {
                            await provider.exportVoucherPdf(voucherUuid: details.uuid, voucherNumber: details.voucherNumber);
                          } else if (value == 'submit') {
                            await provider.submitVoucher(voucherUuid: details.uuid);
                          } else if (value == 'resubmit') {
                            await provider.resubmitVoucher(voucherUuid: details.uuid);
                          } else if (value == 'reverse') {
                            // await provider.reverseVoucher(voucherUuid: details.uuid);
                          }
                        },
                        itemBuilder: (context) => [
                          if (provider.hasExportPermission)...[
                            const PopupMenuItem(
                              value: 'export',
                              child: Text('Export')
                            ),
                          ],

                          if (voucherDetails?.status == 'DRAFT' && provider.hasSubmitPermission && !provider.canResubmit)...[
                            const PopupMenuItem(
                              value: 'submit',
                              child: Text('Submit')
                            ),
                          ],

                          if (voucherDetails?.status == 'DRAFT' && provider.hasResubmitPermission && provider.canResubmit)...[
                            const PopupMenuItem(
                              value: 'resubmit',
                              child: Text('Resubmit')
                            ),
                          ],

                          if (voucherDetails?.status == 'POSTED')...[ 
                            const PopupMenuItem(
                              value: 'reverse',
                              child: Text('Reverse')
                            ),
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

