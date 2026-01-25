import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Custom TextField design for the app.
///
/// [label], [hint], and [controller] are required and must not be null.
///
///  [autoFocus], [isPassword], [obscureText], [enabled], and [isReadOnly] are optional and default to false.
///
///  [labelTrailing] is an optional widget that appear at the end of the text field.
///
///  [prefix] and [prefixIcon] are optional widgets that appear at the beginning of the text field.
///  [prefixIcon] appears before [prefix] if both are provided.
///
///  [suffix] and [suffixIcon] are optional widgets that appear at the end of the text field.
///  [suffix] appears before [suffixIcon] if both are provided.
///  If [isPassword] is true, a [IconButton] will replace the suffix,
///  and toggle the visibility of the password when pressed.
///
///  The callback function [onToggleVisibility] must be provided if [isPassword] is true,
///  to toggle the visibility of the password.
///
///  Use the callback function [validator] to validate the input.
///  If [errorText] is provided, it will take precedence over the output of the
///  validator, if that is also provided.
Widget textFormField({
  required BuildContext context,
  String? label,
  required String hint,
  required TextEditingController controller,
  bool autoFocus = false,
  bool isPassword = false,
  bool obscureText = false,
  bool enabled = true,
  bool isReadOnly = false,
  Widget? labelTrailing,
  Widget? prefix,
  Widget? prefixIcon,
  Widget? suffix,
  Widget? suffixIcon,
  VoidCallback? onToggleVisibility,
  void Function(String?)? onChanged,
  void Function()? onTap,
  String? Function(String?)? validator,
  String? Function(String?)? onFieldSubmitted,
  String? errorText,
  AutovalidateMode autoValidateMode = AutovalidateMode.disabled,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [

      Row(
        mainAxisAlignment: label != null && labelTrailing != null ?
        MainAxisAlignment.spaceBetween : labelTrailing == null ?
        MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if(label != null)...[
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],

          if (labelTrailing != null) labelTrailing,
        ],
      ),

      if(label != null || labelTrailing != null) const SizedBox(height: 8),

      TextFormField(
        onFieldSubmitted: onFieldSubmitted,
        autovalidateMode: autoValidateMode,
        controller: controller,
        readOnly: isReadOnly,
        autofocus: autoFocus,
        onChanged: onChanged,
        onTap: onTap,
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
          prefix: prefix,
          prefixIcon: prefixIcon,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          suffixIcon: isPassword
              ? IconButton(
            icon: Icon(
              obscureText ? Icons.visibility_off : Icons.visibility,
              size: 20,
            ),
            tooltip: obscureText ? 'Show password' : 'Hide password',
            onPressed: onToggleVisibility,
          )
              : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (suffix != null) suffix,
                  if (suffix != null && suffixIcon != null) const SizedBox(width: 2),
                  if (suffixIcon != null) suffixIcon,
                ],
              ),
        ),
      ),
    ],
  );
}