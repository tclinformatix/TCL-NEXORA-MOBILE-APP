import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class TimelineEntry extends StatefulWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? titleLeading;
  final Widget? titleTrailing;
  final Widget? body;
  final Widget? nodeChild;
  final Color? color;
  final Color? expandedColor;
  final Color? backgroundColor;
  final double? nodeSize;
  final double? connectorThickness;
  final bool? isExpansible;
  final bool? isLastEntry;

  const TimelineEntry({
    super.key,
    required this.title,
    this.subtitle,
    this.titleLeading,
    this.titleTrailing,
    this.body,
    this.nodeChild,
    this.color,
    this.expandedColor,
    this.backgroundColor,
    this.nodeSize,
    this.connectorThickness,
    this.isExpansible,
    this.isLastEntry = false,
  });

  @override
  State<TimelineEntry> createState() => _TimelineEntryState();
}

class _TimelineEntryState extends State<TimelineEntry> {
  final ExpansibleController _timelineEntryExpansibleController =
      ExpansibleController();

  @override
  void initState() {
    if (widget.isExpansible == false) {
      _timelineEntryExpansibleController.expand();
    }
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    Color accentColor = widget.color ?? AppTheme.primaryColor;
    double nodeSize = widget.nodeSize ?? 20;
    double connectorThickness = widget.connectorThickness ?? 4;
    double connectorLeftMargin = ((nodeSize) / 2) - (connectorThickness / 2);
    if (connectorLeftMargin < 0) {
      connectorLeftMargin = 0;
    }
    double connectorRightMargin = 12;
    return Stack(
      children: [
        Container(
          margin: EdgeInsets.only(left: connectorLeftMargin),
          width: double.infinity,
          decoration: BoxDecoration(
            border: BoxBorder.fromLTRB(
              left: BorderSide(
                color: _timelineEntryExpansibleController.isExpanded
                    ? widget.expandedColor ?? accentColor
                    : widget.isLastEntry == true
                    ? Colors.transparent
                    : accentColor,
                width: connectorThickness,
              ),
            ),
          ),
          padding: EdgeInsets.only(
            left: connectorLeftMargin + connectorRightMargin,
          ),
          child: Expansible(
            controller: _timelineEntryExpansibleController,
            headerBuilder: (context, animation) {
              return ConstrainedBox(
                constraints: BoxConstraints(minHeight: nodeSize + 18),
                child: Row(
                  children: [
                    widget.titleLeading ?? const SizedBox.shrink(),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: widget.title),
                              const SizedBox(width: 6),
                              widget.titleTrailing ?? const SizedBox.shrink(),
                            ],
                          ),
                          const SizedBox(height: 4),
                          widget.subtitle ?? const SizedBox.shrink(),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
            bodyBuilder: (context, animation) {
              return widget.body ?? const SizedBox.shrink();
            },
            expansibleBuilder: (context, header, body, animation) {
              return InkWell(
                splashFactory: _timelineEntryExpansibleController.isExpanded
                    ? NoSplash.splashFactory
                    : null,
                onTap: widget.isExpansible == false
                    ? null
                    : () {
                        if (_timelineEntryExpansibleController.isExpanded) {
                          _timelineEntryExpansibleController.collapse();
                          setState(() {});
                        } else {
                          _timelineEntryExpansibleController.expand();
                          setState(() {});
                        }
                      },
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      header,
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: widget.isLastEntry == true ? 0 : 16,
                        ),
                        child: body,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(0, 10, 12, 8),
            color:
                widget.backgroundColor ??
                Theme.of(context).scaffoldBackgroundColor,
            alignment: Alignment.center,
            child: Container(
              width: nodeSize,
              height: nodeSize,
              decoration: BoxDecoration(
                color: _timelineEntryExpansibleController.isExpanded
                    ? widget.expandedColor ?? accentColor
                    : accentColor,
                shape: BoxShape.circle,
                // border: BoxBorder.all(
                //   color: widget.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
                //   width: 8
                // )
              ),
              child: widget.nodeChild == null
                  ? null
                  : Padding(
                      padding: EdgeInsets.all(nodeSize * 0.18),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: widget.nodeChild,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
