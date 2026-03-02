import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TimelineEntry extends StatefulWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? titleLeading;
  final Widget? titleTrailing;
  final Widget? body;
  final Color? color;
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
    this.color,
    this.nodeSize,
    this.connectorThickness,
    this.isExpansible,
    this.isLastEntry = false,
  });

  @override
  State<TimelineEntry> createState() => _TimelineEntryState();
}

class _TimelineEntryState extends State<TimelineEntry> {
  final ExpansibleController _timelineEntryExpansibleController = ExpansibleController();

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
    double nodeSize = widget.nodeSize ?? 40;
    double connectorThickness = widget.connectorThickness ?? 4;
    double connectorMargin = (nodeSize / 2) - (connectorThickness / 2);
    return Stack(
      children: [
        Container(
          margin: EdgeInsets.only(left: connectorMargin),
          width: double.infinity,
          decoration: BoxDecoration(
            border: BoxBorder.fromLTRB(
              left: BorderSide(
                color: accentColor,
                width: connectorThickness,
              )
            )
          ),
          padding: EdgeInsets.only(left: connectorMargin),
          child: Expansible(
            controller: _timelineEntryExpansibleController,
            headerBuilder: (context, animation) {
              return InkWell(
                onTap: widget.isExpansible == false ? null : () {
                  if (_timelineEntryExpansibleController.isExpanded) {
                    _timelineEntryExpansibleController.collapse();
                  }
                  else {
                    _timelineEntryExpansibleController.expand();
                  }
                },
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: nodeSize),
                  child: Row(
                    children: [
                      widget.titleLeading ?? const SizedBox.shrink(),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          widget.title,
                          const SizedBox(height: 4),
                          widget.subtitle ?? const SizedBox.shrink(),
                        ],
                      )),
                      const SizedBox(width: 6),
                      widget.titleTrailing ?? const SizedBox.shrink(),
                    ],
                  ),
                ),
              );
            },
            bodyBuilder: (context, animation) {
              return widget.body ?? const SizedBox.shrink();
            },
            expansibleBuilder: (context, header, body, animation) {
              return Padding(
                padding: const EdgeInsets.only(left: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header,
                    Padding(
                      padding: EdgeInsets.only(bottom: widget.isLastEntry == true ? 0 : 16),
                      child: body,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          child: Container(
            width: nodeSize,
            height: nodeSize,
            decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
                border: BoxBorder.all(color: Theme.of(context).scaffoldBackgroundColor, width: 8)
            ),
          ),
        )
      ],
    );
  }
}