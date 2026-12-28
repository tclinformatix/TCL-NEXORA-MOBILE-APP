import 'package:fading_edge_scrollview/fading_edge_scrollview.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/nexoraAi/nexora_ai_models.dart';
import '../../../theme/app_theme.dart';

/// Long answers collapse (web: 8 rows, 6 lines) so one list of approvals does
/// not push the conversation out of view.
const int nexoraAiCollapsedRows = 8;
const int nexoraAiCollapsedLines = 6;

/// The panel everything under a reply sits in.
class NexoraAiPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;

  const NexoraAiPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor ?? scheme.outlineVariant.withAlpha(120),
        ),
      ),
      child: child,
    );
  }
}

/// "Show all N rows" / "Show less".
class NexoraAiMoreButton extends StatelessWidget {
  final bool open;
  final String label;
  final VoidCallback onPressed;

  const NexoraAiMoreButton({
    super.key,
    required this.open,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: AnimatedRotation(
        turns: open ? 0.5 : 0,
        duration: const Duration(milliseconds: 200),
        child: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
      ),
      label: Text(open ? 'Show less' : label),
    );
  }
}

/// The tools' results under a reply: tables, or text boxes.
class NexoraAiFindings extends StatelessWidget {
  final List<NexoraAiFinding> findings;

  const NexoraAiFindings({super.key, required this.findings});

  @override
  Widget build(BuildContext context) {
    final visible = nexoraAiVisibleFindings(findings);
    if (visible.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          visible[i].isTable
              ? NexoraAiFindingTable(display: visible[i].display!)
              : NexoraAiFindingText(text: visible[i].text.trim()),
        ],
      ],
    );
  }
}

/// A result laid out as a table. Cells are drawn as they came; nothing is
/// computed here.
class NexoraAiFindingTable extends StatefulWidget {
  final NexoraAiFindingDisplay display;

  const NexoraAiFindingTable({super.key, required this.display});

  @override
  State<NexoraAiFindingTable> createState() => _NexoraAiFindingTableState();
}

class _NexoraAiFindingTableState extends State<NexoraAiFindingTable> {
  bool _open = false;
  final ScrollController _sideways = ScrollController();

  @override
  void dispose() {
    _sideways.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final display = widget.display;
    final long = display.rows.length > nexoraAiCollapsedRows;
    final rows = long && !_open
        ? display.rows.take(nexoraAiCollapsedRows).toList()
        : display.rows;
    final columnCount = [
      display.columns.length,
      for (final row in display.rows) row.length,
    ].reduce((a, b) => a > b ? a : b);

    Widget cell(String text, int column, {bool header = false}) {
      final right = display.isRightAligned(column);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Text(
            text,
            textAlign: right ? TextAlign.right : TextAlign.left,
            style: header
                ? theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  )
                : theme.textTheme.bodySmall?.copyWith(
                    fontFeatures: right
                        ? const [FontFeature.tabularFigures()]
                        : null,
                  ),
          ),
        ),
      );
    }

    List<Widget> padded(List<String> values, {bool header = false}) => [
      for (var c = 0; c < columnCount; c++)
        cell(c < values.length ? values[c] : '', c, header: header),
    ];

    return NexoraAiPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (display.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                display.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (display.facts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: NexoraAiFactChips(facts: display.facts, dense: true),
            ),
          if (columnCount > 0)
            ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: display.title.isEmpty && display.facts.isEmpty
                    ? const Radius.circular(14)
                    : Radius.zero,
              ),
              // At least as wide as the panel (columns share what is left
              // over); wider tables scroll sideways.
              child: LayoutBuilder(
                // The cut edge fades, so a wider table reads as scrollable.
                builder: (context, constraints) =>
                    FadingEdgeScrollView.fromSingleChildScrollView(
                      gradientFractionOnEnd: 0.12,
                      gradientFractionOnStart: 0.12,
                      child: SingleChildScrollView(
                        controller: _sideways,
                        scrollDirection: Axis.horizontal,
                        child: AnimatedSize(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: constraints.maxWidth,
                            ),
                            child: Table(
                              defaultColumnWidth: const IntrinsicColumnWidth(
                                flex: 1,
                              ),
                              defaultVerticalAlignment:
                                  TableCellVerticalAlignment.middle,
                              children: [
                                if (display.columns.isNotEmpty)
                                  TableRow(
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerHighest,
                                    ),
                                    children: padded(
                                      display.columns,
                                      header: true,
                                    ),
                                  ),
                                for (var r = 0; r < rows.length; r++)
                                  TableRow(
                                    decoration: BoxDecoration(
                                      color: r.isOdd
                                          ? scheme.surfaceContainer.withAlpha(
                                              140,
                                            )
                                          : null,
                                      border: Border(
                                        top: BorderSide(
                                          color: scheme.outlineVariant
                                              .withAlpha(70),
                                        ),
                                      ),
                                    ),
                                    children: padded(rows[r]),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
              ),
            ),
          if (long)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: NexoraAiMoreButton(
                  open: _open,
                  label: 'Show all ${display.rows.length} rows',
                  onPressed: () => setState(() => _open = !_open),
                ),
              ),
            ),
          for (final note in display.notes)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: Text(
                note,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

/// A result as text, collapsed after [nexoraAiCollapsedLines] lines.
class NexoraAiFindingText extends StatefulWidget {
  final String text;

  const NexoraAiFindingText({super.key, required this.text});

  @override
  State<NexoraAiFindingText> createState() => _NexoraAiFindingTextState();
}

class _NexoraAiFindingTextState extends State<NexoraAiFindingText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final lines = widget.text.split('\n');
    final long = lines.length > nexoraAiCollapsedLines;
    return NexoraAiPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Text(
              long && !_open
                  ? lines.take(nexoraAiCollapsedLines).join('\n')
                  : widget.text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(height: 1.45),
            ),
          ),
          if (long)
            NexoraAiMoreButton(
              open: _open,
              label: 'Show all ${lines.length} lines',
              onPressed: () => setState(() => _open = !_open),
            ),
        ],
      ),
    );
  }
}

/// The turn's own figures, as label/value chips.
class NexoraAiFactChips extends StatelessWidget {
  final List<NexoraAiFact> facts;
  final bool dense;

  const NexoraAiFactChips({super.key, required this.facts, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final fact in facts)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: dense ? 5 : 7,
            ),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withAlpha(dense ? 14 : 20),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.primaryColor.withAlpha(40)),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${fact.label}  ',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  TextSpan(
                    text: fact.value,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

/// Links into the app. [onOpen] gets the web path the server built.
class NexoraAiReferenceChips extends StatelessWidget {
  final List<NexoraAiReference> references;
  final ValueChanged<String> onOpen;

  const NexoraAiReferenceChips({
    super.key,
    required this.references,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final reference in references)
          ActionChip(
            avatar: const Icon(
              Icons.north_east_rounded,
              size: 16,
              color: AppTheme.primaryColor,
            ),
            label: Text(reference.label),
            labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.primaryColor,
              fontWeight: FontWeight.w600,
            ),
            visualDensity: VisualDensity.compact,
            backgroundColor: scheme.surface,
            side: BorderSide(color: AppTheme.primaryColor.withAlpha(80)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            onPressed: () => onOpen(reference.href),
          ),
      ],
    );
  }
}

/// A small note under a turn: "Assumed: …", "Stopped", or why it failed.
class NexoraAiTurnNote extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool error;

  const NexoraAiTurnNote({
    super.key,
    required this.icon,
    required this.text,
    this.error = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error ? AppTheme.dangerColor : scheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// A BOQ document the assistant started reading. Reviewing the lines and
/// importing them into ERP is a desk job, done on the web.
class NexoraAiBoqNote extends StatelessWidget {
  const NexoraAiBoqNote({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return NexoraAiPanel(
      child: Row(
        children: [
          const Icon(Icons.description_outlined, color: AppTheme.primaryColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Reading this BOQ document. Review and import its lines from '
              'Nexora AI on the web.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Three dots, between sending and the reply's first word.
class NexoraAiTypingIndicator extends StatefulWidget {
  const NexoraAiTypingIndicator({super.key});

  @override
  State<NexoraAiTypingIndicator> createState() =>
      _NexoraAiTypingIndicatorState();
}

class _NexoraAiTypingIndicatorState extends State<NexoraAiTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Nexora AI is thinking',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
        ),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                _dot(i, scheme),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(int index, ColorScheme scheme) {
    // Each dot rises and fades in turn.
    final t = (_controller.value - index * 0.18) % 1.0;
    final wave = t < 0.5
        ? Curves.easeInOut.transform(t * 2)
        : Curves.easeInOut.transform((1 - t) * 2);
    return Transform.translate(
      offset: Offset(0, -3 * wave),
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withAlpha((90 + 165 * wave).round()),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
