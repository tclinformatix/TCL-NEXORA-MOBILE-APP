import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/services/platform_capabilities.dart';

void main() {
  test('each platform is asked only for what its plugins support', () {
    String can(PlatformCapabilities c) => [
      if (c.push) 'push',
      if (c.minimize) 'minimize',
      if (c.progressNotifications) 'progress',
      if (c.updatesItself) 'update',
    ].join(' ');

    expect(
      can(PlatformCapabilities.of('android')),
      'push minimize progress',
    );
    expect(can(PlatformCapabilities.of('ios')), 'push');
    expect(can(PlatformCapabilities.of('macos')), 'push');
    expect(can(PlatformCapabilities.of('windows')), 'update');
    expect(can(PlatformCapabilities.of('linux')), 'update');
    expect(can(PlatformCapabilities.of('linux', snap: true)), '');
    expect(can(PlatformCapabilities.of('android', web: true)), '');
  });
}
