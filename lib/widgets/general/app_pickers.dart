import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// How a picker is shown on the platform the app runs on.
enum AppPickerStyle {
  /// Android and anything else: Flutter's calendar and clock dial.
  material,

  /// Linux, Windows and macOS: the same dialogs, opened on their typed-entry
  /// fields, since a keyboard is at hand. The user can still switch to the
  /// calendar or the dial.
  input,

  /// iOS: a wheel in a sheet at the bottom of the screen, with Cancel and
  /// Done.
  cupertino;

  /// From `Theme.of(context).platform`, so tests and the theme can override it.
  static AppPickerStyle of(BuildContext context) => switch (Theme.of(context).platform) {
        TargetPlatform.iOS => cupertino,
        TargetPlatform.linux || TargetPlatform.windows || TargetPlatform.macOS => input,
        _ => material,
      };
}

/// [showDatePicker], shaped for the platform (see [AppPickerStyle]). Returns
/// the picked day at midnight, or null if cancelled, the same as
/// [showDatePicker] in every style.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? currentDate,
  String? helpText,
  DatePickerEntryMode? initialEntryMode,
}) async {
  final style = AppPickerStyle.of(context);
  if (style == AppPickerStyle.cupertino) {
    final first = DateUtils.dateOnly(firstDate);
    final last = DateUtils.dateOnly(lastDate);
    final start = _clamp(DateUtils.dateOnly(initialDate ?? currentDate ?? DateTime.now()), first, last);
    final picked = await _showCupertinoWheel(
      context,
      initial: start,
      build: (onChanged) => CupertinoDatePicker(
        mode: CupertinoDatePickerMode.date,
        initialDateTime: start,
        minimumDate: first,
        maximumDate: last,
        onDateTimeChanged: onChanged,
      ),
    );
    return picked == null ? null : DateUtils.dateOnly(picked);
  }
  return showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    currentDate: currentDate,
    helpText: helpText,
    initialEntryMode: initialEntryMode ??
        (style == AppPickerStyle.input ? DatePickerEntryMode.input : DatePickerEntryMode.calendar),
  );
}

/// [showTimePicker], shaped for the platform (see [AppPickerStyle]). The iOS
/// wheel follows the device's 24-hour setting.
Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? helpText,
  TimePickerEntryMode? initialEntryMode,
}) async {
  final style = AppPickerStyle.of(context);
  if (style == AppPickerStyle.cupertino) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day, initialTime.hour, initialTime.minute);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    final picked = await _showCupertinoWheel(
      context,
      initial: start,
      build: (onChanged) => CupertinoDatePicker(
        mode: CupertinoDatePickerMode.time,
        initialDateTime: start,
        use24hFormat: use24h,
        onDateTimeChanged: onChanged,
      ),
    );
    return picked == null ? null : TimeOfDay.fromDateTime(picked);
  }
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: helpText,
    initialEntryMode: initialEntryMode ??
        (style == AppPickerStyle.input ? TimePickerEntryMode.input : TimePickerEntryMode.dial),
  );
}

/// [showDateRangePicker], opened on typed entry on desktops. iOS keeps
/// Flutter's full-screen range calendar: a range does not fit one wheel.
Future<DateTimeRange?> showAppDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  DateTime? currentDate,
  String? helpText,
  DatePickerEntryMode? initialEntryMode,
}) {
  final style = AppPickerStyle.of(context);
  return showDateRangePicker(
    context: context,
    firstDate: firstDate,
    lastDate: lastDate,
    initialDateRange: initialDateRange,
    currentDate: currentDate,
    helpText: helpText,
    initialEntryMode: initialEntryMode ??
        (style == AppPickerStyle.input ? DatePickerEntryMode.input : DatePickerEntryMode.calendar),
  );
}

DateTime _clamp(DateTime d, DateTime first, DateTime last) =>
    d.isBefore(first) ? first : (d.isAfter(last) ? last : d);

/// A wheel at the bottom of the screen with Cancel and Done. Done returns the
/// wheel's value (the initial one if it was not turned); Cancel or a tap
/// outside returns null.
Future<DateTime?> _showCupertinoWheel(
  BuildContext context, {
  required DateTime initial,
  required Widget Function(ValueChanged<DateTime> onChanged) build,
}) {
  var value = initial;
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (popupContext) => Container(
      height: 300,
      color: CupertinoColors.systemBackground.resolveFrom(popupContext),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CupertinoButton(
                  onPressed: () => Navigator.of(popupContext).pop(),
                  child: const Text('Cancel'),
                ),
                CupertinoButton(
                  onPressed: () => Navigator.of(popupContext).pop(value),
                  child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            Expanded(child: build((v) => value = v)),
          ],
        ),
      ),
    ),
  );
}
