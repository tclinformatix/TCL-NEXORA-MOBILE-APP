import '../../utils/unfocus_control.dart';
import 'package:material_ui/material_ui.dart';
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

class CustomTextFormField extends StatelessWidget {
  // final BuildContext context;
  final String? label;
  final String? hint;
  final TextEditingController controller;
  final TextStyle? textStyle;
  final TextStyle? hintStyle;
  final bool isRequired;
  final bool autoFocus;
  final bool isPassword;
  final bool obscureText;
  final bool enabled;
  final bool isReadOnly;
  final bool isDense;
  final int? maxLines;
  final int? minLines;
  final TextInputType? textInputType;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? labelTrailing;
  final Widget? prefix;
  final Widget? prefixIcon;
  final Widget? suffix;
  final Widget? suffixIcon;
  final VoidCallback? onToggleVisibility;
  final void Function(String?)? onChanged;
  final void Function()? onTap;
  final String? Function(String?)? validator;
  final void Function(String?)? onFieldSubmitted;
  final String? errorText;
  final AutovalidateMode autoValidateMode;

  /// For a screen that focuses the field itself (Primary+F on a search box).
  final FocusNode? focusNode;

  /// What the platform's autofill may fill in, such as a saved sign-in.
  final Iterable<String>? autofillHints;

  const CustomTextFormField({
    super.key,
    // required this.context,
    this.label,
    this.hint,
    required this.controller,
    this.textStyle,
    this.hintStyle,
    this.isRequired = false,
    this.autoFocus = false,
    this.isPassword = false,
    this.obscureText = false,
    this.enabled = true,
    this.isReadOnly = false,
    this.isDense = false,
    this.maxLines,
    this.minLines,
    this.textInputType,
    this.inputFormatters,
    this.labelTrailing,
    this.prefix,
    this.prefixIcon,
    this.suffix,
    this.suffixIcon,
    this.onToggleVisibility,
    this.onChanged,
    this.onTap,
    this.validator,
    this.onFieldSubmitted,
    this.errorText,
    this.autoValidateMode = AutovalidateMode.disabled,
    this.focusNode,
    this.autofillHints,
  });

  @override
  Widget build(BuildContext context) {
    TextStyle? hintTextStyle = hintStyle ?? (
        hint == null || (hint != null && hint!.length > 60)
            ? Theme.of(context).textTheme.labelMedium
            : hint != null && hint!.length > 40 && hint!.length <= 60
            ? Theme.of(context).textTheme.labelLarge
            : Theme.of(context).textTheme.bodySmall
    )?.apply(
      fontSizeDelta: (
        minLines != null && minLines! >= 1 ? ((minLines! - 1.0)/2) : 0
      ).clamp(0, 3).toDouble()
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

            if (labelTrailing != null)...[
              labelTrailing!
            ],
          ],
        ),

        if(label != null || labelTrailing != null) const SizedBox(height: 8),

        TextFormField(
          focusNode: focusNode,
          autofillHints: autofillHints,
          onFieldSubmitted: onFieldSubmitted,
          autovalidateMode: autoValidateMode,
          controller: controller,
          readOnly: isReadOnly,
          keyboardType: textInputType,
          inputFormatters: inputFormatters,
          autofocus: autoFocus,
          onChanged: onChanged,
          onTap: onTap,
          onTapUpOutside: (event) => unfocusControl(),
          obscureText: obscureText,
          enabled: enabled,
          style: textStyle ?? Theme.of(context).textTheme.bodySmall,
          validator: errorText != null ? null : validator,
          maxLines: obscureText ? 1 : maxLines ?? 1,
          minLines: obscureText ? 1 : minLines ?? 1,
          decoration: InputDecoration(
            isDense: isDense,
            visualDensity: isDense ? VisualDensity.compact : null,
            hintText: hint,
            hintStyle: hintTextStyle?.apply(color: hintTextStyle.color?.withAlpha(150)),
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
                : suffixIcon != null && suffix == null ? suffixIcon
                : suffix != null && suffixIcon == null ? suffix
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
                  padding: EdgeInsetsDirectional.only(end: suffixIcon is IconButton ? 0 : 15),
                  child: suffixIcon,
                ),
              ],
            ) : null,
          ),
        ),
      ],
    );
  }
}
