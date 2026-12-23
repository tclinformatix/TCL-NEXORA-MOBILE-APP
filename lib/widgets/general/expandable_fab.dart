import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

@immutable
class ExpandableFab extends StatefulWidget {
  const ExpandableFab({
    super.key,
    this.initialOpen,
    this.distance,
    required this.children,
  });

  static const double minDistance = 50;
  static const double maxDistance = 120;

  /// The distance for [count] buttons: they share a quarter circle, so more of
  /// them need a wider one to stay apart. Sized for [ActionButton] (44 across);
  /// six or more would overlap even at [maxDistance].
  static double distanceFor(int count) => switch (count) {
    <= 1 => minDistance,
    2 => 55,
    3 => 70,
    4 => 95,
    _ => maxDistance,
  };

  final bool? initialOpen;

  /// How far the buttons fan out. Leave it out to have it follow the number of
  /// buttons ([distanceFor]).
  final double? distance;
  final List<Widget> children;

  @override
  State<ExpandableFab> createState() => _ExpandableFabState();
}

class _ExpandableFabState extends State<ExpandableFab> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _expandAnimation;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _open = widget.initialOpen ?? false;
    _controller = AnimationController(
      value: _open ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );
    _expandAnimation = CurvedAnimation(
      curve: Curves.fastOutSlowIn,
      reverseCurve: Curves.easeOutQuad,
      parent: _controller,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _open = !_open;
      if (_open) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  void _closeFab() {
    if (!_open) return;

    setState(() {
      _open = false;
      _controller.reverse();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        alignment: Alignment.bottomRight,
        clipBehavior: Clip.none,
        children: [
          if (_open)...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeFab,
                onPanDown: (_) => _closeFab(),
                onHorizontalDragDown: (_) => _closeFab(),
                onVerticalDragDown: (_) => _closeFab(),
                onScaleStart: (_) => _closeFab(),
                onLongPressStart: (_) => _closeFab(),
                onForcePressStart: (_) => _closeFab(),
                child: const SizedBox(),
              ),
            ),
          ],

          ..._buildExpandingActionButtons(),

          if (_open)...[
            _buildTapToCloseFab()
          ]
          else...[
            _buildTapToOpenFab(),
          ],

        ],
      ),
    );
  }

  List<Widget> _buildExpandingActionButtons() {
    final children = <Widget>[];
    final count = widget.children.length;
    final step = 90.0 / (count - 1);
    final distance = widget.distance ?? ExpandableFab.distanceFor(count);
    for (
    var i = 0, angleInDegrees = 0.0;
    i < count;
    i++, angleInDegrees += step
    ) {
      children.add(
        _ExpandingActionButton(
          directionInDegrees: angleInDegrees,
          maxDistance: distance,
          progress: _expandAnimation,
          child: widget.children[i],
        ),
      );
    }
    return children;
  }

  Widget _buildTapToCloseFab() {
    return SizedBox(
      width: 56,
      height: 56,
      child: Center(
        child: Tooltip(
          message: 'Collapse Actions',
          child: Material(
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            elevation: 4,
            child: InkWell(
              onTap: _toggle,
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.close),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTapToOpenFab() {
    return IgnorePointer(
      ignoring: _open,
      child: AnimatedContainer(
        transformAlignment: Alignment.center,
        transform: Matrix4.diagonal3Values(
          _open ? 0.7 : 1.0,
          _open ? 0.7 : 1.0,
          1.0,
        ),
        duration: const Duration(milliseconds: 250),
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
        child: AnimatedOpacity(
          opacity: _open ? 0.0 : 1.0,
          curve: const Interval(0.25, 1.0, curve: Curves.easeInOut),
          duration: const Duration(milliseconds: 250),
          child: FloatingActionButton(
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
            onPressed: _toggle,
            tooltip: 'Open Actions',
            child: const Icon(Icons.create),
          ),
        ),
      ),
    );
  }
}

@immutable
class ActionButton extends StatelessWidget {
  const ActionButton({super.key, this.onPressed, required this.icon, this.color, required this.tooltip});

  final VoidCallback? onPressed;
  final IconData icon;
  final Color? color;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        color: color ?? theme.colorScheme.secondary,
        elevation: 4,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsetsGeometry.all(10),
            child: Icon(icon, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

@immutable
class _ExpandingActionButton extends StatelessWidget {
  const _ExpandingActionButton({
    required this.directionInDegrees,
    required this.maxDistance,
    required this.progress,
    required this.child,
  });

  final double directionInDegrees;
  final double maxDistance;
  final Animation<double> progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) {
        final offset = Offset.fromDirection(
          directionInDegrees * (math.pi / 180.0),
          progress.value * maxDistance,
        );
        return Positioned(
          right: 4.0 + offset.dx,
          bottom: 4.0 + offset.dy,
          child: Transform.rotate(
            angle: (1.0 - progress.value) * math.pi / 2,
            child: child!,
          ),
        );
      },
      child: FadeTransition(opacity: progress, child: child),
    );
  }
}


