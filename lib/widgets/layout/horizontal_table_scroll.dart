import 'package:material_ui/material_ui.dart';

/// A table wider than its space, scrolled sideways, with a scrollbar always
/// showing along its bottom: a mouse user has no other sign that there are
/// more columns, nor a way to reach them without Shift+wheel.
class HorizontalTableScroll extends StatefulWidget {
  final Widget child;

  /// Room under the table for the scrollbar.
  final EdgeInsetsGeometry padding;

  const HorizontalTableScroll({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.only(bottom: 12),
  });

  @override
  State<HorizontalTableScroll> createState() => _HorizontalTableScrollState();
}

class _HorizontalTableScrollState extends State<HorizontalTableScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      scrollbarOrientation: ScrollbarOrientation.bottom,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        child: widget.child,
      ),
    );
  }
}
