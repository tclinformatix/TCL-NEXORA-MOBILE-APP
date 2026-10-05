import 'package:fading_edge_scrollview/fading_edge_scrollview.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/signatory_layer_models.dart';
import '../../../theme/app_theme.dart';

/// `Company › Location › Leave Type › Signatory Layers`, all four steps
/// rendered from the start. The current step sits in a highlighted container,
/// earlier steps are tappable to go back, later ones are dimmed.
class SignatoryLayerStepBreadcrumb extends StatefulWidget {
  final SignatoryLayerStep currentStep;

  /// Label for each step; changes to the picked item's name once chosen.
  final String Function(SignatoryLayerStep step) labelFor;
  final ValueChanged<SignatoryLayerStep> onStepTap;

  const SignatoryLayerStepBreadcrumb({
    super.key,
    required this.currentStep,
    required this.labelFor,
    required this.onStepTap,
  });

  static const double height = 36;

  @override
  State<SignatoryLayerStepBreadcrumb> createState() =>
      _SignatoryLayerStepBreadcrumbState();
}

class _SignatoryLayerStepBreadcrumbState extends State<SignatoryLayerStepBreadcrumb> {
  final _controller = ScrollController();

  final _keys = {
    for (final step in SignatoryLayerStep.values) step: GlobalKey(),
  };

  static const _icons = {
    SignatoryLayerStep.company: Icons.apartment_rounded,
    SignatoryLayerStep.location: Icons.location_on_outlined,
    SignatoryLayerStep.leaveType: Icons.event_note_outlined,
    SignatoryLayerStep.layers: Icons.layers_outlined,
  };

  @override
  void initState() {
    super.initState();
    _scrollToCurrent();
  }

  @override
  void dispose() {
    super.dispose();
    _controller.dispose();
  }

  @override
  void didUpdateWidget(covariant SignatoryLayerStepBreadcrumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentStep != widget.currentStep) _scrollToCurrent();
  }

  /// Long names can push the current step off-screen in a narrow layout.
  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _keys[widget.currentStep]?.currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: SignatoryLayerStepBreadcrumb.height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            if (SignatoryLayerStep.values.indexOf(widget.currentStep) > 0)...[
              // Add a go back button
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  widget.onStepTap(
                    SignatoryLayerStep.values[
                      SignatoryLayerStep.values.indexOf(widget.currentStep) - 1
                    ]
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: Colors.blueGrey.withAlpha(40),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      Icon(
                        Icons.arrow_back,
                        size: Theme.of(context).textTheme.bodyMedium?.fontSize,
                      ),
                      Text(
                        'Back',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: FadingEdgeScrollView.fromSingleChildScrollView(
                child: SingleChildScrollView(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      for (final step in SignatoryLayerStep.values) ...[
                        if (step.index > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                        _StepChip(
                          key: _keys[step],
                          icon: _icons[step]!,
                          label: widget.labelFor(step),
                          state: step == widget.currentStep
                              ? _StepState.current
                              : step.index < widget.currentStep.index
                              ? _StepState.completed
                              : _StepState.upcoming,
                          onTap: () => widget.onStepTap(step),
                        ),
                      ],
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

enum _StepState { current, completed, upcoming }

class _StepChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final _StepState state;
  final VoidCallback onTap;

  const _StepChip({
    super.key,
    required this.icon,
    required this.label,
    required this.state,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCurrent = state == _StepState.current;
    final isUpcoming = state == _StepState.upcoming;
    final color = isCurrent
        ? AppTheme.primaryColor
        : isUpcoming
        ? theme.hintColor
        : theme.textTheme.labelLarge?.color ?? theme.hintColor;
    return Semantics(
      button: state == _StepState.completed,
      selected: isCurrent,
      child: Material(
        color: isCurrent
            ? AppTheme.primaryColor.withAlpha(30)
            : Colors.transparent,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isCurrent
                ? AppTheme.primaryColor
                : theme.dividerColor.withAlpha(isUpcoming ? 90 : 255),
          ),
        ),
        child: InkWell(
          customBorder: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          onTap: state == _StepState.completed ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(icon, size: 16, color: color),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: color,
                        fontWeight: isCurrent ? FontWeight.bold : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
