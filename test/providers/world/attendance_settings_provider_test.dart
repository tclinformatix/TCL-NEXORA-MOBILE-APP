// AttendanceSettingsProvider, through the app's own repositories, on sample data and on a
// failing server: every public call, in the order the page makes them.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/attendanceProviders/attendance_settings_provider.dart';

import '../../helpers/provider_world.dart';

void main() {
  providerTest('AttendanceSettingsProvider answers every call', (w, backend) async {
    final p = w.read<AttendanceSettingsProvider>();
    await w.attempt(() => p.checkActionPermissions(context: w.context, forceRefresh: true));
    await w.attempt(() => p.fetchUtils(force: true));
    await w.attempt(() => p.selectCompany(1));
    await w.attempt(() => p.fetchSettings(force: true));
    await w.attempt(() => p.deleteSettings());
    await w.attempt(() => p.fetchHistoryById(force: true));
    await w.attempt(() async => p.clearHistoryById());
    await w.attempt(() => p.fetchLocationPunchWindows());
    await w.attempt(() async => p.resetDataAndState());
    expect(p.hasListeners, isTrue, reason: 'still mounted in the app');
  });
}
