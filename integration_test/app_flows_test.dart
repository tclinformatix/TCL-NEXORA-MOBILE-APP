import 'package:integration_test/integration_test.dart';

import 'flows/app_flows.dart';

/// The app's main journeys on a device or emulator, against the fake server:
///
///   flutter test integration_test -d <device>
///
/// test/flows/app_flows_test.dart runs the same flows on the host.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  appFlows();
}
