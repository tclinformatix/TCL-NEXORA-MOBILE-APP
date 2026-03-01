import 'package:flutter/material.dart';

class TitleValueText extends StatelessWidget {
  final String title;
  final String value;
  final TextStyle? style;
  final TextStyle? valueStyle;

  const TitleValueText({super.key, required this.title, required this.value, this.style, this.valueStyle,});

  @override
  Widget build(BuildContext context) {
    return RichText(
        text: TextSpan(
            children: [
              TextSpan(
                text: title,
                style: (style ?? Theme.of(context).textTheme.bodyMedium)?.copyWith(
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withAlpha(160)
                ),
              ),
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
            ]
        )
    );
  }
}