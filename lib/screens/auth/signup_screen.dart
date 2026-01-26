import 'package:flutter/material.dart';
import 'package:nexora/screens/auth/login_screen.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/theme/app_theme.dart';

import '../../theme/theme_provider.dart';
import '../../utils/form_validators.dart';
import '../../widgets/forms/text_form_field.dart';

/// The Sign-Up screen.
///
/// The user can sign up with their Employee ID or email address and password.
/// A link to the Sign-in screen is also provided([LoginScreen]).
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  /// The form key. Used to validate the form.
  final _formKey = GlobalKey<FormState>();

  /// The text editing controller for the email field.
  final _emailController = TextEditingController();

  /// The text editing controller for the password field.
  final _passwordController = TextEditingController();

  /// The text editing controller for the confirm password field.
  final _confirmPasswordController = TextEditingController();

  /// The obscure password state.
  bool _obscurePassword = true;

  /// The obscure confirm password state.
  bool _obscureConfirmPassword = true;

  /// The accept terms state.
  bool _acceptTerms = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// Handles the sign-up process.
  ///
  /// It checks:
  /// - if the form is valid
  /// - if the user has accepted the Terms and Conditions
  /// - if the passwords match
  ///
  /// If all checks are passed, it calls [AuthProvider.signUp] to create the user.
  /// If the user is successfully created, it navigates to the home screen,
  /// otherwise it shows a snackbar with an error message.
  Future<void> _handleSignUp() async {
    if (!_acceptTerms) {
      CustomToast.showToast(
        context,
        'Please accept Terms and Conditions',
        type: ToastType.warning,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmPasswordController.text) {
      CustomToast.showToast(
        context,
        'Passwords do not match',
        type: ToastType.warning,
      );
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.signUp(
      _emailController.text,
      _passwordController.text,
      _confirmPasswordController.text,
    );

    if (!mounted) return;

    if (success) {
      CustomToast.showToast(
        context,
        authProvider.infoMessage ?? 'Account created. Please verify your email.',
        type: ToastType.success,
      );
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.verifyEmail,
        arguments: authProvider.pendingUserId,
      );
      return;
    }

    CustomToast.showToast(
      context,
      authProvider.errorMessage ?? 'An error occurred',
      type: ToastType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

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
                  child: Form(
                    key: _formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 40),
                        Image.asset(
                          'assets/logos/nexora_logo.png',
                          height: 80,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'CREATE ACCOUNT',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Enter your Employee ID or Email to create your account',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 32),
                        textFormField(
                          context: context,
                          label: 'Employee ID or Email',
                          hint: 'Enter Employee ID or Email',
                          controller: _emailController,
                          onChanged: (value) {
                            context.read<AuthProvider>().clearFieldErrors();
                          },
                          validator: EmailAndIdValidation.validate,
                          errorText: context.watch<AuthProvider>().fieldErrors!['employee_id_or_email'],
                          // validator: (value) => wrapValidator(
                          //   context,
                          //   'identifier',
                          //   EmailAndIdValidation.validate,
                          //   value,
                          // ),
                        ),
                        const SizedBox(height: 20),
                        textFormField(
                          context: context,
                          label: 'Password',
                          hint: 'Enter your password',
                          controller: _passwordController,
                          isPassword: true,
                          obscureText: _obscurePassword,
                          onToggleVisibility: () {
                            setState(() => _obscurePassword = !_obscurePassword);
                          },
                          onChanged: (value) {
                            context.read<AuthProvider>().clearFieldErrors();
                          },
                          validator: PasswordValidation.validateNewPassword,
                          errorText: context.watch<AuthProvider>().fieldErrors!['password'],
                          // validator: (value) => wrapValidator(
                          //   context,
                          //   'password',
                          //   PasswordValidation.validate,
                          //   value,
                          // ),
                        ),
                        const SizedBox(height: 20),
                        textFormField(
                          context: context,
                          label: 'Confirm Password',
                          hint: 'Confirm your password',
                          controller: _confirmPasswordController,
                          isPassword: true,
                          obscureText: _obscureConfirmPassword,
                          onToggleVisibility: () {
                            setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                          },
                          onChanged: (value) {
                            context.read<AuthProvider>().clearFieldErrors();
                          },
                          validator: PasswordValidation.validateNewPassword,
                          errorText: context.watch<AuthProvider>().fieldErrors!['password_confirm'],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Checkbox(
                              value: _acceptTerms,
                              semanticLabel: "Accept Terms and Conditions",
                              onChanged: (value) {
                                setState(() => _acceptTerms = value ?? false);
                              },
                            ),
                            Expanded(
                              child: Text(
                                'I accept Terms and Conditions',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _handleSignUp,
                            style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
                              backgroundColor: WidgetStateProperty.all<Color>(
                                AppTheme.dangerColor,
                              ),
                              overlayColor: WidgetStateProperty.all<Color>(AppTheme.dangerColorActive),
                              shape: WidgetStateProperty.all<RoundedRectangleBorder>(
                                RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: const BorderSide(color: AppTheme.dangerColor),
                                ),
                              ),
                            ),
                            child: context.watch<AuthProvider>().status == AuthStatus.authenticating
                                ? const CircularProgressIndicator(color: Colors.white)
                                : Text(
                                    'Create Account',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 60),
                        Wrap(
                          // mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Already have an account? ',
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
                          ],
                        ),
                        const SizedBox(height: 24),
                      ],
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
