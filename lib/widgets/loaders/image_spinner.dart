import 'package:material_ui/material_ui.dart';

class ImageSpinner extends StatefulWidget {
  /// The widget to be used as the spinning object, preferably an image.
  final Widget child;
  /// The number of turns per second.
  final double speed;
  const ImageSpinner({super.key, required this.child, required this.speed});

  @override
  State<ImageSpinner> createState() => _ImageSpinnerState();
}

class _ImageSpinnerState extends State<ImageSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    duration: Duration(
      milliseconds: 1000 ~/ widget.speed,
    ),
    vsync: this,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: RotationTransition(
        turns: _controller,
        child: widget.child,
      ),
    );
  }
}