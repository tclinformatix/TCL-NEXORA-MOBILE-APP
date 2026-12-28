import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/utils/form_validators.dart';
import 'package:provider/provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/common_properties_provider.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/theme/app_theme.dart';

import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/show_toast_message.dart';

/// The Sign-In screen.
///
/// The user can sign in with their Employee ID or email address and password.
/// A link to reset their password is provided ([ResetPasswordScreen]).
/// And a link to the account creation screen is also provided([SignupScreen]).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  /// The form key. Used to validate the form.
  final _formKey = GlobalKey<FormState>();

  /// The text editing controller for the email field.
  final _emailController = TextEditingController();

  /// The text editing controller for the password field.
  final _passwordController = TextEditingController();

  /// The obscure password state.
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Handles the sign-in process.
  Future<void> _handleSignIn() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.status == AuthStatus.authenticating) return;
    if (!_formKey.currentState!.validate()) return;

    final success = await authProvider.signIn(
      _emailController.text,
      _passwordController.text,
    );

    if (success && mounted) {
      // The credentials were accepted: let the platform offer to save them.
      // Must run while the fields are still mounted, i.e. before navigating.
      TextInput.finishAutofillContext();
      await context.read<CommonPropertiesProvider>().fetch(force: true);
      if (!mounted) return;
      CustomToast.showToast(
        'Signed in successfully',
        type: ToastType.success,
      );
      AppNavigation.launch();
    } else if (mounted) {
      if (authProvider.passwordChangeRequired) {
        CustomToast.showToast(
          authProvider.infoMessage ?? 'Please set a new password to continue.',
          type: ToastType.warning,
        );
        Navigator.pushReplacementNamed(context, AppRoutes.requiredPasswordChange);
        return;
      }
      if (authProvider.errorMessage == 'Email not verified' && authProvider.pendingUserId != null) {
        CustomToast.showToast(
          'Please verify your email. A new verification code has been sent.',
          type: ToastType.warning,
        );
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.verifyEmail,
          arguments: authProvider.pendingUserId,
        );
        return;
      }
      CustomToast.showToast(
        authProvider.errorMessage ?? 'Authentication failed',
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ?
        AppTheme.tertiaryBackgroundColorDark : AppTheme.tertiaryBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: Center(
                child: Container(
                  width: constraints.maxWidth > 600 ? 600 : constraints.maxWidth,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 60),
                  child: AutofillGroup(
                    // Saved only by an explicit TextInput.finishAutofillContext() on
                    // success; leaving the screen any other way must not offer to save.
                    onDisposeAction: AutofillContextAction.cancel,
                    child: Form(
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [

                          Hero(
                            tag: 'nexora-logo',
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/logos/nexora_logo_no_text.png',
                                  width: 100,
                                  height: 100,
                                ),

                                const SizedBox(height: 12),

                                ColorFiltered(
                                  colorFilter: ColorFilter.mode(
                                    Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black54,
                                    BlendMode.srcIn,
                                  ),
                                  child: Image.asset(
                                    'assets/logos/nexora_logo_only_text.png',
                                    width: 120,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 32),
                          Text(
                            'SIGN IN',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Enter your Employee ID or email address and password to access the system.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 40),
                          CustomTextFormField(
                            label: 'Employee ID or Email',
                            hint: 'Enter Employee ID or Email',
                            controller: _emailController,
                            // Not `email`: an Employee ID is accepted too.
                            autofillHints: const [AutofillHints.username],
                            autoFocus: false,
                            validator: EmailAndIdValidation.validate,
                            onFieldSubmitted: (value) {
                              _handleSignIn();
                            },
                            // validator: (value) => wrapValidator(
                            //   context,
                            //   'identifier',
                            //   EmailAndIdValidation.validate,
                            //   value,
                            // ),
                          ),
                          const SizedBox(height: 20),
                          CustomTextFormField(
                            label: 'Password',
                            hint: 'Enter your password',
                            controller: _passwordController,
                            autofillHints: const [AutofillHints.password],
                            isPassword: true,
                            obscureText: _obscurePassword,
                            onToggleVisibility: () {
                              setState(() => _obscurePassword = !_obscurePassword);
                            },
                            onFieldSubmitted: (value) {
                              _handleSignIn();
                            },
                            validator: PasswordValidation.validateExistingPassword,
                            // validator: (value) => wrapValidator(
                            //   context,
                            //   'password',
                            //   PasswordValidation.validate,
                            //   value,
                            // ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                Navigator.pushNamed(context, AppRoutes.resetPassword);
                              },
                              child: Text(
                                'Reset password?',
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: Colors.blue,
                                  decoration: TextDecoration.underline,
                                  decorationColor: Colors.blue,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 40),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _handleSignIn,
                              // style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
                              //   backgroundColor: WidgetStateProperty.all<Color>(
                              //     AppTheme.dangerColor,
                              //   ),
                              //   overlayColor: WidgetStateProperty.all<Color>(AppTheme.dangerColorActive),
                              //   shape: WidgetStateProperty.all<RoundedSuperellipseBorder>(
                              //     const RoundedSuperellipseBorder(
                              //       borderRadius: BorderRadius.all(Radius.circular(8)),
                              //       side: BorderSide(color: AppTheme.dangerColor),
                              //     ),
                              //   ),
                              // ),
                              child: context.watch<AuthProvider>().status == AuthStatus.authenticating
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : Text(
                                      'Sign In',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 60),
                          Wrap(
                            // The link's tap target is taller than the text.
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'New here? ',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              TextButton(
                                onPressed: () => Navigator.pushNamed(context, AppRoutes.signup),
                                child: Text(
                                  'Sign Up',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
                                    decoration: TextDecoration.underline,
                                    decorationColor: Colors.blue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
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
