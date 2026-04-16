import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  String? hint,
  required TextEditingController controller,
  TextStyle? textStyle,
  TextStyle? hintStyle,
  bool isRequired = false,
  bool autoFocus = false,
  bool isPassword = false,
  bool obscureText = false,
  bool enabled = true,
  bool isReadOnly = false,
  bool isDense = false,
  int? maxLines,
  int? minLines,
  TextInputType? textInputType,
  List<TextInputFormatter>? inputFormatters,
  Widget? labelTrailing,
  Widget? prefix,
  Widget? prefixIcon,
  Widget? suffix,
  Widget? suffixIcon,
  VoidCallback? onToggleVisibility,
  void Function(String?)? onChanged,
  void Function()? onTap,
  String? Function(String?)? validator,
  void Function(String?)? onFieldSubmitted,
  String? errorText,
  AutovalidateMode autoValidateMode = AutovalidateMode.disabled,
}) {
  TextStyle? hintTextStyle = hintStyle ?? (
    hint == null || hint.length > 60
    ? Theme.of(context).textTheme.labelMedium!
    : hint.length > 40 && hint.length <= 60
    ? Theme.of(context).textTheme.labelLarge!
    : Theme.of(context).textTheme.bodySmall!
  );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [

      Row(
        // mainAxisAlignment: label != null && labelTrailing != null ?
        // MainAxisAlignment.spaceBetween : labelTrailing == null ?
        // MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if(label != null)...[
            Expanded(
              child: RichText(
                text: TextSpan(
                  text: label,
                  style: Theme.of(context).textTheme.labelLarge,
                  children: [
                    TextSpan(
                      text: isRequired ? " *" : "",
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.dangerColor,
                      )
                    )
                  ]
                ),
              ),
            ),

            const SizedBox(width: 8,),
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
        keyboardType: textInputType,
        inputFormatters: inputFormatters,
        autofocus: autoFocus,
        onChanged: onChanged,
        onTap: onTap,
        onTapOutside: (event) => FocusScope.of(context).unfocus(),
        obscureText: obscureText,
        enabled: enabled,
        style: textStyle ?? Theme.of(context).textTheme.bodySmall,
        validator: errorText != null ? null : validator,
        maxLines: obscureText ? 1 : maxLines,
        minLines: obscureText ? 1 : minLines,
        decoration: InputDecoration(
          isDense: isDense,
          visualDensity: isDense ? VisualDensity.compact : null,
          hintText: hint,
          hintStyle: hintTextStyle.apply(color: hintTextStyle.color?.withAlpha(150)),
          errorText: errorText,
          errorStyle: Theme.of(context).textTheme.labelLarge?.apply(
            color: AppTheme.dangerColor,
          ),
          errorMaxLines: 10,
          prefix: prefix,
          prefixIcon: prefixIcon,
          contentPadding: EdgeInsets.symmetric(horizontal: isDense ? 8 : 12, vertical: 10),
          suffixIcon: isPassword
              ? IconButton(
            icon: Icon(
              obscureText ? Icons.visibility_off : Icons.visibility,
              size: 20,
            ),
            tooltip: obscureText ? 'Show password' : 'Hide password',
            onPressed: onToggleVisibility,
          )
          : suffixIcon != null && suffix == null ?
              Padding(
                padding: EdgeInsetsDirectional.only(end: suffixIcon is IconButton ? 0 : 8),
                child: suffixIcon,
              )
              : suffix != null && suffixIcon == null ?
              Padding(
                padding: EdgeInsetsDirectional.only(end: suffix is IconButton ? 0 : 8),
                child: suffix,
              )
              : suffix != null && suffixIcon != null ?
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: suffix is IconButton ? 0 : 8),
                    child: suffix,
                  ),
                  // if (suffix != null && suffixIcon != null) const SizedBox(width: 2),
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: suffixIcon is IconButton ? 0 : 8),
                    child: suffixIcon,
                  ),
                ],
              ) : null,
        ),
      ),
    ],
  );
}