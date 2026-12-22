import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/applicationTemplates/application_template_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';

/// The accent colours offered as one-tap tiles. The same six the web editor
/// ships, so a template looks the same wherever it was designed.
const List<String> kAccentPresets = [
  '#4f46e5',
  '#0f766e',
  '#b45309',
  '#be123c',
  '#1e40af',
  '#334155',
];

/// Body text sizes the backend accepts, in points (`DecimalField(3, 1)`; the
/// web editor offers 8 to 12 in half-point steps).
const double kBodyFontSizeMin = 8;
const double kBodyFontSizeMax = 12;
const int kBodyFontSizeDivisions = 8;

/// Accent colour tiles plus a custom picker.
class AccentColorTiles extends StatelessWidget {
  final String selectedHex;
  final bool enabled;
  final ValueChanged<String> onChanged;

  const AccentColorTiles({
    super.key,
    required this.selectedHex,
    required this.enabled,
    required this.onChanged,
  });

  Future<void> _pickCustom(BuildContext context) async {
    final picked = await showAppSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AccentColorPickerSheet(initialHex: selectedHex),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final selected = selectedHex.toLowerCase();
    final isCustom = !kAccentPresets.contains(selected);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final hex in kAccentPresets)
          _ColorTile(
            color: parseHexColor(hex)!,
            selected: selected == hex,
            tooltip: hex,
            onTap: enabled ? () => onChanged(hex) : null,
          ),
        _ColorTile(
          color: isCustom ? parseHexColor(selected) : null,
          selected: isCustom,
          tooltip: isCustom ? 'Custom $selected' : 'Custom colour',
          icon: Icons.colorize_rounded,
          onTap: enabled ? () => _pickCustom(context) : null,
        ),
      ],
    );
  }
}

class _ColorTile extends StatelessWidget {
  /// Null draws the rainbow "custom" tile.
  final Color? color;
  final bool selected;
  final String tooltip;
  final IconData? icon;
  final VoidCallback? onTap;

  const _ColorTile({
    required this.color,
    required this.selected,
    required this.tooltip,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fill = color;
    final onFill = fill == null
        ? Colors.white
        : (ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
              ? Colors.white
              : Colors.black87);
    return Semantics(
      button: true,
      selected: selected,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: fill,
              gradient: fill == null
                  ? const SweepGradient(
                      colors: [
                        Color(0xFFE53935),
                        Color(0xFFFFB300),
                        Color(0xFF43A047),
                        Color(0xFF1E88E5),
                        Color(0xFF8E24AA),
                        Color(0xFFE53935),
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                width: selected ? 3 : 1,
                color: selected
                    ? Theme.of(context).colorScheme.onSurface
                    : Theme.of(context).dividerColor,
              ),
            ),
            child: selected
                ? Icon(Icons.check_rounded, color: onFill)
                : (icon == null ? null : Icon(icon, size: 20, color: onFill)),
          ),
        ),
      ),
    );
  }
}

/// Body text size, in points.
class BodyFontSizeSlider extends StatelessWidget {
  final double value;
  final bool enabled;
  final ValueChanged<double> onChanged;

  const BodyFontSizeSlider({
    super.key,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  static String format(double size) =>
      '${size == size.roundToDouble() ? size.toInt() : size} pt';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text('${kBodyFontSizeMin.toInt()}', style: theme.textTheme.labelLarge),
        Expanded(
          child: Slider(
            value: value.clamp(kBodyFontSizeMin, kBodyFontSizeMax),
            min: kBodyFontSizeMin,
            max: kBodyFontSizeMax,
            divisions: kBodyFontSizeDivisions,
            label: format(value),
            onChanged: enabled ? onChanged : null,
          ),
        ),
        Text('${kBodyFontSizeMax.toInt()}', style: theme.textTheme.labelLarge),
        const SizedBox(width: 12),
        Container(
          width: 64,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            format(value),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

// ── custom colour ───────────────────────────────────────────────────────────

/// Pick any colour: hue, saturation and brightness sliders with a hex field.
/// Pops with the chosen `#rrggbb`.
class AccentColorPickerSheet extends StatefulWidget {
  final String initialHex;

  const AccentColorPickerSheet({super.key, required this.initialHex});

  @override
  State<AccentColorPickerSheet> createState() => _AccentColorPickerSheetState();
}

class _AccentColorPickerSheetState extends State<AccentColorPickerSheet> {
  late HSVColor _hsv;
  late final TextEditingController _hex;
  String? _hexError;

  @override
  void initState() {
    super.initState();
    final start =
        parseHexColor(widget.initialHex) ?? parseHexColor(kDefaultAccentColor)!;
    _hsv = HSVColor.fromColor(start);
    _hex = TextEditingController(text: colorToHex(start));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setHsv(HSVColor next) {
    setState(() {
      _hsv = next;
      _hexError = null;
      _hex.text = colorToHex(next.toColor());
    });
  }

  void _onHexChanged(String? value) {
    final color = parseHexColor(value);
    setState(() {
      if (color == null) {
        _hexError = 'Use a 6-digit hex colour such as #4f46e5';
      } else {
        _hexError = null;
        _hsv = HSVColor.fromColor(color);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _hsv.toColor();
    // final inset = MediaQuery.viewPaddingOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.palette_outlined,
              title: 'Custom accent colour',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.only(top: 16),
              sliver: SliverList.list(
                children: [
                  Container(
                    height: 64,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: theme.dividerColor),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _GradientSlider(
                    label: 'Hue',
                    value: _hsv.hue,
                    max: 360,
                    colors: [
                      for (var h = 0; h <= 360; h += 60)
                        HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
                    ],
                    onChanged: (v) => _setHsv(_hsv.withHue(v)),
                  ),
                  _GradientSlider(
                    label: 'Saturation',
                    value: _hsv.saturation,
                    max: 1,
                    colors: [
                      _hsv.withSaturation(0).toColor(),
                      _hsv.withSaturation(1).toColor(),
                    ],
                    onChanged: (v) => _setHsv(_hsv.withSaturation(v)),
                  ),
                  _GradientSlider(
                    label: 'Brightness',
                    value: _hsv.value,
                    max: 1,
                    colors: [
                      _hsv.withValue(0).toColor(),
                      _hsv.withValue(1).toColor(),
                    ],
                    onChanged: (v) => _setHsv(_hsv.withValue(v)),
                  ),
                  const SizedBox(height: 8),
                  CustomTextFormField(
                    label: 'Hex',
                    controller: _hex,
                    hint: '#4f46e5',
                    errorText: _hexError,
                    onChanged: _onHexChanged,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _hexError == null
                        ? () => Navigator.pop(context, colorToHex(color))
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Use this colour'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GradientSlider extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  const _GradientSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        SizedBox(
          height: 36,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The track is drawn behind a slider whose own track is clear;
              // 10 is the thumb radius, which insets the slider's track.
              Container(
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: LinearGradient(colors: colors),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 12,
                  activeTrackColor: Colors.transparent,
                  inactiveTrackColor: Colors.transparent,
                  overlayShape: SliderComponentShape.noOverlay,
                  thumbColor: Colors.white,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 10,
                    elevation: 3,
                  ),
                ),
                child: Slider(
                  value: value.clamp(0, max),
                  min: 0,
                  max: max,
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
