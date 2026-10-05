import 'package:material_ui/material_ui.dart';

Future<Duration?> showCustomTimePicker({
  required BuildContext context,
  Duration? initialTime,
  String? title,
  String hourLabel = 'Hour',
  String minuteLabel = 'Minute',
  String secondLabel = 'Second',
  double itemExtent = 46.0,
  int wheelHeightFactor = 3,
  void Function(int hour12, bool isAm)? onHourChanged,
  void Function(int minute)? onMinuteChanged,
  void Function(int second)? onSecondChanged,
  VoidCallback? onCancel,
  void Function(Duration duration)? onConfirm,
}) {
  return showDialog<Duration>(
    context: context,
    builder: (context) => CustomTimePickerDialog(
      initialTime: initialTime,
      title: title,
      hourLabel: hourLabel,
      minuteLabel: minuteLabel,
      secondLabel: secondLabel,
      itemExtent: itemExtent,
      wheelHeightFactor: wheelHeightFactor,
      onHourChanged: onHourChanged,
      onMinuteChanged: onMinuteChanged,
      onSecondChanged: onSecondChanged,
      onCancel: onCancel,
      onConfirm: onConfirm,
    ),
  );
}

class CustomTimePickerDialog extends StatefulWidget {
  final Duration? initialTime;
  final String? title;
  final String hourLabel;
  final String minuteLabel;
  final String secondLabel;
  final double itemExtent;
  final int wheelHeightFactor;
  final void Function(int hour12, bool isAm)? onHourChanged;
  final void Function(int minute)? onMinuteChanged;
  final void Function(int second)? onSecondChanged;
  final VoidCallback? onCancel;
  final void Function(Duration duration)? onConfirm;

  const CustomTimePickerDialog({
    super.key,
    this.initialTime,
    this.title,
    this.hourLabel = 'Hour',
    this.minuteLabel = 'Minute',
    this.secondLabel = 'Second',
    this.itemExtent = 46.0,
    this.wheelHeightFactor = 3,
    this.onHourChanged,
    this.onMinuteChanged,
    this.onSecondChanged,
    this.onCancel,
    this.onConfirm,
  });

  @override
  State<CustomTimePickerDialog> createState() => _CustomTimePickerDialogState();
}

class _CustomTimePickerDialogState extends State<CustomTimePickerDialog> {
  late int _hour12; // 1–12
  late int _minute; // 0–59
  late int _second; // 0–59
  late bool _isAm;

  late int _hourWheelIndex;
  late int _minuteWheelIndex;
  late int _secondWheelIndex;

  late FixedExtentScrollController _hourController;
  late FixedExtentScrollController _minuteController;
  late FixedExtentScrollController _secondController;

  @override
  void initState() {
    super.initState();
    _initFromDuration(widget.initialTime);
    _hourWheelIndex = _hour12 - 1;
    _minuteWheelIndex = _minute;
    _secondWheelIndex = _second;
    _hourController = FixedExtentScrollController(initialItem: _hourWheelIndex);
    _minuteController = FixedExtentScrollController(initialItem: _minuteWheelIndex);
    _secondController = FixedExtentScrollController(initialItem: _secondWheelIndex);
  }

  void _initFromDuration(Duration? d) {
    final int h24;
    if (d == null) {
      final now = TimeOfDay.now();
      h24 = now.hour;
      _minute = now.minute;
      _second = 0;
    } else {
      h24 = d.inHours.clamp(0, 23);
      _minute = (d.inMinutes % 60).clamp(0, 59);
      _second = (d.inSeconds % 60).clamp(0, 59);
    }
    _isAm = h24 < 12;
    if (h24 == 0) {
      _hour12 = 12;
    } else if (h24 <= 12) {
      _hour12 = h24;
    } else {
      _hour12 = h24 - 12;
    }
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    _secondController.dispose();
    super.dispose();
  }

  Duration get _currentDuration {
    final int h24;
    if (_isAm) {
      h24 = _hour12 == 12 ? 0 : _hour12;
    } else {
      h24 = _hour12 == 12 ? 12 : _hour12 + 12;
    }
    return Duration(hours: h24, minutes: _minute, seconds: _second);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    final labelStyle = theme.textTheme.labelLarge?.copyWith(
      color: colorScheme.primary,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
    );

    final itemExtent = widget.itemExtent;
    final wheelHeightFactor = isLandscape ? 3
        : widget.wheelHeightFactor > 7 ? 7
        : widget.wheelHeightFactor < 3 ? 3
        : widget.wheelHeightFactor;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
        child: Flex(
          direction: isLandscape ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              fit: FlexFit.loose,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.title != null)...[
                    Text(
                      widget.title!,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Column labels
                  Row(
                    children: [
                      Expanded(child: Center(child: Text(widget.hourLabel, style: labelStyle))),
                      Expanded(child: Center(child: Text(widget.minuteLabel, style: labelStyle))),
                      Expanded(child: Center(child: Text(widget.secondLabel, style: labelStyle))),
                    ],
                  ),
                  const SizedBox(height: 12),

                  SizedBox(
                    height: itemExtent * wheelHeightFactor,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: _TimeWheel(
                            controller: _hourController,
                            itemCount: 12,
                            selectedIndex: _hourWheelIndex,
                            itemExtent: itemExtent,
                            labelBuilder: (i) => (i + 1).toString().padLeft(2, '0'),
                            onChanged: (i) {
                              setState(() {
                                _hourWheelIndex = i;
                                _hour12 = i + 1;
                              });
                              widget.onHourChanged?.call(_hour12, _isAm);
                            },
                          ),
                        ),
                        _ColonSeparator(),
                        Expanded(
                          child: _TimeWheel(
                            controller: _minuteController,
                            itemCount: 60,
                            selectedIndex: _minuteWheelIndex,
                            itemExtent: itemExtent,
                            labelBuilder: (i) => i.toString().padLeft(2, '0'),
                            onChanged: (i) {
                              setState(() {
                                _minuteWheelIndex = i;
                                _minute = i;
                              });
                              widget.onMinuteChanged?.call(_minute);
                            },
                          ),
                        ),
                        _ColonSeparator(),
                        Expanded(
                          child: _TimeWheel(
                            controller: _secondController,
                            itemCount: 60,
                            selectedIndex: _secondWheelIndex,
                            itemExtent: itemExtent,
                            labelBuilder: (i) => i.toString().padLeft(2, '0'),
                            onChanged: (i) {
                              setState(() {
                                _secondWheelIndex = i;
                                _second = i;
                              });
                              widget.onSecondChanged?.call(_second);
                            },
                          ),
                        ),

                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Flexible(
              fit: FlexFit.loose,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 8,
                    children: [
                      _AmPmButton(
                        label: 'AM',
                        selected: _isAm,
                        onTap: () => setState(() => _isAm = true),
                      ),
                      // const SizedBox(height: 8),
                      _AmPmButton(
                        label: 'PM',
                        selected: !_isAm,
                        onTap: () => setState(() => _isAm = false),
                      ),
                    ],
                  ),

                  const SizedBox(height: 36),

                  Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        TextButton(
                          onPressed: () {
                            widget.onCancel?.call();
                            Navigator.pop(context);
                          },
                          style: TextButton.styleFrom(
                            textStyle: theme.textTheme.bodySmall?.copyWith(
                              color: null,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18)
                          ),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () {
                            final d = _currentDuration;
                            widget.onConfirm?.call(d);
                            Navigator.pop(context, d);
                          },
                          child: const Text('Confirm'),
                        ),
                      ],
                    ),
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

class _TimeWheel extends StatelessWidget {
  final FixedExtentScrollController controller;
  final int itemCount;
  final int selectedIndex;
  final double itemExtent;
  final String Function(int index) labelBuilder;
  final void Function(int index) onChanged;

  const _TimeWheel({
    required this.controller,
    required this.itemCount,
    required this.selectedIndex,
    required this.itemExtent,
    required this.labelBuilder,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        Center(
          child: Container(
            height: itemExtent,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withAlpha(110),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        ListWheelScrollView.useDelegate(
          controller: controller,
          itemExtent: itemExtent,
          perspective: 0.004,
          diameterRatio: 1.6,
          physics: const FixedExtentScrollPhysics(),
          onSelectedItemChanged: onChanged,
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: itemCount,
            builder: (context, index) {
              if (index < 0 || index >= itemCount) return null;
              final isSelected = index == selectedIndex;
              return Center(
                child: Text(
                  labelBuilder(index),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w400,
                        color: isSelected
                            ? colorScheme.primary
                            : colorScheme.onSurface.withAlpha(100),
                      ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ColonSeparator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Text(
      ':',
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface.withAlpha(120),
          ),
    );
  }
}

class _AmPmButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AmPmButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 36),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? colorScheme.primary : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: selected ? colorScheme.onPrimary : colorScheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
