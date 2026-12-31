import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/bullet_list.dart';
import 'package:provider/provider.dart';

import '../providers/authProviders/auth_provider.dart';
import '../providers/common_properties_provider.dart';
import '../routes/app_navigation.dart';
import '../routes/app_routes.dart';
import '../theme/app_theme.dart';
import '../utils/form_validators.dart';
import '../widgets/forms/custom_text_form_field.dart';
import '../widgets/general/custom_sliver_app_bar.dart';
import '../widgets/general/show_toast_message.dart';
import 'app_shell.dart';

/// Change Password, from the menu. With [mustChange] it is instead the step a
/// sign-in on the default password has to pass: no menu, since the user isn't
/// signed in yet, and back returns to Sign In.
class ChangePasswordScreen extends StatefulWidget {
  final bool mustChange;

  const ChangePasswordScreen({super.key, this.mustChange = false});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _PasswordCriterion {
  final String label;
  final bool Function(String value) isMet;

  const _PasswordCriterion({required this.label, required this.isMet});
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();

  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  static final List<_PasswordCriterion> _criteria = [
    _PasswordCriterion(
      label: 'At least 8 characters long',
      isMet: (value) => value.length >= 8,
    ),
    _PasswordCriterion(
      label: 'Contains uppercase letter (A-Z)',
      isMet: (value) => value.contains(RegExp(r'[A-Z]')),
    ),
    _PasswordCriterion(
      label: 'Contains lowercase letter (a-z)',
      isMet: (value) => value.contains(RegExp(r'[a-z]')),
    ),
    _PasswordCriterion(
      label: 'Contains number (0-9)',
      isMet: (value) => value.contains(RegExp(r'\d')),
    ),
    _PasswordCriterion(
      label: 'Special character (e.g. !@#\$%)',
      isMet: (value) => value.contains(RegExp(r'[^a-zA-Z0-9]')),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _newPasswordController.addListener(_onNewPasswordChanged);
    // Reached without a sign-in that asked for it: there is nothing to change.
    if (widget.mustChange &&
        !context.read<AuthProvider>().passwordChangeRequired) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _backToSignIn());
    }
  }

  void _backToSignIn() {
    if (!mounted) return;
    final authProvider = context.read<AuthProvider>();
    if (authProvider.status == AuthStatus.authenticating) return;
    authProvider.cancelPasswordChange();
    Navigator.pushReplacementNamed(context, AppRoutes.login);
  }

  /// Sets the first password, which signs the user in, and opens the app.
  Future<void> _submitRequired(AuthProvider authProvider) async {
    final success = await authProvider.changeDefaultPassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
      confirmNewPassword: _confirmPasswordController.text,
    );
    if (!mounted) return;

    if (success) {
      // Offer to save the new password before this screen is replaced.
      TextInput.finishAutofillContext();
      await context.read<CommonPropertiesProvider>().fetch(force: true);
      if (!mounted) return;
      CustomToast.showToast(
        authProvider.infoMessage ?? 'Password changed successfully',
        type: ToastType.success,
      );
      AppNavigation.launch();
      return;
    }

    CustomToast.showToast(
      authProvider.errorMessage ?? 'Failed to change password',
      type: ToastType.error,
    );
    // The sign-in lapsed, so it has to be done again.
    if (!authProvider.passwordChangeRequired) _backToSignIn();
  }

  void _onNewPasswordChanged() => setState(() {});

  @override
  void dispose() {
    _newPasswordController.removeListener(_onNewPasswordChanged);
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  int get _metCriteriaCount =>
      _criteria.where((c) => c.isMet(_newPasswordController.text)).length;

  String? _validateNewPassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Please enter a new password';
    final requiredCriteria = _criteria.take(4);
    if (requiredCriteria.any((c) => !c.isMet(text))) {
      return 'Password does not meet the minimum requirements';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) return 'Please confirm your new password';
    if (value != _newPasswordController.text) return 'Passwords do not match';
    return null;
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
    setState(() {
      _obscureCurrent = true;
      _obscureNew = true;
      _obscureConfirm = true;
    });
  }

  Future<void> _submit() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.status == AuthStatus.authenticating) return;
    if (!_formKey.currentState!.validate()) return;
    if (widget.mustChange) return _submitRequired(authProvider);

    final success = await authProvider.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
      confirmNewPassword: _confirmPasswordController.text,
    );
    if (!mounted) return;

    if (success) {
      // Before the form is cleared, so the platform sees the new password.
      TextInput.finishAutofillContext();
      CustomToast.showToast(
        authProvider.infoMessage ?? 'Password changed successfully',
        type: ToastType.success,
      );
      _resetForm();
      return;
    }

    CustomToast.showToast(
      authProvider.errorMessage ?? 'Failed to change password',
      type: ToastType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final isSubmitting = authProvider.status == AuthStatus.authenticating;

    final page = CustomScrollView(
      slivers: [
        CustomSliverAppBar(
          title: _title,
          leading: widget.mustChange
              ? IconButton(
                  tooltip: 'Back to Sign In',
                  onPressed: _backToSignIn,
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                )
              : null,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          sliver: SliverToBoxAdapter(
            child: AutofillGroup(
              // Saved only by an explicit TextInput.finishAutofillContext() on
              // success; leaving the screen any other way must not offer to save.
              onDisposeAction: AutofillContextAction.cancel,
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _headerCard(context),
                    const SizedBox(height: 12),
                    _fieldsCard(context, isSubmitting),
                    const SizedBox(height: 12),
                    _passwordCriteriaCard(context),
                    const SizedBox(height: 12),
                    _securityRecommendationsCard(context),
                    const SizedBox(height: 16),
                    _actionButtons(context, isSubmitting),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    if (!widget.mustChange) {
      return AppShell(currentRoute: AppRoutes.changePassword, child: page);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToSignIn();
      },
      child: Scaffold(body: SafeArea(top: false, child: page)),
    );
  }

  String get _title =>
      widget.mustChange ? 'Set a New Password' : 'Change Password';

  Widget _headerCard(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withAlpha(30),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.mustChange
                        ? 'Your account is still on its default password. Choose your own to continue.'
                        : 'Update your credentials to keep your account safe and secure.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldsCard(BuildContext context, bool isSubmitting) {
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomTextFormField(
              label: 'Current Password',
              hint: 'Enter Your Existing Account Password',
              controller: _currentPasswordController,
              autofillHints: const [AutofillHints.password],
              isRequired: true,
              isPassword: true,
              obscureText: _obscureCurrent,
              enabled: !isSubmitting,
              validator: PasswordValidation.validateExistingPassword,
              onToggleVisibility: () =>
                  setState(() => _obscureCurrent = !_obscureCurrent),
            ),
            // Just used to sign in, so not forgotten.
            if (!widget.mustChange)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.pushNamed(context, AppRoutes.resetPassword),
                  child: const Text('Forgot current password?'),
                ),
              ),
            // The link has room of its own under its text.
            SizedBox(height: widget.mustChange ? 16 : 4),
            CustomTextFormField(
              label: 'New Password',
              hint: 'Create A New Strong Password',
              controller: _newPasswordController,
              autofillHints: const [AutofillHints.newPassword],
              isRequired: true,
              isPassword: true,
              obscureText: _obscureNew,
              enabled: !isSubmitting,
              validator: _validateNewPassword,
              onToggleVisibility: () => setState(() => _obscureNew = !_obscureNew),
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              label: 'Confirm New Password',
              hint: 'Re-Enter Your New Password To Confirm',
              controller: _confirmPasswordController,
              autofillHints: const [AutofillHints.newPassword],
              isRequired: true,
              isPassword: true,
              obscureText: _obscureConfirm,
              enabled: !isSubmitting,
              validator: _validateConfirmPassword,
              onToggleVisibility: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
            ),
          ],
        ),
      ),
    );
  }

  Widget _passwordCriteriaCard(BuildContext context) {
    final metCount = _metCriteriaCount;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Password Criteria',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$metCount of ${_criteria.length} Met',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._criteria.map((criterion) {
              final isMet = criterion.isMet(_newPasswordController.text);
              final color = isMet ? Colors.green : Theme.of(context).textTheme.bodySmall?.color;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      isMet ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      size: 16,
                      color: isMet ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        criterion.label,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _securityRecommendationsCard(BuildContext context) {
    const recommendations = [
      'Use a unique password distinct from personal accounts.',
      'Never disclose your credentials to anyone, including IT support.',
      'Active sessions on other devices will re-authenticate upon update.',
    ];

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb_outline_rounded, size: 18, color: Colors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Security Recommendations',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            BulletList(
              items: recommendations,
              textStyle: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButtons(BuildContext context, bool isSubmitting) {
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 12,
        runSpacing: 4,
        children: [
          OutlinedButton.icon(
            onPressed: isSubmitting ? null : _resetForm,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reset'),
          ),
          ElevatedButton.icon(
            onPressed: isSubmitting ? null : _submit,
            icon: isSubmitting
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_circle_outline_rounded, size: 18),
            label: const Text('Update Password'),
          ),
        ],
      ),
    );
  }
}
