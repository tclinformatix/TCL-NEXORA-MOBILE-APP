import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../theme/theme_provider.dart';
import '../../utils/form_validators.dart';
import '../../widgets/forms/text_form_field.dart';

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
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    return Scaffold(
      backgroundColor: themeProvider.isDarkMode ?
      AppTheme.tertiaryBackgroundColorDark : AppTheme.secondaryBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUnfocus,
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
                textFormField(
                    context,
                    label: 'Employee ID or Email',
                    hint: 'Enter Employee ID or Email',
                    controller: _emailController,
                    autoFocus: true,
                    validator: EmailValidation.validate
                ),
                const SizedBox(height: 50),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        // Handle form submission
                      }
                    },
                    style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
                      backgroundColor: WidgetStateProperty.all<Color>(
                        AppTheme.dangerColor,
                      ),
                      overlayColor: WidgetStateProperty.all<Color>(AppTheme.dangerColorActive),
                      shape: WidgetStateProperty.all<RoundedRectangleBorder>(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: AppTheme.dangerColor),
                        ),
                      ),
                    ),
                    child: Text(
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
    );
  }
}
