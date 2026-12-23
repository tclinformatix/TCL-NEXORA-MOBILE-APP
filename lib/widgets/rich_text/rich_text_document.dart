// A small, dependency-free model of the HTML the ERP stores in rich text
// fields (terms and conditions, remarks, descriptions): what a Quill editor on
// the web produces and reads back.
//
// Supported: paragraphs, two heading levels, block quotes, bullet and numbered
// lists, and bold / italic / underline / strike-through / links inside a line.
// Anything else in the HTML (tables, images, colours, fonts) is read as its
// text, so a field edited here never loses words, only decoration the editor
// cannot draw.

/// What a whole line is.
enum RichBlock { paragraph, heading1, heading2, quote, bullet, ordered }

extension RichBlockKind on RichBlock {
  bool get isList => this == RichBlock.bullet || this == RichBlock.ordered;
}

/// Inline formats, combined as bit flags in [RichSpan.style].
abstract final class RichStyle {
  static const int bold = 1;
  static const int italic = 2;
  static const int underline = 4;
  static const int strike = 8;
}

/// A run of text sharing one inline format.
class RichSpan {
  final String text;
  final int style;
  final String? link;

  const RichSpan(this.text, {this.style = 0, this.link});

  bool sameFormat(RichSpan other) => style == other.style && link == other.link;
}

/// One line (a paragraph, a heading, a list item...).
class RichLine {
  final RichBlock block;
  final List<RichSpan> spans;

  const RichLine(this.block, this.spans);

  String get text => spans.map((s) => s.text).join();

  bool get isEmpty => text.isEmpty;
}

class RichDocument {
  final List<RichLine> lines;

  /// Always at least one (empty) line.
  RichDocument(List<RichLine> lines)
    : lines = lines.isEmpty ? const [RichLine(RichBlock.paragraph, [])] : lines;

  factory RichDocument.empty() => RichDocument(const []);

  factory RichDocument.fromHtml(String html) => _HtmlReader(html).read();

  /// The words, one line each, without any markup.
  String get plainText => lines.map((l) => l.text).join('\n');

  /// Nothing but blank space.
  bool get isBlank => plainText.trim().isEmpty;

  /// The HTML a web Quill editor would write for this document.
  String toHtml() {
    final out = StringBuffer();
    RichBlock? open;
    void close() {
      if (open == RichBlock.bullet) out.write('</ul>');
      if (open == RichBlock.ordered) out.write('</ol>');
      open = null;
    }

    for (final line in lines) {
      final block = line.block;
      if (block.isList) {
        if (open != block) {
          close();
          out.write(block == RichBlock.bullet ? '<ul>' : '<ol>');
          open = block;
        }
      } else {
        close();
      }
      final content = line.isEmpty ? '<br>' : _inlineHtml(line.spans);
      switch (block) {
        case RichBlock.paragraph:
          out.write('<p>$content</p>');
        case RichBlock.heading1:
          out.write('<h1>$content</h1>');
        case RichBlock.heading2:
          out.write('<h2>$content</h2>');
        case RichBlock.quote:
          out.write('<blockquote>$content</blockquote>');
        case RichBlock.bullet:
        case RichBlock.ordered:
          out.write('<li>$content</li>');
      }
    }
    close();
    return out.toString();
  }

  /// Whether both would be saved as the same HTML.
  bool sameAs(RichDocument other) => toHtml() == other.toHtml();
}

String _inlineHtml(List<RichSpan> spans) {
  final out = StringBuffer();
  for (final span in spans) {
    if (span.text.isEmpty) continue;
    var html = htmlEscape(span.text);
    if (span.style & RichStyle.strike != 0) html = '<s>$html</s>';
    if (span.style & RichStyle.underline != 0) html = '<u>$html</u>';
    if (span.style & RichStyle.italic != 0) html = '<em>$html</em>';
    if (span.style & RichStyle.bold != 0) html = '<strong>$html</strong>';
    final link = span.link;
    if (link != null && link.isNotEmpty) {
      html = '<a href="${htmlEscape(link, quotes: true)}">$html</a>';
    }
    out.write(html);
  }
  return out.toString();
}

/// Escapes text for HTML.
String htmlEscape(String text, {bool quotes = false}) {
  final escaped = text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  return quotes ? escaped.replaceAll('"', '&quot;') : escaped;
}

/// Joins neighbouring spans that look the same and drops empty ones.
List<RichSpan> mergeSpans(List<RichSpan> spans) {
  final out = <RichSpan>[];
  for (final span in spans) {
    if (span.text.isEmpty) continue;
    if (out.isNotEmpty && out.last.sameFormat(span)) {
      out[out.length - 1] = RichSpan(
        out.last.text + span.text,
        style: span.style,
        link: span.link,
      );
    } else {
      out.add(span);
    }
  }
  return out;
}

final _entity = RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);');

const _namedEntities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'ndash': '–',
  'mdash': '—',
  'hellip': '…',
  'bull': '•',
  'lsquo': '‘',
  'rsquo': '’',
  'ldquo': '“',
  'rdquo': '”',
  'copy': '©',
  'reg': '®',
  'deg': '°',
  'times': '×',
};

/// Replaces character references with the characters.
String htmlUnescape(String text) => text.replaceAllMapped(_entity, (m) {
  final name = m.group(1)!;
  if (name.startsWith('#x')) {
    final code = int.tryParse(name.substring(2), radix: 16);
    return code == null ? m.group(0)! : String.fromCharCode(code);
  }
  if (name.startsWith('#')) {
    final code = int.tryParse(name.substring(1));
    return code == null ? m.group(0)! : String.fromCharCode(code);
  }
  return _namedEntities[name] ?? m.group(0)!;
});

final _token = RegExp(
  r'<!--[\s\S]*?-->|<(/?)([a-zA-Z][a-zA-Z0-9]*)\b([^>]*)>|[^<]+|<',
);
final _href = RegExp(r'''href\s*=\s*(?:"([^"]*)"|'([^']*)')''');

class _HtmlReader {
  final String html;

  _HtmlReader(this.html);

  final _lines = <RichLine>[];
  RichBlock? _block;
  var _spans = <RichSpan>[];

  var _bold = 0, _italic = 0, _underline = 0, _strike = 0;
  var _quote = 0;
  final _lists = <String>[];
  final _links = <String?>[];

  int get _style =>
      (_bold > 0 ? RichStyle.bold : 0) |
      (_italic > 0 ? RichStyle.italic : 0) |
      (_underline > 0 ? RichStyle.underline : 0) |
      (_strike > 0 ? RichStyle.strike : 0);

  RichBlock get _plainBlock =>
      _quote > 0 ? RichBlock.quote : RichBlock.paragraph;

  void _start(RichBlock block) {
    _finish();
    _block = block;
    _spans = [];
  }

  void _finish() {
    final block = _block;
    if (block == null) return;
    var merged = mergeSpans(_spans);
    if (merged.isNotEmpty) {
      final last = merged.last;
      final trimmed = last.text.trimRight();
      merged = [
        ...merged.sublist(0, merged.length - 1),
        if (trimmed.isNotEmpty)
          RichSpan(trimmed, style: last.style, link: last.link),
      ];
    }
    _lines.add(RichLine(block, merged));
    _block = null;
    _spans = [];
  }

  void _text(String raw) {
    var text = htmlUnescape(raw);
    // Markup whitespace collapses; a no-break space is kept as a space.
    text = text.replaceAll(RegExp(r'[\r\n\t ]+'), ' ');
    if (_block == null) {
      text = text.trimLeft();
      if (text.isEmpty) return;
      _start(_plainBlock);
    }
    final before = _spans.isEmpty ? '' : _spans.last.text;
    if (text.startsWith(' ') && (_spans.isEmpty || before.endsWith(' '))) {
      text = text.trimLeft();
    }
    if (text.isEmpty) return;
    _spans.add(RichSpan(text, style: _style, link: _links.lastOrNull));
  }

  void _open(String tag, String attributes) {
    switch (tag) {
      case 'p' || 'div':
        // A paragraph inside a list item is that item's text.
        if (!(_block?.isList ?? false) || _spans.isNotEmpty) {
          _start(_plainBlock);
        }
      case 'h1':
        _start(RichBlock.heading1);
      case 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        _start(RichBlock.heading2);
      case 'blockquote':
        _finish();
        _quote++;
      case 'ul' || 'ol':
        _finish();
        _lists.add(tag);
      case 'li':
        _start(
          _lists.lastOrNull == 'ol' ? RichBlock.ordered : RichBlock.bullet,
        );
      case 'br':
        final block = _block;
        if (block != null && _spans.isNotEmpty) {
          _start(block);
        } else if (block == null) {
          _start(_plainBlock);
          _finish();
        }
      case 'strong' || 'b':
        _bold++;
      case 'em' || 'i':
        _italic++;
      case 'u':
        _underline++;
      case 's' || 'strike' || 'del':
        _strike++;
      case 'a':
        final match = _href.firstMatch(attributes);
        final href = htmlUnescape(match?.group(1) ?? match?.group(2) ?? '');
        _links.add(href.isEmpty ? null : href);
    }
  }

  void _close(String tag) {
    switch (tag) {
      case 'p' || 'div' || 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        _finish();
      case 'li':
        _finish();
      case 'blockquote':
        _finish();
        if (_quote > 0) _quote--;
      case 'ul' || 'ol':
        _finish();
        if (_lists.isNotEmpty) _lists.removeLast();
      case 'strong' || 'b':
        if (_bold > 0) _bold--;
      case 'em' || 'i':
        if (_italic > 0) _italic--;
      case 'u':
        if (_underline > 0) _underline--;
      case 's' || 'strike' || 'del':
        if (_strike > 0) _strike--;
      case 'a':
        if (_links.isNotEmpty) _links.removeLast();
    }
  }

  RichDocument read() {
    for (final match in _token.allMatches(html)) {
      final tag = match.group(2);
      if (tag != null) {
        final name = tag.toLowerCase();
        if (match.group(1) == '/') {
          _close(name);
        } else {
          _open(name, match.group(3) ?? '');
          if ((match.group(3) ?? '').trimRight().endsWith('/') &&
              name != 'br') {
            _close(name);
          }
        }
      } else {
        final text = match.group(0)!;
        if (text.startsWith('<!--')) continue;
        _text(text == '<' ? '<' : text);
      }
    }
    _finish();
    return RichDocument(_lines);
  }
}
