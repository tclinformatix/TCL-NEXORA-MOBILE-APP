import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'rich_text_document.dart';

/// Shows HTML from a rich text field (see [RichTextEditor]) read-only, with its
/// headings, quotes, lists, bold / italic / underline / strike-through and links.
class RichTextView extends StatefulWidget {
  final String html;
  final TextStyle? style;

  /// Shown when there is no text.
  final Widget? empty;

  const RichTextView({super.key, required this.html, this.style, this.empty});

  @override
  State<RichTextView> createState() => _RichTextViewState();
}

class _RichTextViewState extends State<RichTextView> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  Future<void> _open(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Nothing to open it with: the link stays plain text.
    }
  }

  List<InlineSpan> _spans(RichLine line, TextStyle base, ColorScheme scheme) {
    return [
      for (final span in line.spans)
        TextSpan(
          text: span.text,
          style: base.copyWith(
            fontWeight: span.style & RichStyle.bold != 0
                ? FontWeight.w700
                : null,
            fontStyle: span.style & RichStyle.italic != 0
                ? FontStyle.italic
                : null,
            color: span.link != null ? scheme.primary : null,
            decoration: TextDecoration.combine([
              if (span.style & RichStyle.underline != 0 || span.link != null)
                TextDecoration.underline,
              if (span.style & RichStyle.strike != 0)
                TextDecoration.lineThrough,
            ]),
          ),
          recognizer: span.link == null
              ? null
              : (TapGestureRecognizer()..onTap = () => _open(span.link!)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final theme = Theme.of(context);
    final base =
        widget.style ??
        theme.textTheme.bodyMedium?.copyWith(fontSize: 14) ??
        const TextStyle();
    final document = RichDocument.fromHtml(widget.html);
    if (document.isBlank) return widget.empty ?? const SizedBox.shrink();

    final children = <Widget>[];
    var n = 0;
    for (final line in document.lines) {
      n = line.block == RichBlock.ordered ? n + 1 : 0;
      final size = base.fontSize ?? 14;
      final lineStyle = switch (line.block) {
        RichBlock.heading1 => base.copyWith(
          fontSize: size * 1.5,
          fontWeight: FontWeight.w700,
        ),
        RichBlock.heading2 => base.copyWith(
          fontSize: size * 1.25,
          fontWeight: FontWeight.w700,
        ),
        RichBlock.quote => base.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
        _ => base,
      };
      final text = line.isEmpty
          ? const SizedBox(height: 8)
          : Text.rich(
              TextSpan(
                style: lineStyle,
                children: _spans(line, lineStyle, theme.colorScheme),
              ),
            );
      Widget row = text;
      if (line.block.isList) {
        row = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              child: Text(
                line.block == RichBlock.bullet ? '•' : '$n.',
                style: lineStyle,
              ),
            ),
            Expanded(child: text),
          ],
        );
      } else if (line.block == RichBlock.quote) {
        row = Container(
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: theme.colorScheme.outlineVariant,
                width: 3,
              ),
            ),
          ),
          child: text,
        );
      }
      children.add(
        Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: row),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}
