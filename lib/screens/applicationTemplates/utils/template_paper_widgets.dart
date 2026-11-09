import 'package:material_ui/material_ui.dart';

// Pieces of the document preview shared by every template editor: the page,
// the warning banner, headings, prose and table cells. What goes on the page
// is each document's own (`TemplatePreviewPaper`, `BankAdvicePreviewPaper`).

const Color kPaperInk = Color(0xFF212529);

/// Sizes and colours the blocks are drawn with.
class TemplatePaperStyle {
  final Color accent;
  final double size;

  const TemplatePaperStyle({required this.accent, required this.size});

  static const Color mutedColor = Color(0xFF6C757D);

  TextStyle get muted =>
      TextStyle(color: mutedColor, fontSize: size - 1.5, height: 1.4);

  TextStyle get small => TextStyle(fontSize: size - 2.5, height: 1.3);
}

class PaperUnknownPlaceholdersBanner extends StatelessWidget {
  final List<String> keys;

  const PaperUnknownPlaceholdersBanner({super.key, required this.keys});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3CD),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFFFE69C)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: Color(0xFF664D03),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Unknown placeholders — these print as empty text:',
                  style: TextStyle(
                    color: Color(0xFF664D03),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  keys.map((key) => '{{$key}}').join('  '),
                  style: const TextStyle(
                    color: Color(0xFF664D03),
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PaperSectionHeading extends StatelessWidget {
  final String text;
  final Color accent;

  const PaperSectionHeading(this.text, {super.key, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.07),
        border: Border(left: BorderSide(color: accent, width: 3)),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: accent,
          fontWeight: FontWeight.w700,
          fontSize: 8.5,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class PaperCell extends StatelessWidget {
  final String text;
  final TextStyle style;
  final bool right;
  final bool center;

  const PaperCell(
    this.text,
    this.style, {
    super.key,
    this.right = false,
    this.center = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
    child: Text(
      text,
      textAlign: center
          ? TextAlign.center
          : (right ? TextAlign.right : TextAlign.left),
      style: style,
    ),
  );
}

class PaperPendingBlock extends StatelessWidget {
  final String type;

  const PaperPendingBlock({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      margin: const EdgeInsets.only(bottom: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: const Text(
        'Rendering…',
        style: TextStyle(color: TemplatePaperStyle.mutedColor, fontSize: 9),
      ),
    );
  }
}

/// Blank-line-separated paragraphs, newlines kept, `**word**` in bold —
/// mirrors the PDF's `_build_paragraphs`.
class PaperProse extends StatelessWidget {
  final String text;
  final double bottom;

  const PaperProse({super.key, required this.text, this.bottom = 0});

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final paragraph in text.split('\n\n'))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text.rich(TextSpan(children: proseSpans(paragraph))),
            ),
        ],
      ),
    );
  }
}

final RegExp _boldMarker = RegExp(r'\*\*(.+?)\*\*', dotAll: true);

/// One paragraph as spans, with `**marked**` text in bold — the markup the
/// PDF turns into `<b>`. Everything else is literal.
List<InlineSpan> proseSpans(String paragraph) {
  final result = <InlineSpan>[];
  var cursor = 0;
  for (final match in _boldMarker.allMatches(paragraph)) {
    if (match.start > cursor) {
      result.add(TextSpan(text: paragraph.substring(cursor, match.start)));
    }
    result.add(
      TextSpan(
        text: match.group(1),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
    cursor = match.end;
  }
  if (cursor < paragraph.length) {
    result.add(TextSpan(text: paragraph.substring(cursor)));
  }
  return result;
}

/// The A4 sheet the live preview is drawn on: a white page at natural size
/// (595 points wide), with the unknown-placeholder warning above it and a hint
/// inside it for a template with no blocks. Each document supplies the
/// [children] — the resolved blocks — and its own block drawing.
class TemplatePaperFrame extends StatelessWidget {
  static const double pageWidth = 595;
  static const double pageMinHeight = 842;
  static const double horizontalPadding = 40;

  /// The width blocks may use inside the page's padding.
  static const double contentWidth = pageWidth - horizontalPadding * 2;

  final double bodyFontSize;
  final List<String> unknownPlaceholders;
  final String? emptyHint;
  final TemplatePaperStyle style;
  final List<Widget> children;

  const TemplatePaperFrame({
    super.key,
    required this.bodyFontSize,
    required this.style,
    required this.children,
    this.unknownPlaceholders = const [],
    this.emptyHint,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: pageWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unknownPlaceholders.isNotEmpty) ...[
            PaperUnknownPlaceholdersBanner(keys: unknownPlaceholders),
            const SizedBox(height: 8),
          ],
          DefaultTextStyle.merge(
            style: TextStyle(
              color: kPaperInk,
              fontSize: bodyFontSize,
              height: 1.45,
              fontWeight: FontWeight.w400,
              decoration: TextDecoration.none,
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: pageMinHeight),
              padding: const EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 40,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: const Color(0x14000000)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x26000000),
                    blurRadius: 12,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (emptyHint != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        emptyHint!,
                        textAlign: TextAlign.center,
                        style: style.muted,
                      ),
                    ),
                  ...children,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
