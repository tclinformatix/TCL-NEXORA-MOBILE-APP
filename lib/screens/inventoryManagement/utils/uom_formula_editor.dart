import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/inventoryManagement/uom_conversion_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/formula_evaluator.dart';
import '../../../widgets/forms/custom_text_form_field.dart';

/// What the server's formula columns hold.
const uomFormulaLimit = 255;

typedef _Reading = ({
  Formula? formula,
  double? result,
  String? problem,
  String? failure,
});

/// The variables that stand for the quantity being converted.
const _quantity = {'x', 'qty'};

/// The two formulas of a conversion, buttons that type their parts at the
/// cursor, and a try-out of both directions with sample values.
class UomFormulaEditor extends StatefulWidget {
  final FormulaTextController formula;
  final FormulaTextController inverse;
  final UomConversionChoices choices;

  /// What each side is called, in words and in short. Empty until picked.
  final String fromName;
  final String fromShort;
  final String toName;
  final String toShort;

  const UomFormulaEditor({
    super.key,
    required this.formula,
    required this.inverse,
    required this.choices,
    this.fromName = '',
    this.fromShort = '',
    this.toName = '',
    this.toShort = '',
  });

  @override
  State<UomFormulaEditor> createState() => _UomFormulaEditorState();
}

class _UomFormulaEditorState extends State<UomFormulaEditor> {
  /// Where the toolbox types: the field last touched.
  late TextEditingController _active = widget.formula;
  late final FocusNode _formulaFocus = FocusNode()
    ..addListener(() => _follow(_formulaFocus, widget.formula));
  late final FocusNode _inverseFocus = FocusNode()
    ..addListener(() => _follow(_inverseFocus, widget.inverse));

  /// The sample values, by variable.
  final _samples = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    widget.formula.addListener(_changed);
    widget.inverse.addListener(_changed);
  }

  @override
  void dispose() {
    widget.formula.removeListener(_changed);
    widget.inverse.removeListener(_changed);
    _formulaFocus.dispose();
    _inverseFocus.dispose();
    for (final controller in _samples.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {});

  void _follow(FocusNode focus, TextEditingController field) {
    if (focus.hasFocus && _active != field) setState(() => _active = field);
  }

  void _insert(String token) {
    final text = _active.text;
    final selection = _active.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final next = text.replaceRange(start, end, token);
    if (next.length > uomFormulaLimit) return;
    _active.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
  }

  /// The quantity starts at 1, the item's measurements at 2.
  TextEditingController _sample(String variable) => _samples[variable] ??=
      TextEditingController(text: variable == 'x' ? '1' : '2');

  double? _sampleValue(String variable) =>
      double.tryParse(_sample(variable).text);

  /// `qty` is the quantity too, as the server reads it.
  Map<String, double> _values(Set<String> used) => {
    for (final name in used)
      name: ?_sampleValue(_quantity.contains(name) ? 'x' : name),
  };

  /// [problem] is why the text cannot be read; [failure] is why it gives no
  /// result with the sample values, which says nothing against the formula.
  _Reading _read(String text) {
    const none = (formula: null, result: null, problem: null, failure: null);
    if (text.trim().isEmpty) return none;
    final Formula formula;
    try {
      formula = Formula.parse(
        text,
        variables: widget.choices.variables.keys.toSet(),
      );
    } on FormulaException catch (e) {
      return (formula: null, result: null, problem: e.message, failure: null);
    }
    final values = _values(formula.used);
    if (values.length < formula.used.length) {
      return (
        formula: formula,
        result: null,
        problem: null,
        failure: 'Enter a value in every test field.',
      );
    }
    try {
      return (
        formula: formula,
        result: formula.evaluate(values),
        problem: null,
        failure: null,
      );
    } on FormulaException catch (e) {
      return (
        formula: formula,
        result: null,
        problem: null,
        failure: e.message,
      );
    }
  }

  static String _number(double value) =>
      value.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final forward = _read(widget.formula.text);
    final backward = _read(widget.inverse.text);
    // Only the item measurements a formula names are asked for.
    final measurements = [
      for (final name in widget.choices.variables.keys)
        if (!_quantity.contains(name) &&
            ((forward.formula?.used.contains(name) ?? false) ||
                (backward.formula?.used.contains(name) ?? false)))
          name,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        _field(
          label: 'Formula (Forward)',
          hint: 'e.g. x * 1.8 + 32',
          controller: widget.formula,
          focus: _formulaFocus,
          quantityOf: widget.fromName.isEmpty ? 'From UOM' : widget.fromName,
          read: forward,
        ),
        _field(
          label: 'Inverse Formula',
          hint: 'e.g. (x - 32) / 1.8',
          controller: widget.inverse,
          focus: _inverseFocus,
          quantityOf: widget.toName.isEmpty ? 'To UOM' : widget.toName,
          read: backward,
        ),
        _toolbox(theme),
        _tryOut(theme, forward, backward, measurements),
      ],
    );
  }

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required FocusNode focus,
    required String quantityOf,
    required _Reading read,
  }) {
    final theme = Theme.of(context);
    final (text, color) = switch (read) {
      _ when read.problem != null => (read.problem!, theme.colorScheme.error),
      _ when read.formula != null => ('Valid syntax', Colors.green),
      _ => ('Empty formula', null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        CustomTextFormField(
          label: label,
          hint: hint,
          controller: controller,
          focusNode: focus,
          isRequired: true,
          // A long formula wraps and the field grows with it. The cap is past
          // what the longest takes on a narrow phone with large text. It is
          // still one line of text, with the keyboard's "done", since the
          // server reads no line breaks.
          maxLines: 40,
          textInputType: TextInputType.text,
          textStyle: theme.textTheme.bodyMedium?.copyWith(
            fontFamily: 'monospace',
          ),
          inputFormatters: [
            FilteringTextInputFormatter.deny(
              RegExp(r'[\r\n]+'),
              replacementString: ' ',
            ),
            LengthLimitingTextInputFormatter(uomFormulaLimit),
          ],
        ),
        Text(
          'Use x for the $quantityOf value.',
          style: theme.textTheme.bodySmall,
        ),
        Text(text, style: theme.textTheme.bodySmall?.copyWith(color: color)),
      ],
    );
  }

  /// A keypad, one colour for each kind of part.
  Widget _toolbox(ThemeData theme) {
    Widget key(_KeyKind kind, String label, String token, String meaning) =>
        _FormulaKey(
          key: ValueKey('formula-key:$label'),
          kind: kind,
          label: label,
          meaning: meaning,
          onTap: () => _insert(token),
        );

    Widget group(_KeyKind kind, List<Widget> keys) {
      final color = kind.ink(theme);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            spacing: 6,
            children: [
              Icon(kind.icon, size: 14, color: color),
              Text(
                kind.title,
                style: theme.textTheme.labelSmall?.copyWith(color: color),
              ),
            ],
          ),
          Wrap(spacing: 8, runSpacing: 8, children: keys),
        ],
      );
    }

    final choices = widget.choices;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Text(
          'Tap to insert at the cursor of the '
          '${_active == widget.inverse ? 'inverse formula' : 'formula'}:',
          style: theme.textTheme.bodySmall,
        ),
        group(_KeyKind.variable, [
          for (final MapEntry(key: name, value: meaning)
              in choices.variables.entries)
            key(_KeyKind.variable, name, name, meaning),
        ]),
        group(_KeyKind.operator, [
          for (final MapEntry(key: sign, value: meaning)
              in choices.operators.entries)
            key(_KeyKind.operator, sign, ' $sign ', meaning),
          // Not operators, so they stay uncoloured.
          key(_KeyKind.punctuation, '(', '(', 'Opening bracket'),
          key(_KeyKind.punctuation, ')', ')', 'Closing bracket'),
          key(_KeyKind.punctuation, ',', ', ', 'Comma separator'),
        ]),
        group(_KeyKind.function, [
          for (final MapEntry(key: name, value: meaning)
              in choices.functions.entries)
            key(_KeyKind.function, '$name()', '$name(', meaning),
        ]),
      ],
    );
  }

  Widget _tryOut(
    ThemeData theme,
    _Reading forward,
    _Reading backward,
    List<String> measurements,
  ) {
    final from = widget.fromShort.isEmpty ? 'From UOM' : widget.fromShort;
    final to = widget.toShort.isEmpty ? 'To UOM' : widget.toShort;

    Widget sample(String variable, String label) => SizedBox(
      width: 140,
      child: CustomTextFormField(
        label: label,
        controller: _sample(variable),
        isDense: true,
        maxLines: 1,
        textInputType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,3}')),
        ],
        onChanged: (_) => setState(() {}),
      ),
    );

    Widget outcome(
      String direction,
      String inUnit,
      String outUnit,
      String text,
      _Reading read,
    ) {
      final input = _sample('x').text;
      final result = read.result;
      final names = read.formula?.used ?? const <String>{};

      /// The formula with the sample values in place of its variables. Only
      /// for one with a result, which has a value for each.
      String working() {
        final values = _values(names);
        return names.isEmpty
            ? text.trim()
            : text.trim().replaceAllMapped(
                RegExp('\\b(${names.join('|')})\\b'),
                (match) => _number(values[match.group(1)]!),
              );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(direction, style: theme.textTheme.labelSmall),
          if (result == null)
            Text(
              text.trim().isEmpty
                  ? 'No formula entered'
                  : read.problem ?? read.failure!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: text.trim().isEmpty ? null : theme.colorScheme.error,
              ),
            )
          else ...[
            Text(
              '$input $inUnit → ${_number(result)} $outUnit',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${working()} = ${_number(result)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text('Try it', style: theme.textTheme.titleSmall),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              sample('x', 'Test value for x'),
              for (final name in measurements)
                sample(name, widget.choices.variables[name] ?? name),
            ],
          ),
          outcome('Forward conversion', from, to, widget.formula.text, forward),
          outcome(
            'Inverse conversion',
            to,
            from,
            widget.inverse.text,
            backward,
          ),
        ],
      ),
    );
  }
}

/// A formula's text, its parts in the colours of the toolbox keys that type
/// them. Numbers, and words that are neither a variable nor a function, stay
/// in the field's own colour.
class FormulaTextController extends TextEditingController {
  final UomConversionChoices choices;

  FormulaTextController(this.choices, {super.text});

  _KeyKind? _kindOf(Match token) {
    final word = token[2];
    if (word != null) {
      if (choices.variables.containsKey(word)) return _KeyKind.variable;
      return choices.functions.containsKey(word) ? _KeyKind.function : null;
    }
    final sign = token[3];
    if (sign == null) return null;
    return const {'(', ')', ','}.contains(sign)
        ? _KeyKind.punctuation
        : _KeyKind.operator;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final theme = Theme.of(context);
    final tokens = Formula.token.allMatches(text).toList(growable: false);
    // The keyboard's word in progress stays underlined, as in any field.
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;
    // Every place where the look may change.
    final cuts = <int>{
      0,
      text.length,
      for (final token in tokens) ...[token.start, token.end],
      if (!composing.isCollapsed) ...[composing.start, composing.end],
    }.toList()..sort();

    TextSpan span(int start, int end) {
      final token = tokens
          .where((t) => t.start <= start && start < t.end)
          .firstOrNull;
      final underlined = start >= composing.start && start < composing.end;
      return TextSpan(
        text: text.substring(start, end),
        style: TextStyle(
          color: token == null ? null : _kindOf(token)?.ink(theme),
          decoration: underlined ? TextDecoration.underline : null,
        ),
      );
    }

    return TextSpan(
      style: style,
      children: [
        for (var i = 0; i + 1 < cuts.length; i++) span(cuts[i], cuts[i + 1]),
      ],
    );
  }
}

/// What a toolbox key types, and the hue that marks it.
enum _KeyKind {
  variable('Variables', Icons.data_object_rounded, Colors.teal),
  operator('Operators', Icons.calculate_outlined, Color(0xFFC77700)),
  function('Functions', Icons.functions_rounded, AppTheme.primaryColor),
  punctuation('', Icons.data_array_rounded, Colors.blueGrey);

  final String title;
  final IconData icon;
  final Color hue;

  const _KeyKind(this.title, this.icon, this.hue);

  /// The hue toned towards the text colour, so it can be read without
  /// standing out.
  Color ink(ThemeData theme) => Color.lerp(
    hue,
    theme.colorScheme.onSurface,
    theme.brightness == Brightness.dark ? 0.55 : 0.3,
  )!;
}

/// A keycap: faintly tinted, with a lower edge it sinks onto while pressed.
class _FormulaKey extends StatefulWidget {
  final _KeyKind kind;
  final String label;
  final String meaning;
  final VoidCallback onTap;

  const _FormulaKey({
    super.key,
    required this.kind,
    required this.label,
    required this.meaning,
    required this.onTap,
  });

  @override
  State<_FormulaKey> createState() => _FormulaKeyState();
}

class _FormulaKeyState extends State<_FormulaKey> {
  static const _depth = 2.0;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final hue = widget.kind.hue;
    final ink = widget.kind.ink(theme);
    final radius = BorderRadius.circular(12);
    final isSign =
        widget.kind == _KeyKind.operator || widget.kind == _KeyKind.punctuation;
    final style = TextStyle(
      fontFamily: 'monospace',
      fontSize: isSign ? 17 : 13,
      fontWeight: FontWeight.w600,
      color: ink,
    );
    // A function's brackets are only a reminder that it takes values.
    final name = widget.kind == _KeyKind.function
        ? widget.label.substring(0, widget.label.length - 2)
        : widget.label;

    return Tooltip(
      message: widget.meaning,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        transform: Matrix4.translationValues(0, _pressed ? _depth : 0, 0),
        decoration: ShapeDecoration(
          // Opaque, so the edge below does not show through the key.
          color: Color.alphaBlend(
            hue.withValues(alpha: dark ? 0.14 : 0.07),
            theme.colorScheme.surface,
          ),
          shape: RoundedSuperellipseBorder(
            borderRadius: radius,
            side: BorderSide(color: hue.withValues(alpha: dark ? 0.3 : 0.18)),
          ),
          shadows: [
            BoxShadow(
              color: hue.withValues(alpha: dark ? 0.35 : 0.22),
              offset: Offset(0, _pressed ? 0 : _depth),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            splashColor: hue.withValues(alpha: 0.16),
            highlightColor: hue.withValues(alpha: 0.08),
            onTap: widget.onTap,
            onHighlightChanged: (down) => setState(() => _pressed = down),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text.rich(
                    TextSpan(
                      text: name,
                      children: [
                        if (widget.kind == _KeyKind.function)
                          TextSpan(
                            text: '()',
                            style: TextStyle(color: ink.withValues(alpha: 0.5)),
                          ),
                      ],
                    ),
                    style: style,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
