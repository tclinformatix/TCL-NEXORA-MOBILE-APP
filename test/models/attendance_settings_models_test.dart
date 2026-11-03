import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/attendance/attendance_settings_models.dart';

Map<String, dynamic> _settingsJson({Map<String, dynamic> extra = const {}}) => {
  'id': 7,
  'company': 3,
  'tracking_methods': ['card', 'mobile'],
  // The backend answers with labels, in its own order.
  'working_days': ['Saturday', 'Monday'],
  'standard_work_hours': '8.00',
  'overtime_enabled': true,
  'geolocation_required': false,
  'strict_attendance': false,
  'auto_lock_enabled': true,
  'lock_day_of_month': 5,
  'week_start_date': 5,
  ...extra,
};

void main() {
  group('AttendanceSettingsModel punch window', () {
    test('reads the limits and trims the day start to HH:mm', () {
      final model = AttendanceSettingsModel.fromJson(
        _settingsJson(
          extra: {
            'punch_before_shift_minutes': 90,
            'punch_after_shift_minutes': 0,
            'day_start_time': '06:30:00',
          },
        ),
      );

      expect(model.punchBeforeShiftMinutes, 90);
      expect(model.punchAfterShiftMinutes, 0);
      expect(model.dayStartTime, '06:30');
    });

    test('null limits mean any time, and a missing day start is midnight', () {
      final model = AttendanceSettingsModel.fromJson(
        _settingsJson(extra: {'punch_before_shift_minutes': null}),
      );

      expect(model.punchBeforeShiftMinutes, isNull);
      expect(model.punchAfterShiftMinutes, isNull);
      expect(model.dayStartTime, '00:00');
    });

    test('working days come back as lowercase keys the form can select', () {
      final model = AttendanceSettingsModel.fromJson(_settingsJson());

      expect(model.workingDays, ['saturday', 'monday']);
    });

    test('toJson sends null limits so "any time" can be saved', () {
      final json = AttendanceSettingsModel.fromJson(_settingsJson()).toJson();

      expect(json.containsKey('punch_before_shift_minutes'), isTrue);
      expect(json['punch_before_shift_minutes'], isNull);
      expect(json['punch_after_shift_minutes'], isNull);
      expect(json['day_start_time'], '00:00');
    });
  });

  group('formatPunchLimit', () {
    test('words each case the way the web does', () {
      expect(formatPunchLimit(null, before: true), 'Any time');
      expect(formatPunchLimit(0, before: true), 'From shift start');
      expect(formatPunchLimit(0, before: false), 'Until shift end');
      expect(formatPunchLimit(45, before: true), '45m before shift');
      expect(formatPunchLimit(120, before: false), '2h after shift');
      expect(formatPunchLimit(90, before: false), '1h 30m after shift');
    });
  });

  group('LocationPunchWindowRow', () {
    test('reads a location with an override and one without', () {
      final rows = [
        {
          'location': 11,
          'location_name': 'Head Office',
          'override': {
            'id': 4,
            'company': 3,
            'location': 11,
            'location_name': 'Head Office',
            'punch_before_shift_minutes': 30,
            'punch_after_shift_minutes': null,
            'day_start_time': '05:00:00',
          },
        },
        {'location': 12, 'location_name': 'Warehouse', 'override': null},
      ].map(LocationPunchWindowRow.fromJson).toList();

      expect(rows.first.locationId, 11);
      expect(rows.first.override?.id, '4');
      expect(rows.first.override?.punchBeforeShiftMinutes, 30);
      expect(rows.first.override?.punchAfterShiftMinutes, isNull);
      expect(rows.first.override?.dayStartTime, '05:00');
      expect(rows.last.locationName, 'Warehouse');
      expect(rows.last.override, isNull);
    });
  });
}
