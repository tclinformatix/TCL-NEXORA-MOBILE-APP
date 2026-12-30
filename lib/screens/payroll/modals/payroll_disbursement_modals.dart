import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/payrollProviders/payroll_disbursement_settings_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';

/// "Disbursement Defaults": what the disburse modal opens on. They are
/// defaults, not rules — everything is changeable when a batch is actually
/// paid, except "let a disburser override", which is the company saying
/// whether the override is offered at all.
///
/// Opened from the Payroll Settings screen, which loads
/// [PayrollDisbursementSettingsProvider] for the company first. [canSave] is
/// `create` for a company that was never configured and `update` for one that
/// was (the backend guards the two writes separately).
class PayrollDisbursementDefaultsSheet extends StatelessWidget {
  final String companyName;
  final bool canCreate;
  final bool canUpdate;

  const PayrollDisbursementDefaultsSheet({
    super.key,
    required this.companyName,
    required this.canCreate,
    required this.canUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementSettingsProvider>();
    final settings = provider.settings;
    final theme = Theme.of(context);

    final Widget body;
    if (provider.settingsStatus == DataUiStatus.error) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Text(
              provider.settingsError ??
                  'Failed to load the disbursement defaults',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                final companyId = provider.companyId;
                if (companyId != null) provider.load(companyId);
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    } else if (settings == null ||
        provider.settingsStatus != DataUiStatus.loaded) {
      body = const SizedBox(
        height: 320,
        child: GenericSkeletonLoader(itemCount: 3, itemHeight: 90),
      );
    } else {
      body = _DisbursementForm(
        key: ValueKey(settings.id ?? 'unconfigured'),
        companyName: companyName,
        settings: settings,
        canSave: settings.configured ? canUpdate : canCreate,
      );
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Disbursement Defaults',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(top: 12),
              sliver: SliverToBoxAdapter(child: body),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisbursementForm extends StatefulWidget {
  final String companyName;
  final PayrollDisbursementSettingsModel settings;
  final bool canSave;

  const _DisbursementForm({
    super.key,
    required this.companyName,
    required this.settings,
    required this.canSave,
  });

  @override
  State<_DisbursementForm> createState() => _DisbursementFormState();
}

class _DisbursementFormState extends State<_DisbursementForm> {
  final _methodSearch = TextEditingController();
  final _bankSearch = TextEditingController();
  final _cashSearch = TextEditingController();
  final _templateSearch = TextEditingController();
  late final TextEditingController _patternController;

  late String _method;
  late String _bankAccountId;
  late String _cashAccountId;
  late int? _templateId;
  late bool _allowOverride;
  late bool _followsApproval;

  @override
  void initState() {
    super.initState();
    final s = widget.settings;
    _method = s.defaultPaymentMethod;
    _bankAccountId = s.defaultErpBankAccountId;
    _cashAccountId = s.defaultCashAccountId;
    _templateId = s.defaultAdviceTemplate;
    _allowOverride = s.allowMethodOverride;
    _followsApproval = s.bankAdviceFollowsApproval;
    _patternController = TextEditingController(text: s.bankAdviceRefPattern);
    _patternController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _methodSearch.dispose();
    _bankSearch.dispose();
    _cashSearch.dispose();
    _templateSearch.dispose();
    _patternController.dispose();
    super.dispose();
  }

  bool get _isDirty {
    final s = widget.settings;
    return _method != s.defaultPaymentMethod ||
        _bankAccountId != s.defaultErpBankAccountId ||
        _cashAccountId != s.defaultCashAccountId ||
        _templateId != s.defaultAdviceTemplate ||
        _allowOverride != s.allowMethodOverride ||
        _followsApproval != s.bankAdviceFollowsApproval ||
        _patternController.text.trim() != s.bankAdviceRefPattern;
  }

  Future<void> _save() async {
    final provider = context.read<PayrollDisbursementSettingsProvider>();
    final saved = await provider.save({
      'default_payment_method': _method,
      // Blank is not "unset": it uses the ERP payroll accounting config.
      'default_erp_bank_account_id': _bankAccountId,
      'default_cash_account_id': _cashAccountId,
      'allow_method_override': _allowOverride,
      'bank_advice_follows_approval': _followsApproval,
      'bank_advice_ref_pattern': _patternController.text.trim(),
      // A blank layout posts null, where the FK wants it.
      'default_advice_template': _templateId,
    });
    if (saved && mounted) Navigator.pop(context, true);
  }

  Widget _help(String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );

  Widget _loadError(String? message, VoidCallback onRetry) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: AppTheme.dangerColor),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementSettingsProvider>();
    final settings = widget.settings;
    final enabled = widget.canSave && !provider.saving;

    // A saved account / layout the lists did not return (the list failed, or it
    // was since removed) still has to show, or the field would look empty while
    // the form went on holding — and re-posting — the id.
    final bankItems = [...provider.bankAccounts];
    if (_bankAccountId.isNotEmpty &&
        !bankItems.any((a) => a.id == _bankAccountId)) {
      bankItems.insert(
        0,
        SalaryAdvanceErpBankAccountModel(
          id: _bankAccountId,
          bankName: 'Saved account',
          accountNumber: _bankAccountId,
          isDefault: false,
        ),
      );
    }
    final cashItems = [...provider.cashAccounts];
    if (_cashAccountId.isNotEmpty &&
        !cashItems.any((a) => a.id == _cashAccountId)) {
      cashItems.insert(
        0,
        SalaryAdvanceErpCashAccountModel(
          id: _cashAccountId,
          code: _cashAccountId,
          name: 'Saved account',
          isDefault: false,
        ),
      );
    }
    final templateItems = [...provider.templates];
    if (_templateId != null && !templateItems.any((t) => t.id == _templateId)) {
      templateItems.insert(
        0,
        PayrollBankAdviceTemplateOption(
          id: _templateId!,
          name: settings.defaultAdviceTemplateName.isEmpty
              ? 'Saved layout'
              : settings.defaultAdviceTemplateName,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'What the disburse modal opens on for ${widget.companyName}. '
          'Everything here is changeable when a batch is actually paid.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (!settings.configured) ...[
          const SizedBox(height: 12),
          const _InfoBanner(
            icon: Icons.info_outline_rounded,
            text:
                'This company has never been configured — the values below are '
                'the defaults already in effect. Saving records them explicitly.',
          ),
        ],
        if (!widget.canSave) ...[
          const SizedBox(height: 12),
          const _InfoBanner(
            icon: Icons.lock_outline_rounded,
            text: 'You can view these defaults but not change them.',
          ),
        ],
        const SizedBox(height: 16),

        SearchableDropdown(
          isDense: false,
          isRequired: true,
          enabled: enabled,
          label: 'Default Payment Method',
          defaultValue: 'Select a method',
          selectedValue: payrollDisbursementMethodLabel(_method),
          values: [for (final m in payrollDisbursementMethods) m.label],
          searchController: _methodSearch,
          filterLocally: true,
          onChanged: (value) {
            if (value == null) return;
            for (final m in payrollDisbursementMethods) {
              if (m.label == value) setState(() => _method = m.value);
            }
            _methodSearch.clear();
          },
        ),
        _help(
          _method == payrollDisbursementPerEmployee
              ? 'Each person is paid the way their own payment method says — '
                    'what payroll does today.'
              : 'Every employee in a batch is paid this way unless overridden.',
        ),
        const SizedBox(height: 16),

        EntityFilterDropdown<SalaryAdvanceErpBankAccountModel>(
          label: 'Default Bank Account',
          icon: Icons.account_balance_rounded,
          defaultValue: 'Whatever ERP accounting already says',
          enabled: enabled,
          isLoading: provider.bankAccountsStatus == DataUiStatus.loading,
          items: bankItems,
          displayText: (a) => a.displayName,
          idOf: (a) => a.id,
          selectedId: _bankAccountId.isEmpty ? null : _bankAccountId,
          searchController: _bankSearch,
          filterLocally: true,
          onChanged: (id) {
            setState(() => _bankAccountId = (id as String?) ?? '');
            _bankSearch.clear();
          },
        ),
        _loadError(provider.bankAccountsError, provider.retryBankAccounts),
        _help(
          'Blank is not "unset" — it uses the account on the ERP payroll '
          'accounting config.',
        ),
        const SizedBox(height: 16),

        EntityFilterDropdown<SalaryAdvanceErpCashAccountModel>(
          label: 'Default Cash Account',
          icon: Icons.payments_outlined,
          defaultValue: 'Whatever ERP accounting already says',
          enabled: enabled,
          isLoading: provider.cashAccountsStatus == DataUiStatus.loading,
          items: cashItems,
          displayText: (a) => a.displayName,
          idOf: (a) => a.id,
          selectedId: _cashAccountId.isEmpty ? null : _cashAccountId,
          searchController: _cashSearch,
          filterLocally: true,
          onChanged: (id) {
            setState(() => _cashAccountId = (id as String?) ?? '');
            _cashSearch.clear();
          },
        ),
        _loadError(provider.cashAccountsError, provider.retryCashAccounts),
        const SizedBox(height: 16),

        EntityFilterDropdown<PayrollBankAdviceTemplateOption>(
          label: 'Default Bank Advice Layout',
          icon: Icons.description_outlined,
          defaultValue: 'The company default layout',
          enabled: enabled,
          items: templateItems,
          displayText: (t) => t.label,
          idOf: (t) => t.id,
          selectedId: _templateId,
          searchController: _templateSearch,
          filterLocally: true,
          onChanged: (id) {
            setState(() => _templateId = id as int?);
            _templateSearch.clear();
          },
        ),
        if (provider.templatesError != null)
          _help(provider.templatesError!)
        else if (provider.templates.isEmpty)
          _help('No bank advice templates yet.'),
        const SizedBox(height: 16),

        CustomTextFormField(
          label: 'Bank Advice Reference Pattern',
          hint:
              '{company_short}/{bank_short}/SALARY/{fiscal_year}/{serial:04d}',
          controller: _patternController,
          enabled: enabled,
          textStyle: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
          maxLines: 1,
        ),
        _help(
          'Available: ${payrollBankAdviceRefPlaceholders.map((k) => '{$k}').join(' ')}. '
          'The number is what the bank quotes back, so it is worth matching '
          'the format they already receive. Last issued: '
          '${settings.bankAdviceSerial}.',
        ),
        const SizedBox(height: 8),

        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _allowOverride,
          onChanged: enabled
              ? (value) => setState(() => _allowOverride = value)
              : null,
          title: const Text('Let a disburser override the method and account'),
          subtitle: Text(
            'Off forces every payment through the defaults above, for the batch '
            'and for individual employees within it. A batch that tries to '
            'override is refused rather than quietly corrected.',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _followsApproval,
          onChanged: enabled
              ? (value) => setState(() => _followsApproval = value)
              : null,
          title: const Text(
            'Bank advice covers only employees approved as bank',
          ),
          subtitle: Text(
            'On keeps a bank advice to the bank and cash split fixed when the '
            'payroll run was approved: someone approved as cash stays off it, '
            'even if their bank details are added later. Off allows anyone who '
            'has a bank account when the advice is generated.',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),

        const Divider(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(widget.canSave ? 'Cancel' : 'Close'),
            ),
            if (widget.canSave) ...[
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _isDirty && !provider.saving ? _save : null,
                icon: provider.saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: const Text('Save Defaults'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoBanner({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Icon(icon, size: 18),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}
