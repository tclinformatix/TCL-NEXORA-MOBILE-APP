import 'dart:developer';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';

import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/bullet_list.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/show_toast_message.dart';

enum AccountingConfigurationFxRateFormMode { create, edit, view }

class AccountingConfigurationFxRateFormModal extends StatefulWidget {
  final AccountingConfigurationFxRateFormMode mode;
  final FxRateModel? initialFxRate;
  final String companyUuid;
  final List<CurrencyModel> currencies;

  const AccountingConfigurationFxRateFormModal({super.key, required this.mode, this.initialFxRate, required this.currencies, required this.companyUuid});

  @override
  State<AccountingConfigurationFxRateFormModal> createState() => _AccountingConfigurationFxRateFormModalState();
}

class _AccountingConfigurationFxRateFormModalState extends State<AccountingConfigurationFxRateFormModal> {
  final GlobalKey<FormState> fxRateFormKey = GlobalKey<FormState>();

  final TextEditingController _rateController = TextEditingController();
  CurrencyModel? initialFromCurrency;
  CurrencyModel? initialToCurrency;
  CurrencyModel? selectedFromCurrency;
  CurrencyModel? selectedToCurrency;


  @override
  void initState() {
    _rateController.text = widget.initialFxRate?.rate ?? '';
    initialFromCurrency = widget.currencies.where((element) => element.code == widget.initialFxRate?.fromCurrencyCode).firstOrNull;
    initialToCurrency = widget.currencies.where((element) => element.code == widget.initialFxRate?.toCurrencyCode).firstOrNull;
    selectedFromCurrency = initialFromCurrency;
    selectedToCurrency = initialToCurrency;
    super.initState();
  }

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.mode == AccountingConfigurationFxRateFormMode.create ?
    'Add FX Rate' :
    widget.mode == AccountingConfigurationFxRateFormMode.edit ?
    'Edit FX Rate' : 'FX Rate Details';
    final submitLabel = widget.mode == AccountingConfigurationFxRateFormMode.create ? 'Create FX Rate' : 'Update FX Rate';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: fxRateFormKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: widget.mode == AccountingConfigurationFxRateFormMode.edit ? Icons.edit_outlined : Icons.currency_exchange_rounded,
                title: title,
                onClose: () {
                  Navigator.pop(context);
                }
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    SearchableDropdown(
                      isDense: false,
                      enabled: widget.mode == AccountingConfigurationFxRateFormMode.create,
                      label: 'From Currency',
                      defaultValue: widget.mode == AccountingConfigurationFxRateFormMode.create ? 'Select currency'
                          : initialFromCurrency != null ? "${initialFromCurrency?.code} - ${initialFromCurrency?.name}" : "",
                      selectedValue: selectedFromCurrency != null && widget.mode != AccountingConfigurationFxRateFormMode.create
                          ? "${selectedFromCurrency?.code} - ${selectedFromCurrency?.name}" : null,
                      onChanged: (value) {
                        setState(() {
                          selectedFromCurrency = widget.currencies.where((element) => value == "${element.code} - ${element.name}").firstOrNull;
                        });
                      },
                      values: widget.mode == AccountingConfigurationFxRateFormMode.create ?
                      widget.currencies.map((e) => "${e.code} - ${e.name}").toList() : [],
                    ),
                    if (widget.mode == AccountingConfigurationFxRateFormMode.edit) ...[
                      Text(
                        "Currencies cannot be changed after creation",
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    const SizedBox(height: 16),

                    SearchableDropdown(
                      isDense: false,
                      enabled: widget.mode == AccountingConfigurationFxRateFormMode.create,
                      label: 'To Currency',
                      defaultValue: widget.mode == AccountingConfigurationFxRateFormMode.create ? 'Select currency'
                          : initialToCurrency != null ? "${initialToCurrency?.code} - ${initialToCurrency?.name}" : "",
                      selectedValue: selectedToCurrency != null && widget.mode != AccountingConfigurationFxRateFormMode.create
                          ? "${selectedToCurrency?.code} - ${selectedToCurrency?.name}" : null,
                      onChanged: (value) {
                        setState(() {
                          selectedToCurrency = widget.currencies.where((element) => value == "${element.code} - ${element.name}").firstOrNull;
                        });
                      },
                      values: widget.mode == AccountingConfigurationFxRateFormMode.create ?
                      widget.currencies.map((e) => "${e.code} - ${e.name}").toList() : [],
                    ),
                    if (widget.mode == AccountingConfigurationFxRateFormMode.edit) ...[
                      Text(
                        "Currencies cannot be changed after creation",
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    const SizedBox(height: 16),

                    CustomTextFormField(
                      autoValidateMode: AutovalidateMode.onUnfocus,
                      isRequired: true,
                      isReadOnly: widget.mode == AccountingConfigurationFxRateFormMode.view,
                      label: "Exchange Rate",
                      hint: "e.g., 1.25",
                      controller: _rateController,
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "This field is required";
                        }
                        final rate = double.tryParse(value);
                        if (rate == null || rate <= 0) {
                          return "Enter a rate above zero";
                        }
                        return null;
                      }
                    ),
                    Text(
                      "How much 1 unit of \"From\" currency equals in \"To\" currency",
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    const SizedBox(height: 24),

                    if (double.tryParse(_rateController.text) != null && selectedFromCurrency != null && selectedToCurrency != null)...[
                      _RateBreakdownCard(
                        fromCurrencyCode: selectedFromCurrency?.code ?? '',
                        toCurrencyCode: selectedToCurrency?.code ?? '',
                        rate: double.parse(_rateController.text),
                      ),

                      const SizedBox(height: 16),
                    ],

                    const _FxRateGuidelines(
                      title: "Guidelines",
                      items: [
                        "Exchange rates are recorded with current date automatically",
                        "Enter how much 1 unit of source currency equals in target currency",
                        "Use at least 4 decimal places for accuracy",
                        "Historical rates are preserved for reporting",
                        "Once created, currencies cannot be changed (create new rate instead)"
                      ],
                    ),
                  ]
                ),
              ),

              if (widget.mode != AccountingConfigurationFxRateFormMode.view) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          if (fxRateFormKey.currentState != null) {
                            final ok = fxRateFormKey.currentState!.validate();
                            if (!ok) return;
                          }
                          if (selectedFromCurrency == null || selectedToCurrency == null) {
                            CustomToast.showToast('Select both currencies', type: ToastType.error);
                            return;
                          }

                          // prepare data and return
                          FxRateModel fxRate = FxRateModel(
                            id: widget.initialFxRate?.id ?? '',
                            companyUuid: widget.companyUuid,
                            fromCurrencyId: selectedFromCurrency!.id,
                            toCurrencyId: selectedToCurrency!.id,
                            fromCurrencyCode: selectedFromCurrency!.code,
                            toCurrencyCode: selectedToCurrency!.code,
                            rate: _rateController.text,
                            date: DateTime.now(),
                          );

                          log(fxRate.toJson().toString(), name: 'AccountingConfigurationFxRateFormModal.submit');

                          Navigator.pop(context, fxRate);
                        },
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: Text(submitLabel),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RateBreakdownCard extends StatelessWidget {
  final String fromCurrencyCode;
  final String toCurrencyCode;
  final double rate;
  const _RateBreakdownCard({required this.fromCurrencyCode, required this.toCurrencyCode, required this.rate});

  @override
  Widget build(BuildContext context) {
    const instructionsColor = Colors.teal;
    final textColor = Theme.of(context).brightness == Brightness.dark ? instructionsColor.shade200 : instructionsColor.shade800;
    return Container(
      decoration: ShapeDecoration(
        color: instructionsColor.withAlpha(50),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RateDetail(
            title: "Forward Rate",
            detail: "1 $fromCurrencyCode = $rate $toCurrencyCode",
            color: textColor,
          ),

          const SizedBox(height: 8),

          _RateDetail(
            title: "Reverse Rate",
            detail: "1 $toCurrencyCode = ${1/rate} $fromCurrencyCode",
            color: textColor,
          ),
        ],
      ),
    );
  }
}

class _RateDetail extends StatelessWidget {
  final String title;
  final String detail;
  final Color color;
  const _RateDetail({required this.title, required this.detail, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.compare_arrows_rounded, size: 20, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              text: "$title: ",
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
              children: [
                TextSpan(
                  text: detail,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: color,
                  ),
                )
              ]
            ),
          ),
        ),
      ],
    );
  }
}


class _FxRateGuidelines extends StatelessWidget {
  final String title;
  final List<String> items;
  const _FxRateGuidelines({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    const instructionsColor = Colors.teal;
    final textColor = Theme.of(context).brightness == Brightness.dark ? instructionsColor.shade200 : instructionsColor.shade800;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: instructionsColor.withAlpha(50),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 20, color: textColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          BulletList(items: items, color: textColor, indent: 12),
        ],
      ),
    );
  }
}
