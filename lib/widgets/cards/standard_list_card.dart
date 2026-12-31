import 'package:material_ui/material_ui.dart';

import '../../theme/app_status_colors.dart';
import '../general/chips.dart';
import '../general/text_item_display_widgets.dart';

/// A status for [StandardListCard]'s top right corner.
typedef CardStatus = ({String label, Color color});

/// One "Title: value" of a [StandardListCard]'s details.
class CardDetail {
  final String title;
  final String value;
  final Color? valueColor;
  final int? maxLines;

  const CardDetail(this.title, this.value, {this.valueColor, this.maxLines});
}

/// The layout of a list card.
///
/// - the status, a [SolidColorChip], is the top right corner;
/// - the top left is [tag], a `GenericChip` for the one other thing worth a
///   chip, or, when there is none, the primary [title]. With a tag the title
///   comes under it;
/// - [subtitle] is what immediately relates to the title, as plain text;
/// - [details] are `TitleValueText`s in a `Wrap` on a translucent blue-grey
///   panel;
/// - [footer] is the plain created / updated line, for a list whose web table
///   has that column, and [footerChips] sit at its end;
/// - [menu] is the card's popup menu, to the right of the status.
class StandardListCard extends StatelessWidget {
  final Widget? tag;
  final String? title;
  final String? subtitle;
  final CardStatus? status;
  final List<CardDetail> details;
  final String? footer;
  final List<Widget> footerChips;
  final Widget? menu;
  final VoidCallback? onTap;

  /// Vertical only inside a `SelectableListItem`, which insets the row itself.
  final EdgeInsetsGeometry margin;

  static const defaultMargin = EdgeInsets.symmetric(
    vertical: 6,
    horizontal: 16,
  );

  const StandardListCard({
    super.key,
    this.tag,
    this.title,
    this.subtitle,
    this.status,
    this.details = const [],
    this.footer,
    this.footerChips = const [],
    this.menu,
    this.onTap,
    this.margin = defaultMargin,
  }) : assert(
         tag != null || title != null,
         'A card needs a tag or a title for its top left.',
       );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final titleStyle = textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.bold,
    );
    final statusChip = status == null
        ? null
        : SolidColorChip(
            label: status!.label,
            color: status!.color,
            fontSize: textTheme.labelLarge?.fontSize,
          );
    final titleText = title == null
        ? null
        : Text(
            title!,
            style: titleStyle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          );

    return Card(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: 10,
                        right: menu == null ? 10 : 4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          if (tag != null)
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [?tag, ?statusChip],
                              ),
                            )
                          else
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 12,
                              children: [
                                Expanded(child: titleText!),
                                ?statusChip,
                              ],
                            ),
                          if (tag != null) ?titleText,
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: textTheme.labelLarge,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ),
                  ?menu,
                ],
              ),

              if (details.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    color: AppStatusColors.base(StatusTone.neutral).withAlpha(40),
                  ),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 2,
                    children: [
                      for (final detail in details)
                        TitleValueText(
                          title: '${detail.title}:',
                          value: detail.value,
                          style: textTheme.labelLarge,
                          valueStyle: detail.valueColor == null
                              ? null
                              : textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: detail.valueColor,
                                ),
                          maxLines: detail.maxLines,
                          textOverflow: detail.maxLines == null
                              ? null
                              : TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),

              if (footer != null || footerChips.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (footer != null)
                          Text(footer!, style: textTheme.labelLarge),
                        if (footerChips.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: footerChips,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
