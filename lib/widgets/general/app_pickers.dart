import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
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
  static AppPickerStyle of(BuildContext context) =>
      switch (Theme.of(context).platform) {
        TargetPlatform.iOS => cupertino,
        TargetPlatform.linux ||
        TargetPlatform.windows ||
        TargetPlatform.macOS => input,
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
    final start = _clamp(
      DateUtils.dateOnly(initialDate ?? currentDate ?? DateTime.now()),
      first,
      last,
    );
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
    initialEntryMode:
        initialEntryMode ??
        (style == AppPickerStyle.input
            ? DatePickerEntryMode.input
            : DatePickerEntryMode.calendar),
    builder: _dayFirst,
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
    final start = DateTime(
      now.year,
      now.month,
      now.day,
      initialTime.hour,
      initialTime.minute,
    );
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
    initialEntryMode:
        initialEntryMode ??
        (style == AppPickerStyle.input
            ? TimePickerEntryMode.input
            : TimePickerEntryMode.dial),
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
    initialEntryMode:
        initialEntryMode ??
        (style == AppPickerStyle.input
            ? DatePickerEntryMode.input
            : DatePickerEntryMode.calendar),
    builder: _dayFirst,
  );
}

/// The date pickers' typed fields read and show day/month/year, the order of
/// the app's own date fields. The app ships no localizations, so Flutter's
/// fallback would otherwise expect month first (12/01 = 1 December).
Widget _dayFirst(BuildContext context, Widget? child) => Localizations.override(
  context: context,
  delegates: const [_DayFirstLocalizationsDelegate()],
  child: child,
);

class _DayFirstLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _DayFirstLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        const DayFirstMaterialLocalizations(),
      );

  @override
  bool shouldReload(_DayFirstLocalizationsDelegate old) => false;
}

/// Flutter's English localizations with compact dates as dd/mm/yyyy.
class DayFirstMaterialLocalizations extends DefaultMaterialLocalizations {
  const DayFirstMaterialLocalizations();

  @override
  String get dateHelpText => 'dd/mm/yyyy';

  @override
  String formatCompactDate(DateTime date) =>
      '${_two(date.day)}/${_two(date.month)}/${date.year.toString().padLeft(4, '0')}';

  @override
  DateTime? parseCompactDate(String? inputString) {
    final parts = inputString?.trim().split('/');
    if (parts == null || parts.length != 3 || parts[2].length != 4) return null;
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day == null ||
        month == null ||
        year == null ||
        month < 1 ||
        month > 12 ||
        day < 1) {
      return null;
    }
    final date = DateTime(year, month, day);
    // 31/02 would roll over into March.
    return date.month == month && date.day == day ? date : null;
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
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
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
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
