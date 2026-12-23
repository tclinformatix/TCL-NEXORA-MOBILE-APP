import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'rich_text_document.dart';

/// A [TextEditingController] that keeps formatting alongside its text, so a
/// plain text field can edit rich text: bold, italic, underline, strike-through,
/// links, headings, quotes and bullet / numbered lists.
///
/// The text holds what is on screen, list markers (`• `, `1. `) included. A
/// parallel list keeps each character's format and each line's kind. Every edit
/// the field makes arrives as a new value; the controller works out what changed
/// and moves the formats with it, so they follow the text through typing,
/// pasting, deleting and undo. List markers are kept in step: Enter continues a
/// list, Enter on an empty item or Backspace on a marker leaves it, and numbers
/// are counted again after every change.
///
/// Read the result with [html] (or [htmlForSaving], which hands back the
/// original HTML untouched when nothing was edited, so a record is not rewritten
/// just because it was opened).
class RichTextController extends TextEditingController {
  RichTextController({String html = ''}) {
    load(html);
  }

  /// What each character looks like ([RichStyle] flags), per UTF-16 unit.
  List<int> _style = [];

  /// The link each character belongs to, if any.
  List<String?> _link = [];

  /// The kind of each line.
  List<RichBlock> _blocks = [RichBlock.paragraph];

  /// A format chosen for the next letters while nothing is selected.
  int? _pending;

  String _original = '';
  RichDocument _originalDoc = RichDocument.empty();

  // The working text and selection while one edit is applied.
  String _t = '';
  int _sb = 0;
  int _se = 0;

  bool _raw = false;

  static final _markerRe = RegExp(r'^(• |\d+\. )');
  static final _orderedRe = RegExp(r'^\d+\. ');

  // ── Loading and reading ─────────────────────────────────────────────────

  /// Replaces everything with [html].
  void load(String html) {
    _original = html;
    _originalDoc = RichDocument.fromHtml(html);
    _fill(_originalDoc);
  }

  void _fill(RichDocument doc) {
    final text = StringBuffer();
    _style = [];
    _link = [];
    _blocks = [];
    var n = 0;
    for (var i = 0; i < doc.lines.length; i++) {
      final line = doc.lines[i];
      n = line.block == RichBlock.ordered ? n + 1 : 0;
      if (i > 0) {
        text.write('\n');
        _style.add(0);
        _link.add(null);
      }
      final marker = _markerFor(line.block, n);
      text.write(marker);
      for (var c = 0; c < marker.length; c++) {
        _style.add(0);
        _link.add(null);
      }
      for (final span in line.spans) {
        text.write(span.text);
        for (var c = 0; c < span.text.length; c++) {
          _style.add(span.style);
          _link.add(span.link);
        }
      }
      _blocks.add(line.block);
    }
    _pending = null;
    _raw = true;
    super.value = TextEditingValue(
      text: text.toString(),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _raw = false;
  }

  /// The document as it is now.
  RichDocument toDocument() {
    final text = super.value.text;
    final lines = <RichLine>[];
    for (final info in _lines(text)) {
      final spans = <RichSpan>[];
      for (var i = info.start + info.marker; i < info.end; i++) {
        spans.add(RichSpan(text[i], style: _style[i], link: _link[i]));
      }
      lines.add(RichLine(info.block, mergeSpans(spans)));
    }
    return RichDocument(lines);
  }

  /// The HTML for the text as it is now, as a web Quill editor writes it.
  String get html => isBlank ? '' : toDocument().toHtml();

  /// Whether there is nothing but blank space.
  bool get isBlank => toDocument().isBlank;

  /// The words only.
  String get plainText => toDocument().plainText;

  /// Whether the text differs from what was loaded.
  bool get changed => !toDocument().sameAs(_originalDoc);

  /// [html], or the loaded HTML itself when nothing was edited.
  String get htmlForSaving => changed ? html : _original;

  // ── Lines ──────────────────────────────────────────────────────────────

  List<_Line> _lines(String text) {
    final out = <_Line>[];
    var pos = 0;
    var i = 0;
    while (true) {
      final nl = text.indexOf('\n', pos);
      final end = nl == -1 ? text.length : nl;
      final block = i < _blocks.length ? _blocks[i] : RichBlock.paragraph;
      var marker = 0;
      if (block.isList) {
        marker = _markerRe.matchAsPrefix(text.substring(pos, end))?.end ?? 0;
      }
      out.add(_Line(pos, end, block, marker));
      if (nl == -1) break;
      pos = nl + 1;
      i++;
    }
    return out;
  }

  String _markerFor(RichBlock block, int n) => switch (block) {
    RichBlock.bullet => '• ',
    RichBlock.ordered => '$n. ',
    _ => '',
  };

  int _lineIndexAt(String text, int offset) {
    var k = 0;
    final stop = math.min(offset, text.length);
    for (var i = 0; i < stop; i++) {
      if (text.codeUnitAt(i) == 10) k++;
    }
    return k;
  }

  // ── Editing ────────────────────────────────────────────────────────────

  @override
  set value(TextEditingValue newValue) {
    if (_raw) {
      super.value = newValue;
      return;
    }
    final old = super.value;
    if (newValue.text == old.text) {
      final clamped = _clamp(newValue.selection, newValue.text);
      var value = newValue;
      if (clamped != newValue.selection) {
        value = newValue.copyWith(selection: clamped);
      }
      // Moving the cursor drops a format chosen for the next letters.
      if (old.selection != value.selection) _pending = null;
      super.value = value;
      return;
    }
    _raw = true;
    try {
      super.value = _edit(old, newValue);
    } finally {
      _raw = false;
    }
  }

  TextSelection _clamp(TextSelection selection, String text) {
    if (!selection.isValid || !selection.isCollapsed) return selection;
    final offset = selection.baseOffset;
    for (final line in _lines(text)) {
      if (offset >= line.start && offset < line.start + line.marker) {
        return TextSelection.collapsed(offset: line.start + line.marker);
      }
    }
    return selection;
  }

  TextEditingValue _edit(TextEditingValue old, TextEditingValue next) {
    final a = old.text;
    final b = next.text;

    // What changed: the common start and end of the two texts.
    final shortest = math.min(a.length, b.length);
    var p = 0;
    while (p < shortest && a.codeUnitAt(p) == b.codeUnitAt(p)) {
      p++;
    }
    var s = 0;
    while (s < shortest - p &&
        a.codeUnitAt(a.length - 1 - s) == b.codeUnitAt(b.length - 1 - s)) {
      s++;
    }
    var removedLength = a.length - s - p;
    var insertedLength = b.length - s - p;
    // Where the cursor ended up says which of equal neighbours was meant.
    final cursor = next.selection.isValid ? next.selection.baseOffset : -1;
    if (removedLength == 0 && insertedLength > 0 && cursor >= insertedLength) {
      final q = cursor - insertedLength;
      if (q < p &&
          a.substring(0, q) + b.substring(q, cursor) + a.substring(q) == b) {
        p = q;
      }
    } else if (insertedLength == 0 && removedLength > 0 && cursor >= 0) {
      if (cursor < p &&
          a.substring(0, cursor) + a.substring(cursor + removedLength) == b) {
        p = cursor;
      }
    }
    final removed = a.substring(p, p + removedLength);
    final inserted = b.substring(p, p + insertedLength);

    final k = _lineIndexAt(a, p);
    final oldLines = _lines(a);
    final oldLine = oldLines[math.min(k, oldLines.length - 1)];

    // Special keys, read from the old state.
    final backspacedMarker =
        removed.length == 1 &&
        inserted.isEmpty &&
        removed != '\n' &&
        oldLine.marker > 0 &&
        p >= oldLine.start &&
        p < oldLine.start + oldLine.marker;
    final enterOnEmptyItem =
        inserted == '\n' &&
        removed.isEmpty &&
        oldLine.marker > 0 &&
        p == oldLine.end &&
        oldLine.end == oldLine.start + oldLine.marker;

    // Formats follow the text.
    final insertStyle = _pending ?? _styleBefore(a, p);
    if (removedLength > 0) {
      _style.removeRange(p, p + removedLength);
      _link.removeRange(p, p + removedLength);
    }
    if (insertedLength > 0) {
      _style.insertAll(p, List.filled(insertedLength, insertStyle));
      _link.insertAll(p, List.filled(insertedLength, null));
      for (var i = 0; i < inserted.length; i++) {
        if (inserted.codeUnitAt(i) == 10) _style[p + i] = 0;
      }
    }
    _pending = null;

    final removedNewlines = '\n'.allMatches(removed).length;
    final insertedNewlines = '\n'.allMatches(inserted).length;
    if (removedNewlines > 0) {
      _blocks.removeRange(
        k + 1,
        math.min(_blocks.length, k + 1 + removedNewlines),
      );
    }
    for (var i = 0; i < insertedNewlines; i++) {
      _blocks.insert(k + 1, _blocks[k]);
    }

    _t = b;
    _sb = next.selection.isValid ? next.selection.baseOffset : b.length;
    _se = next.selection.isValid ? next.selection.extentOffset : b.length;

    if (backspacedMarker) {
      // The marker lost a character: the item becomes an ordinary line.
      _removeRange(oldLine.start, oldLine.start + oldLine.marker - 1);
      _blocks[k] = RichBlock.paragraph;
      _sb = _se = oldLine.start;
    } else if (enterOnEmptyItem) {
      // Enter on an empty item ends the list.
      _removeRange(p, p + 1);
      _blocks.removeAt(k + 1);
      _removeRange(oldLine.start, oldLine.start + oldLine.marker);
      _blocks[k] = RichBlock.paragraph;
      _sb = _se = oldLine.start;
    }

    _normalize();

    final untouched = _t == b;
    return TextEditingValue(
      text: _t,
      selection: TextSelection(
        baseOffset: _sb,
        extentOffset: _se,
        affinity: next.selection.affinity,
      ),
      composing: untouched ? next.composing : TextRange.empty,
    );
  }

  int _styleBefore(String text, int p) {
    if (p <= 0 || p > _style.length || text.codeUnitAt(p - 1) == 10) return 0;
    return _style[p - 1];
  }

  void _insertAt(int pos, String text) {
    _t = _t.substring(0, pos) + text + _t.substring(pos);
    _style.insertAll(pos, List.filled(text.length, 0));
    _link.insertAll(pos, List.filled(text.length, null));
    if (_sb >= pos) _sb += text.length;
    if (_se >= pos) _se += text.length;
  }

  void _removeRange(int start, int end) {
    if (end <= start) return;
    _t = _t.substring(0, start) + _t.substring(end);
    _style.removeRange(start, end);
    _link.removeRange(start, end);
    int shift(int offset) {
      if (offset >= end) return offset - (end - start);
      if (offset > start) return start;
      return offset;
    }

    _sb = shift(_sb);
    _se = shift(_se);
  }

  /// Gives every list item its marker, and counts numbered items again.
  void _normalize() {
    final count = '\n'.allMatches(_t).length + 1;
    while (_blocks.length < count) {
      _blocks.add(RichBlock.paragraph);
    }
    if (_blocks.length > count) _blocks.removeRange(count, _blocks.length);

    var n = 0;
    var pos = 0;
    var i = 0;
    while (true) {
      final block = _blocks[i];
      n = block == RichBlock.ordered ? n + 1 : 0;
      if (block.isList) {
        final expected = _markerFor(block, n);
        final nl = _t.indexOf('\n', pos);
        final line = _t.substring(pos, nl == -1 ? _t.length : nl);
        if (!line.startsWith(expected)) {
          final old = block == RichBlock.ordered
              ? _orderedRe.matchAsPrefix(line)
              : null;
          if (old != null) {
            _removeRange(pos, pos + old.end);
          }
          _insertAt(pos, expected);
        }
      }
      final nl = _t.indexOf('\n', pos);
      if (nl == -1) break;
      pos = nl + 1;
      i++;
    }
  }

  // ── Formatting from a toolbar ──────────────────────────────────────────

  TextSelection get _selection {
    final value = super.value;
    final s = value.selection;
    if (!s.isValid) {
      return TextSelection.collapsed(offset: value.text.length);
    }
    return s;
  }

  /// The characters of the selection that can carry a format (no line breaks,
  /// no list markers).
  List<int> _formattable(TextSelection selection) {
    final text = super.value.text;
    final out = <int>[];
    for (final line in _lines(text)) {
      final from = math.max(selection.start, line.start + line.marker);
      final to = math.min(selection.end, line.end);
      for (var i = from; i < to; i++) {
        out.add(i);
      }
    }
    return out;
  }

  /// Whether [mask] (a [RichStyle] flag) is on at the cursor or throughout the
  /// selection.
  bool isActive(int mask) {
    final selection = _selection;
    if (selection.isCollapsed) {
      final text = super.value.text;
      final style = _pending ?? _styleBefore(text, selection.start);
      return style & mask != 0;
    }
    final chars = _formattable(selection);
    return chars.isNotEmpty && chars.every((i) => _style[i] & mask != 0);
  }

  /// Turns [mask] on or off for the selection, or for what is typed next.
  void toggle(int mask) {
    final selection = _selection;
    final on = !isActive(mask);
    if (selection.isCollapsed) {
      final text = super.value.text;
      final current = _pending ?? _styleBefore(text, selection.start);
      _pending = on ? current | mask : current & ~mask;
    } else {
      for (final i in _formattable(selection)) {
        _style[i] = on ? _style[i] | mask : _style[i] & ~mask;
      }
    }
    notifyListeners();
  }

  /// The kind of line the cursor is on (the first one of a selection).
  RichBlock get currentBlock {
    final text = super.value.text;
    final k = _lineIndexAt(text, _selection.start);
    return k < _blocks.length ? _blocks[k] : RichBlock.paragraph;
  }

  bool isBlock(RichBlock block) {
    final range = _touchedLines();
    return range.every((k) => _blocks[k] == block);
  }

  List<int> _touchedLines() {
    final text = super.value.text;
    final selection = _selection;
    final from = _lineIndexAt(text, selection.start);
    final to = _lineIndexAt(text, selection.end);
    return [for (var k = from; k <= to && k < _blocks.length; k++) k];
  }

  /// Makes the touched lines [block], or ordinary paragraphs if they all are
  /// already.
  void toggleBlock(RichBlock block) {
    final target = isBlock(block) ? RichBlock.paragraph : block;
    _setBlock(target);
  }

  void _setBlock(RichBlock target) {
    final selection = _selection;
    _raw = true;
    try {
      _t = super.value.text;
      _sb = selection.baseOffset;
      _se = selection.extentOffset;
      final touched = _touchedLines();
      // Last line first, so earlier offsets stay put.
      for (final k in touched.reversed) {
        final info = _lines(_t)[k];
        if (info.marker > 0) _removeRange(info.start, info.start + info.marker);
        _blocks[k] = target;
      }
      _normalize();
      super.value = TextEditingValue(
        text: _t,
        selection: TextSelection(baseOffset: _sb, extentOffset: _se),
      );
    } finally {
      _raw = false;
    }
  }

  /// The link under the cursor or across the selection, if one address covers it.
  String? get linkAtSelection {
    final selection = _selection;
    final text = super.value.text;
    if (selection.isCollapsed) {
      final i = selection.start;
      if (i > 0 && i <= _link.length && text.codeUnitAt(i - 1) != 10) {
        return _link[i - 1];
      }
      return null;
    }
    final links = _formattable(selection).map((i) => _link[i]).toSet();
    return links.length == 1 ? links.first : null;
  }

  /// Whether text is selected or the cursor is in a link, so one can be set.
  bool get canLink => !_selection.isCollapsed || linkAtSelection != null;

  /// Links the selection to [url]; an empty [url] removes the link. With
  /// nothing selected, the link the cursor is in is the target.
  void setLink(String? url) {
    final selection = _selection;
    final address = (url == null || url.trim().isEmpty) ? null : url.trim();
    var chars = _formattable(selection);
    if (selection.isCollapsed) {
      final current = linkAtSelection;
      if (current == null) return;
      var i = selection.start - 1;
      var from = i;
      while (from > 0 && _link[from - 1] == current) {
        from--;
      }
      var to = i + 1;
      while (to < _link.length && _link[to] == current) {
        to++;
      }
      chars = [for (var c = from; c < to; c++) c];
    }
    for (final i in chars) {
      _link[i] = address;
    }
    notifyListeners();
  }

  /// Removes every format from the selection and makes its lines paragraphs.
  void clearFormatting() {
    final selection = _selection;
    for (final i in _formattable(selection)) {
      _style[i] = 0;
      _link[i] = null;
    }
    _pending = 0;
    _setBlock(RichBlock.paragraph);
  }

  // ── Drawing ────────────────────────────────────────────────────────────

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    final scheme = Theme.of(context).colorScheme;
    final text = value.text;
    if (_style.length != text.length) {
      // Out of step (should not happen): draw plainly rather than fail.
      return TextSpan(style: base, text: text);
    }
    final size = base.fontSize ?? 14;
    final children = <InlineSpan>[];
    final lines = _lines(text);
    for (var l = 0; l < lines.length; l++) {
      final line = lines[l];
      final lineStyle = switch (line.block) {
        RichBlock.heading1 => base.copyWith(
          fontSize: size * 1.7,
          fontWeight: FontWeight.w700,
        ),
        RichBlock.heading2 => base.copyWith(
          fontSize: size * 1.35,
          fontWeight: FontWeight.w700,
        ),
        RichBlock.quote => base.copyWith(
          color: scheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
        _ => base,
      };
      var i = line.start;
      if (line.marker > 0) {
        children.add(
          TextSpan(
            text: text.substring(i, i + line.marker),
            style: lineStyle.copyWith(
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
        );
        i += line.marker;
      }
      while (i < line.end) {
        var j = i + 1;
        while (j < line.end && _style[j] == _style[i] && _link[j] == _link[i]) {
          j++;
        }
        children.add(
          TextSpan(
            text: text.substring(i, j),
            style: _inlineStyle(lineStyle, _style[i], _link[i], scheme),
          ),
        );
        i = j;
      }
      if (l < lines.length - 1) {
        children.add(TextSpan(text: '\n', style: lineStyle));
      }
    }
    return TextSpan(style: base, children: children);
  }

  TextStyle _inlineStyle(
    TextStyle line,
    int flags,
    String? link,
    ColorScheme scheme,
  ) {
    if (flags == 0 && link == null) return line;
    final decorations = <TextDecoration>[
      if (flags & RichStyle.underline != 0 || link != null)
        TextDecoration.underline,
      if (flags & RichStyle.strike != 0) TextDecoration.lineThrough,
    ];
    return line.copyWith(
      fontWeight: flags & RichStyle.bold != 0 ? FontWeight.w700 : null,
      fontStyle: flags & RichStyle.italic != 0 ? FontStyle.italic : null,
      color: link != null ? scheme.primary : null,
      decoration: decorations.isEmpty
          ? null
          : TextDecoration.combine(decorations),
    );
  }
}

class _Line {
  /// First character, and the end (the line break, or the text's end).
  final int start;
  final int end;
  final RichBlock block;

  /// Length of the list marker at the start, 0 for other lines.
  final int marker;

  const _Line(this.start, this.end, this.block, this.marker);
}
