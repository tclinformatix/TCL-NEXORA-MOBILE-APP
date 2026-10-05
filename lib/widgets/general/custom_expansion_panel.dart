import 'package:material_ui/material_ui.dart';

class CustomExpansionPanel extends StatefulWidget {
  final Widget header;
  final Widget body;
  final Color backgroundColor;
  final EdgeInsets padding;
  final bool isExpanded;
  final CustomExpansionPanelController? controller;

  const CustomExpansionPanel({
    super.key,
    required this.header,
    required this.body,
    this.backgroundColor = Colors.transparent,
    this.padding = EdgeInsets.zero,
    this.isExpanded = true,
    this.controller,
  });

  @override
  State<CustomExpansionPanel> createState() => _CustomExpansionPanelState();
}

class _CustomExpansionPanelState extends State<CustomExpansionPanel> with TickerProviderStateMixin{
  // control the state of the animation
  late final AnimationController _animationController;

  // animation that generates value depending on tween applied
  late final Animation<double> _animation;

  // define the begin and the end value of an animation
  late final Tween<double> _sizeTween;

  // expansion state
  bool _isExpanded = false;

  CustomExpansionPanelController? _externalController;

  @override
  void initState() {
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.fastOutSlowIn,
    );
    _sizeTween = Tween(begin: 0, end: 1);
    _isExpanded = widget.controller?.value ?? widget.isExpanded;
    _syncAnimationToExpandedState(animate: false);
    _attachExternalController(widget.controller);
    super.initState();
  }

  void _attachExternalController(CustomExpansionPanelController? controller) {
    if (controller == null) return;
    _externalController = controller;
    _externalController!.addListener(_handleExternalControllerChanged);
  }

  void _detachExternalController() {
    _externalController?.removeListener(_handleExternalControllerChanged);
    _externalController = null;
  }

  void _handleExternalControllerChanged() {
    final controller = _externalController;
    if (controller == null) return;
    _isExpanded = controller.value;
    _syncAnimationToExpandedState();
  }

  void _syncAnimationToExpandedState({bool animate = true}) {
    if (!mounted) return;

    if (!animate) {
      _animationController.value = _isExpanded ? 1 : 0;
      return;
    }

    _isExpanded ? _animationController.forward() : _animationController.reverse();
  }

  // dispose the controller to release it from the memory
  @override
  void dispose() {
    _detachExternalController();
    _animationController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CustomExpansionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      _detachExternalController();
      _attachExternalController(widget.controller);
      _isExpanded = widget.controller?.value ?? widget.isExpanded;
      _syncAnimationToExpandedState(animate: false);
      return;
    }

    if (widget.controller == null && oldWidget.isExpanded != widget.isExpanded) {
      _isExpanded = widget.isExpanded;
      _syncAnimationToExpandedState();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: widget.backgroundColor,
      padding: widget.padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          widget.header,

          const SizedBox(height: 4,),

          SizeTransition(
            sizeFactor: _sizeTween.animate(_animation),
            child: widget.body,
          ),
        ],
      ),
    );
  }
}

class CustomExpansionPanelController extends ValueNotifier<bool> {
  CustomExpansionPanelController({bool isExpanded = false}) : super(isExpanded);

  bool get isExpanded => value;

  void expand() {
    value = true;
  }

  void collapse() {
    value = false;
  }

  void toggle() {
    value = !value;
  }
}
