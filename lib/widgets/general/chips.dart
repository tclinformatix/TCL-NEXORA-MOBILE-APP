import 'package:material_ui/material_ui.dart';
import '../../theme/app_status_colors.dart';
import '../../theme/app_theme.dart';

class SolidColorChip extends StatelessWidget {
  final String label;
  final Color color;
  final double? fontSize;
  final TextStyle? labelStyle;
  final EdgeInsets? padding;
  const SolidColorChip({super.key, required this.label, required this.color, this.fontSize, this.labelStyle, this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        // Darkened where white text would not read on it.
        color: context.statusColors.solidBackground(color),
      ),
      child: Text(
        label,
        style: (labelStyle ?? Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.bold
        ))?.copyWith(
          fontSize: fontSize,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}


class CurrencyCodeChip extends StatelessWidget {
  final String code;
  const CurrencyCodeChip({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    return SolidColorChip(label: code, color: AppTheme.primaryColor);
  }
}

class GenericChip extends StatelessWidget {
  final String label;
  final double? fontSize;
  final TextStyle? labelStyle;
  final Color color;
  final EdgeInsets? padding;
  const GenericChip({super.key, required this.label, required this.color, this.fontSize, this.labelStyle, this.padding});

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    final ink = palette.readable(color);
    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
        color: palette.tint(ink),
      ),
      child: Text(
        label,
        style: (labelStyle ?? Theme.of(context).textTheme.labelLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.bold,
        ))?.copyWith(
          fontSize: fontSize,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class GenericChipWithAction extends StatelessWidget {
  final String label;
  final double? fontSize;
  final TextStyle? labelStyle;
  final Color color;
  final EdgeInsets? padding;
  final IconData actionIcon;
  final VoidCallback action;
  const GenericChipWithAction({super.key, required this.label, required this.color, this.fontSize, this.labelStyle, this.padding, required this.actionIcon, required this.action});

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    final ink = palette.readable(color);
    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: palette.tint(ink),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              label,
              style: (labelStyle ?? Theme.of(context).textTheme.labelLarge?.copyWith(
                color: ink,
                fontWeight: FontWeight.bold,
              ))?.copyWith(
                fontSize: fontSize,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          Material(
            color: palette.solidBackground(color),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: action,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  actionIcon,
                  color: Colors.white,
                  size: fontSize ?? (labelStyle ?? Theme.of(context).textTheme.labelLarge)?.fontSize ?? 12,
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}

class OutlinedChip extends StatelessWidget {
  final String label;
  final double? fontSize;
  final TextStyle? labelStyle;
  final Color color;
  final EdgeInsets? padding;
  final double? borderRadius;
  const OutlinedChip({super.key, required this.label, required this.color, this.fontSize, this.labelStyle, this.padding, this.borderRadius});

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    final resolvedColor = palette.readable(color);
    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          side: BorderSide(color: resolvedColor.withAlpha(palette.isDark ? 120 : 100)),
          borderRadius: BorderRadius.circular(borderRadius ?? 8)
        ),
        color: palette.tint(resolvedColor),
      ),
      child: Text(
        label,
        style: (labelStyle ?? Theme.of(context).textTheme.labelLarge?.copyWith(
          color: resolvedColor,
          fontWeight: FontWeight.bold,
        ))?.copyWith(
          fontSize: fontSize,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class DualLabelChip extends StatelessWidget {
  final String? label1;
  final String? label2;
  final Widget? label1Widget;
  final Widget? label2Widget;
  final TextStyle? textStyle;
  final TextStyle? label1style;
  final TextStyle? label2style;
  final Color? color;
  final Color? label1color;
  final Color? label2color;
  final Color? dividerColor;
  final double? dividerThickness;
  final BorderRadius? borderRadius;
  final EdgeInsets? contentPadding;
  final EdgeInsets? label1padding;
  final EdgeInsets? label2padding;

  const DualLabelChip({
    super.key,
    this.label1,
    this.label2,
    this.label1Widget,
    this.label2Widget,
    this.textStyle,
    this.label1style,
    this.label2style,
    this.color,
    this.label1color,
    this.label2color,
    this.dividerColor,
    this.dividerThickness,
    this.borderRadius,
    this.contentPadding,
    this.label1padding,
    this.label2padding,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasLabel1 = label1 != null || label1Widget != null;
    final bool hasLabel2 = label2 != null || label2Widget != null;
    // White text sits on both halves, so each is darkened until it reads.
    final palette = context.statusColors;
    final background1 = palette.solidBackground(color ?? label1color ?? AppStatusColors.base(StatusTone.neutral));
    final background2 = palette.solidBackground(color ?? label2color ?? AppStatusColors.base(StatusTone.neutral));

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasLabel1)...[
          Container(
            decoration: BoxDecoration(
              color: background1,
              borderRadius: BorderRadius.only(
                topLeft: borderRadius?.topLeft ?? const Radius.circular(5),
                bottomLeft: borderRadius?.bottomLeft ?? const Radius.circular(5),
                topRight: hasLabel2 ? Radius.zero : borderRadius?.topLeft ?? const Radius.circular(5),
                bottomRight: hasLabel2 ? Radius.zero : borderRadius?.bottomLeft ?? const Radius.circular(5),
              ),
            ),
            padding: contentPadding != null
                ? EdgeInsetsGeometry.symmetric(horizontal: contentPadding?.left ?? (hasLabel2 ? 4 : 6), vertical: contentPadding?.top ?? 2)
                : label1padding ?? EdgeInsets.symmetric(horizontal: hasLabel2 ? 4 : 6, vertical: 2),
            child: label1Widget ?? Text(
              label1 ?? '',
              style: label1style ?? textStyle ?? Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white
              ),
            ),
          ),
        ],

        if (hasLabel2)...[
          Container(
            decoration: BoxDecoration(
              color: background2,
              border: dividerColor != null || dividerThickness != null
                  ? BoxBorder.fromLTRB(left: BorderSide(color: dividerColor ?? palette.text(StatusTone.neutral), width: dividerThickness ?? 1))
                  : null,
              borderRadius: BorderRadius.only(
                topRight: borderRadius?.topRight ?? const Radius.circular(5),
                bottomRight: borderRadius?.bottomRight ?? const Radius.circular(5),
                topLeft: hasLabel1 ? Radius.zero : borderRadius?.topRight ?? const Radius.circular(5),
                bottomLeft: hasLabel1 ? Radius.zero : borderRadius?.bottomRight ?? const Radius.circular(5),
              ),
            ),
            padding: contentPadding != null
                ? EdgeInsetsGeometry.symmetric(horizontal: contentPadding?.right ?? (hasLabel1 ? 4 : 6), vertical: contentPadding?.top ?? 2)
                : label2padding ?? EdgeInsets.symmetric(horizontal: hasLabel1 ? 4 : 6, vertical: 2),
            child: label2Widget ?? Text(
              label2 ?? '',
              style: label2style ?? textStyle ?? Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white
              ),
            ),
          )
        ],

      ],
    );
  }
}


