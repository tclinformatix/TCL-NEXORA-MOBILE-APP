import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Custom TextField design for the app.
///
/// [label], [hint], and [controller] are required and must not be null.
///  [autoFocus], [isPassword], [obscureText], [enabled], and [isReadOnly] are optional and default to false.
///  [trailing] is an optional widget that can be placed at the end of the text field.
///
///  Use the callback function [onToggleVisibility] to toggle the visibility of the password.
///  Use the callback function [validator] to validate the input.
Widget textFormField(
  BuildContext context, {
  required String label,
  required String hint,
  required TextEditingController controller,
  bool autoFocus = false,
  bool isPassword = false,
  bool obscureText = false,
  bool enabled = true,
  bool isReadOnly = false,
  Widget? trailing,
  VoidCallback? onToggleVisibility,
  void Function(String?)? onChanged,
  String? Function(String?)? validator,
  String? errorText,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          if (trailing != null) trailing,
        ],
      ),

      const SizedBox(height: 8),

      TextFormField(
        controller: controller,
        autofocus: autoFocus,
        onChanged: onChanged,
        onTapOutside: (event) => FocusScope.of(context).unfocus(),
        obscureText: obscureText,
        enabled: enabled,
        style: Theme.of(context).textTheme.bodySmall,
        validator: errorText != null ? null : validator,
        decoration: InputDecoration(
          hintText: hint,
          errorText: errorText,
          errorStyle: Theme.of(context).textTheme.labelLarge?.apply(
            color: AppTheme.dangerColor,
          ),
          errorMaxLines: 10,
          suffixIcon: isPassword
              ? IconButton(
            icon: Icon(
              obscureText ? Icons.visibility_off : Icons.visibility,
              size: 20,
            ),
            onPressed: onToggleVisibility,
          )
              : null,
        ),
      ),
    ],
  );
}