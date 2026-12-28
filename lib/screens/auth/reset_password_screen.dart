import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/authProviders/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_provider.dart';
import '../../utils/form_validators.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/show_toast_message.dart';

/// The screen that allows the user to reset their password.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  /// The form key. Used to validate the form.
  final _formKey = GlobalKey<FormState>();

  /// The text editing controller for the email field.
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleResetRequest() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.status == AuthStatus.authenticating) return;
    if (!_formKey.currentState!.validate()) return;

    final success = await authProvider.requestPasswordReset(_emailController.text);
    if (!mounted) return;

    if (success) {
      CustomToast.showToast(
        authProvider.errorMessage ?? 'Reset code sent',
        type: ToastType.success,
      );
      return;
    }

    CustomToast.showToast(
      authProvider.errorMessage ?? 'Request failed',
      type: ToastType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: themeProvider.isDarkMode ?
      AppTheme.tertiaryBackgroundColorDark : AppTheme.secondaryBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: Center(
                child: Container(
                  width: constraints.maxWidth > 600 ? 600 : constraints.maxWidth,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 60),
                          Image.asset(
                            'assets/logos/nexora_logo.png',
                            height: 100,
                          ),
                          const SizedBox(height: 32),
                          Text(
                            'RESET PASSWORD',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "Enter your Employee ID or email address and we'll send you a reset code.",
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 40),
                          CustomTextFormField(
                              label: 'Employee ID or Email',
                              hint: 'Enter Employee ID or Email',
                              controller: _emailController,
                              autofillHints: const [AutofillHints.username],
                              autoFocus: true,
                              validator: EmailAndIdValidation.validate
                          ),
                          const SizedBox(height: 50),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _handleResetRequest,
                              style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
                                backgroundColor: WidgetStateProperty.all<Color>(
                                  AppTheme.dangerColor,
                                ),
                                overlayColor: WidgetStateProperty.all<Color>(AppTheme.dangerColorActive),
                                shape: WidgetStateProperty.all<RoundedSuperellipseBorder>(
                                  RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    side: const BorderSide(color: AppTheme.dangerColor),
                                  ),
                                ),
                              ),
                              child: authProvider.status == AuthStatus.authenticating
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : Text(
                                      'Reset Password',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
              
                          const SizedBox(height: 80),
              
                          Wrap(
                            // The link's tap target is taller than the text.
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Remember your password? ',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
              
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(
                                  'Sign In',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ]
                          ),
                        ]
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
        ),
      ),
    );
  }
}
