import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/widgets/general/bullet_list.dart';
import 'package:provider/provider.dart';

import '../../models/accounting/configuration/currency_model.dart';
import '../../widgets/forms/text_form_field.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';

enum AccountingConfigurationCurrencyFormMode { create, edit, view }

class AccountingConfigCurrencyFormModal extends StatefulWidget {
  final AccountingConfigurationCurrencyFormMode mode;
  final CurrencyModel? initialCurrency;

  const AccountingConfigCurrencyFormModal({super.key, required this.mode, this.initialCurrency});

  @override
  State<AccountingConfigCurrencyFormModal> createState() => _AccountingConfigCurrencyFormModalState();
}

class _AccountingConfigCurrencyFormModalState extends State<AccountingConfigCurrencyFormModal> {
  final GlobalKey<FormState> currencyFormKey = GlobalKey<FormState>();

  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _symbolController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _precisionController = TextEditingController();

  @override
  void initState() {
    _codeController.text = widget.initialCurrency?.code ?? '';
    _symbolController.text = widget.initialCurrency?.symbol ?? '';
    _nameController.text = widget.initialCurrency?.name ?? '';
    _precisionController.text = widget.initialCurrency?.precision != null ? widget.initialCurrency!.precision.toString() : '2';
    super.initState();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _symbolController.dispose();
    _nameController.dispose();
    _precisionController.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final title = widget.mode == AccountingConfigurationCurrencyFormMode.create ?
    'Add Currency' :
    widget.mode == AccountingConfigurationCurrencyFormMode.edit ?
    'Edit Currency' : 'Currency Details';
    final submitLabel = widget.mode == AccountingConfigurationCurrencyFormMode.create ? 'Create Currency' : 'Update Currency';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: Form(
          key: currencyFormKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: widget.mode == AccountingConfigurationCurrencyFormMode.edit ? Icons.edit_outlined : Icons.attach_money_rounded,
                title: title,
                onClose: () {
                  Navigator.pop(context);
                }
              ),

              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    textFormField(
                      autoValidateMode: AutovalidateMode.onUnfocus,
                      context: context,
                      isRequired: true,
                      isReadOnly: widget.mode != AccountingConfigurationCurrencyFormMode.create,
                      label: "Currency Code",
                      hint: "e.g., USD, BDT, EUR",
                      controller: _codeController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "This field is required";
                        }
                        return null;
                      }
                    ),
                    if (widget.mode == AccountingConfigurationCurrencyFormMode.edit) ...[
                      Text(
                        "Currency code cannot be changed after creation",
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],

                    const SizedBox(height: 16),

                    textFormField(
                      autoValidateMode: AutovalidateMode.onUnfocus,
                      context: context,
                      isRequired: true,
                      isReadOnly: widget.mode == AccountingConfigurationCurrencyFormMode.view,
                      label: "Currency Symbol",
                      hint: "e.g., \$, ৳, €",
                      controller: _symbolController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "This field is required";
                        }
                        return null;
                      }
                    ),

                    const SizedBox(height: 16),

                    textFormField(
                      autoValidateMode: AutovalidateMode.onUnfocus,
                      context: context,
                      isRequired: true,
                      isReadOnly: widget.mode == AccountingConfigurationCurrencyFormMode.view,
                      label: "Currency Name",
                      hint: "e.g., US Dollar, Bangladeshi Taka",
                      controller: _nameController,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "This field is required";
                        }
                        return null;
                      }
                    ),

                    const SizedBox(height: 16),

                    textFormField(
                        autoValidateMode: AutovalidateMode.onUnfocus,
                        context: context,
                        isRequired: true,
                        isReadOnly: widget.mode == AccountingConfigurationCurrencyFormMode.view,
                        textInputType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        label: "Precision",
                        controller: _precisionController,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return "This field is required";
                          }
                          return null;
                        }
                    ),
                    Text(
                      "Number of decimal places",
                      style: Theme.of(context).textTheme.labelLarge,
                    ),

                    const SizedBox(height: 24),

                    const _CurrencyGuidelines(
                      title: "Currency Guidelines",
                      items: [
                        "Currency code should follow ISO 4217 standard (e.g., USD, EUR, BDT)",
                        "Code must be unique within the company",
                        "Precision determines decimal places for amounts (typically 2)",
                        "Once created, the currency code cannot be modified"
                      ],
                    ),
                  ],
                ),
              ),

              if (widget.mode != AccountingConfigurationCurrencyFormMode.view) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          if (currencyFormKey.currentState != null) {
                            final ok = currencyFormKey.currentState!.validate();
                            if (!ok) return;
                          }

                          final currency = CurrencyModel(
                            id: widget.initialCurrency?.id ?? -1,
                            companyUuid: widget.initialCurrency?.companyUuid ?? context.read<AccountingConfigurationProvider>().selectedCompanyUuid ?? '',
                            code: _codeController.text,
                            name: _nameController.text,
                            symbol: _symbolController.text,
                            precision: int.tryParse(_precisionController.text) ?? 2,
                          );

                          log(currency.toJson().toString(), name: 'AccountingConfigCurrencyFormModal.submit');

                          Navigator.pop(context, currency);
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

class _CurrencyGuidelines extends StatelessWidget {
  final String title;
  final List<String> items;
  const _CurrencyGuidelines({required this.title, required this.items});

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
