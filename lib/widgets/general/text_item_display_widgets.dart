import 'package:flutter/material.dart';

class LabelValueText extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? widgetValue;
  final TextStyle? textStyle;
  final TextStyle? valueStyle;

  const LabelValueText({super.key, required this.label, this.value, this.widgetValue, this.textStyle, this.valueStyle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: widgetValue == null ? 4 : 0,
      children: [
        Text(
          label,
          style: textStyle?.copyWith(
            fontSize: textStyle!.fontSize! - 2,
          ) ?? Theme.of(context).textTheme.labelLarge,
        ),
        if (value != null)...[
          Text(
            value!,
            style: valueStyle ?? textStyle ?? Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
        if (widgetValue != null)...[
          const SizedBox(height: 4),
          widgetValue!,
        ],
      ],
    );
  }
}


class TitleValueText extends StatelessWidget {
  final String title;
  final String? value;
  final Widget? widgetValue;
  final TextStyle? style;
  final TextStyle? valueStyle;

  const TitleValueText({super.key, required this.title, this.value, this.widgetValue, this.style, this.valueStyle,});

  @override
  Widget build(BuildContext context) {
    return RichText(
        text: TextSpan(
            children: [
              TextSpan(
                text: title,
                style: (style ?? Theme.of(context).textTheme.bodyMedium)?.copyWith(
                    color: (style ?? Theme.of(context).textTheme.bodyMedium)?.color?.withAlpha(180)
                ),
              ),
              if (value != null)...[
                TextSpan(
                  text: ' $value',
                  style: valueStyle ?? (
                      style != null ? style?.copyWith(
                        fontWeight: FontWeight.bold,
                      ) :
                      Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      )
                  ),
                )
              ],
              if (widgetValue != null)...[
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: widgetValue!,
                )
              ],
            ]
        )
    );
  }
}

class IconLeadingRow extends StatelessWidget {
  final IconData icon;
  final String? textChild;
  final Widget? child;
  final double? iconSize;
  final TextStyle? textStyle;

  const IconLeadingRow({super.key, required this.icon, this.textChild, this.iconSize, this.textStyle, this.child});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize ?? 16),
        const SizedBox(width: 4),
        Expanded(
          child: child ?? Text(
            textChild ?? '',
            style: textStyle ?? Theme.of(context).textTheme.bodySmall,
          ),
        )
      ],
    );
  }
}

class TabHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const TabHeader({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 6),
          Text(
            title,
          ),
        ],
      ),
    );
  }
}