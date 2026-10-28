import 'package:material_ui/material_ui.dart';

class LabelValueText extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? widgetValue;
  final TextStyle? textStyle;
  final TextStyle? valueStyle;
  final double? fontSize;
  final double? labelFontSize;
  final double? spacing;

  const LabelValueText({
    super.key,
    required this.label,
    this.value,
    this.widgetValue,
    this.textStyle,
    this.valueStyle,
    this.fontSize,
    this.labelFontSize,
    this.spacing,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: spacing ?? (widgetValue == null ? 4 : 0),
      children: [
        Text(
          label,
          style: (textStyle ?? textTheme.labelLarge)?.copyWith(
            fontSize:
                labelFontSize ??
                (fontSize != null
                    ? fontSize! - 2
                    : textStyle != null
                    ? textStyle!.fontSize! - 2
                    : textTheme.labelLarge?.fontSize),
          ),
        ),
        if (value != null) ...[
          Text(
            value!,
            style:
                (valueStyle ??
                        textStyle ??
                        textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ))
                    ?.copyWith(fontSize: fontSize ?? textStyle?.fontSize),
          ),
        ],
        if (widgetValue != null) ...[const SizedBox(height: 4), widgetValue!],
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
  final int? maxLines;
  final TextOverflow? textOverflow;

  const TitleValueText({
    super.key,
    required this.title,
    this.value,
    this.widgetValue,
    this.style,
    this.valueStyle,
    this.maxLines,
    this.textOverflow,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      maxLines: maxLines,
      overflow: textOverflow ?? TextOverflow.clip,
      text: TextSpan(
        children: [
          TextSpan(
            text: title,
            style: (style ?? Theme.of(context).textTheme.bodyMedium)?.copyWith(
              color: (style ?? Theme.of(context).textTheme.bodyMedium)?.color
                  ?.withAlpha(180),
            ),
          ),
          if (value != null) ...[
            TextSpan(
              text: ' $value',
              style:
                  valueStyle ??
                  (style != null
                      ? style?.copyWith(fontWeight: FontWeight.bold)
                      : Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        )),
            ),
          ],
          if (widgetValue != null) ...[
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: widgetValue!,
            ),
          ],
        ],
      ),
    );
  }
}

class IconLeadingRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String? textChild;
  final Widget? child;
  final double? iconSize;
  final TextStyle? textStyle;
  final CrossAxisAlignment? iconAlignment;

  const IconLeadingRow({
    super.key,
    required this.icon,
    this.iconColor,
    this.textChild,
    this.iconSize,
    this.textStyle,
    this.child,
    this.iconAlignment,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      // crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: iconAlignment ?? CrossAxisAlignment.center,
      children: [
        Padding(
          padding: EdgeInsets.only(top: iconAlignment != null ? 2 : 0),
          child: Icon(icon, color: iconColor, size: iconSize ?? 16),
        ),
        const SizedBox(width: 4),
        Expanded(
          child:
              child ??
              Text(
                textChild ?? '',
                style: textStyle ?? Theme.of(context).textTheme.bodySmall,
              ),
        ),
      ],
    );
  }
}

class TitleValueEquitablySpaced extends StatelessWidget {
  final String title;
  final String? value;
  final Widget? widgetValue;
  final TextStyle? style;
  final TextStyle? valueStyle;
  const TitleValueEquitablySpaced({super.key, required this.title, this.value, this.widgetValue, this.style, this.valueStyle});

  @override
  Widget build(BuildContext context) {
    int totalLength = title.length;
    int titleFlex = 1, valueFlex = 1;

    final defaultFont = Theme.of(context).textTheme.bodySmall;

    if (value != null) {
      totalLength = totalLength + value!.length;
      final titleFraction = (title.length) / totalLength.clamp(0.2, 1);
      titleFlex = (1 / titleFraction).floor();
      valueFlex = 1 - titleFlex;
    }
    return Row(
      spacing: 24,
      crossAxisAlignment: widgetValue != null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: widgetValue != null ? 1 : titleFlex,
          child: Text(
            title,
            style: style ?? defaultFont,
          ),
        ),

        if (widgetValue != null)...[
          widgetValue!,
        ]
        else if (value != null)...[
          Expanded(
            flex: valueFlex,
            child: Text(
              value!,
              style: valueStyle ?? (
                (style ?? defaultFont)?.copyWith(fontWeight: FontWeight.bold,)
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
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
            style: TextStyle(
              fontSize: Theme.of(context).textTheme.bodySmall?.fontSize,
            ),
          ),
        ],
      ),
    );
  }
}
