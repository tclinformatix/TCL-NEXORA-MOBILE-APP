import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';

/// The fixed viewport above the editor sheet: the document, fitted to the
/// screen's width, that can be pinched in and out and dragged around.
///
/// 100% is "fit to width". Zooming out stops at [minScale] and in at
/// [maxScale]; double-tap toggles between fit and a closer look. The sheet
/// beneath changes this widget's height as it is dragged, which is why the
/// scale is tied to the width alone — taller or shorter, the page stays the
/// same size and simply shows more or less of itself.
class TemplatePreviewViewport extends StatefulWidget {
  static const double minScale = 0.5;
  static const double maxScale = 4;
  static const double _doubleTapScale = 2.2;

  /// The page to show; given its natural, A4-width size.
  final Widget page;
  final bool loading;

  /// Set when the draft would not save as it stands; the page is dimmed
  /// behind the message.
  final String? error;

  const TemplatePreviewViewport({
    super.key,
    required this.page,
    this.loading = false,
    this.error,
  });

  @override
  State<TemplatePreviewViewport> createState() =>
      _TemplatePreviewViewportState();
}

class _TemplatePreviewViewportState extends State<TemplatePreviewViewport>
    with SingleTickerProviderStateMixin {
  final TransformationController _controller = TransformationController();
  late final AnimationController _animation;
  Animation<Matrix4>? _tween;
  Offset _doubleTapAt = Offset.zero;
  double? _lastWidth;

  @override
  void initState() {
    super.initState();
    _animation =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addListener(() {
          final tween = _tween;
          if (tween != null) _controller.value = tween.value;
        });
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  double get _scale => _controller.value.getMaxScaleOnAxis();

  void _animateTo(Matrix4 target) {
    _tween = Matrix4Tween(
      begin: _controller.value,
      end: target,
    ).animate(CurvedAnimation(parent: _animation, curve: Curves.easeOutCubic));
    _animation.forward(from: 0);
  }

  void _fit() => _animateTo(Matrix4.identity());

  void _onDoubleTap() {
    if (_scale > 1.05) {
      _fit();
      return;
    }
    const target = TemplatePreviewViewport._doubleTapScale;
    final scene = _controller.toScene(_doubleTapAt);
    _animateTo(
      Matrix4.identity()
        ..translateByDouble(
          _doubleTapAt.dx - target * scene.dx,
          _doubleTapAt.dy - target * scene.dy,
          0,
          1,
        )
        ..scaleByDouble(target, target, 1, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: Color.alphaBlend(Colors.black26, dark
          ? AppTheme.primaryBackgroundColorDark
          : AppTheme.primaryBackgroundColor),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          // A new width (rotation, split screen) is a new fit.
          if (_lastWidth != null && _lastWidth != width) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _controller.value = Matrix4.identity();
            });
          }
          _lastWidth = width;

          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onDoubleTapDown: (details) =>
                      _doubleTapAt = details.localPosition,
                  onDoubleTap: _onDoubleTap,
                  child: InteractiveViewer(
                    transformationController: _controller,
                    constrained: false,
                    minScale: TemplatePreviewViewport.minScale,
                    maxScale: TemplatePreviewViewport.maxScale,
                    // Room to pan past the page edges; the margin is also what
                    // lets the page be zoomed out below the viewport's size.
                    boundaryMargin: EdgeInsets.symmetric(
                      horizontal: width * 0.5,
                      vertical: height * 0.5,
                    ),
                    child: SizedBox(
                      width: width,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: widget.error != null
                              ? 0.35
                              : (widget.loading ? 0.85 : 1),
                          child: FittedBox(
                            fit: BoxFit.fitWidth,
                            alignment: Alignment.topCenter,
                            child: widget.page,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.loading)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (widget.error != null)
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: _ErrorBanner(message: widget.error!),
                ),
              Positioned(
                right: 8,
                bottom: 8,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final scale = _scale;
                    final atFit = (scale - 1).abs() < 0.02;
                    return AnimatedOpacity(
                      duration: const Duration(milliseconds: 150),
                      opacity: atFit ? 0 : 1,
                      child: IgnorePointer(
                        ignoring: atFit,
                        child: ActionChip(
                          avatar: const Icon(
                            Icons.fit_screen_rounded,
                            size: 16,
                          ),
                          label: Text('${(scale * 100).round()}%'),
                          tooltip: 'Fit to width',
                          onPressed: _fit,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 2,
      color: theme.colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: theme.colorScheme.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 110),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'This template will not save as it stands.',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
