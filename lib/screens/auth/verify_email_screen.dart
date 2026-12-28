import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/authProviders/auth_provider.dart';
import '../../providers/common_properties_provider.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_provider.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/show_toast_message.dart';

/// The email verification screen.
///
/// It takes the user ID as a parameter.
/// The user with the given ID can verify their email address
/// by entering the 6-digit verification code sent to their email address
/// from the [SignupScreen].
class VerifyEmailScreen extends StatefulWidget {
  final String? userId;

  const VerifyEmailScreen({super.key, this.userId});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  /// When the code in the user's inbox was sent. Signing up, and signing in
  /// unverified, send one on the way here, and Resend sends another. Null for a
  /// verification picked up from storage, whose code's age isn't known.
  DateTime? _codeSentAt;

  String? _resolvedUserId;

  @override
  void initState() {
    super.initState();
    _resolvedUserId = widget.userId;
    if (widget.userId != null) _codeSentAt = DateTime.now();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_resolvedUserId != null) return;

      final authProvider = context.read<AuthProvider>();
      await authProvider.loadPendingUserId();
      if (!mounted) return;

      setState(() {
        _resolvedUserId = authProvider.pendingUserId;
      });

      if (_resolvedUserId == null) {
        Navigator.pushReplacementNamed(context, AppRoutes.signup);
      }
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  /// Validation function for the verification code field.
  ///
  /// It checks if the verification code is empty.
  /// If it is, it returns an error message.
  /// If it is not empty, it checks if it is a 6-digit number.
  /// If it is not, it returns an error message.
  /// Otherwise, it returns null.
  String? _validateCode(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter verification code';
    if (!RegExp(r'^\d{6}$').hasMatch(v)) return 'Verification code must be 6 digits';
    return null;
  }

  /// Handles the verification process.
  ///
  /// It checks if the verification code is valid using [_validateCode], and if so,
  /// it verifies the email address using the [AuthProvider.verifyEmail].
  /// On success, it shows a success message and navigates to the [HomeScreen].
  /// On failure, it shows an error message.
  Future<void> _handleVerify() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.status == AuthStatus.authenticating) return;

    if (!_formKey.currentState!.validate()) return;

    final userId = _resolvedUserId;
    if (userId == null) {
      CustomToast.showToast(
        'User ID not found. Please sign up again.',
        type: ToastType.error,
      );
      return;
    }

    final success = await authProvider.verifyEmail(
      userId: userId,
      verificationCode: _codeController.text.trim(),
    );

    if (!mounted) return;

    if (success) {
      await context.read<CommonPropertiesProvider>().fetch(force: true);
      if (!mounted) return;
      CustomToast.showToast(
        authProvider.infoMessage ?? 'Email verified successfully.',
        type: ToastType.success,
      );
      AppNavigation.launch();
      return;
    }

    CustomToast.showToast(
      authProvider.errorMessage ?? 'Email verification failed',
      type: ToastType.error,
    );
  }

  /// Handles the resend verification code process.
  ///
  /// It checks if the verification code is valid using [_validateCode], and if so,
  /// it resends the verification code using the [AuthProvider.resendVerification].
  /// On success, it shows a success message. Otherwise, it shows an error message.
  Future<void> _handleResend() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.status == AuthStatus.authenticating) return;

    final userId = _resolvedUserId;
    if (userId == null) {
      CustomToast.showToast(
        'User ID not found. Please sign up again.',
        type: ToastType.error,
      );
      return;
    }

    final success = await authProvider.resendVerification(userId: userId);
    if (!mounted) return;

    if (success) {
      setState(() => _codeSentAt = DateTime.now());
      CustomToast.showToast(
        authProvider.infoMessage ?? 'Verification code sent successfully',
        type: ToastType.info,
      );
      return;
    }

    CustomToast.showToast(
      authProvider.errorMessage ?? 'Failed to resend verification code',
      type: ToastType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: themeProvider.isDarkMode
          ? AppTheme.tertiaryBackgroundColorDark
          : AppTheme.secondaryBackgroundColor,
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
                            'VERIFY EMAIL',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
              
                          const SizedBox(height: 12),
              
                          Text(
                            'Please enter the 6-digit verification code sent to your email address.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
              
                          const SizedBox(height: 24),
              
                          if (_codeSentAt case final sentAt?)
                            Text(
                              'The code will expire at ${DateFormat.jm().format(sentAt.add(const Duration(hours: 1)))}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
              
                          const SizedBox(height: 40),
              
                          CustomTextFormField(
                            label: 'Verification Code',
                            hint: 'Enter 6-digit code',
                            controller: _codeController,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            autoFocus: true,
                            validator: _validateCode,
                            errorText: authProvider.fieldErrors?['verification_code'],
                            onChanged: (_) => context.read<AuthProvider>().clearFieldErrors(),
                          ),
              
                          const SizedBox(height: 30),
              
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _handleVerify,
                              style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
                                    backgroundColor: WidgetStateProperty.all<Color>(
                                      AppTheme.primaryColor,
                                    ),
                                    overlayColor: WidgetStateProperty.all<Color>(AppTheme.primaryColorActive),
                                    shape: WidgetStateProperty.all<RoundedSuperellipseBorder>(
                                      const RoundedSuperellipseBorder(
                                        borderRadius: BorderRadius.all(Radius.circular(8)),
                                        side: BorderSide(color: AppTheme.primaryColor),
                                      ),
                                    ),
                                  ),
                              child: authProvider.status == AuthStatus.authenticating
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : Text(
                                      'Verify Email',
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                    ),
                            ),
                          ),
              
                          const SizedBox(height: 16),
              
                          TextButton(
                            onPressed: _handleResend,
                            child: Text(
                              "Didn't receive code? Resend",
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    decoration: TextDecoration.underline,
                                  ),
                            ),
                          ),
              
                          const SizedBox(height: 60),
              
                          Wrap(
                            // The link's tap target is taller than the text.
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Back to ',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              TextButton(
                                onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.login),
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
              ),
            );
          },
        ),
      ),
    );
  }
}
