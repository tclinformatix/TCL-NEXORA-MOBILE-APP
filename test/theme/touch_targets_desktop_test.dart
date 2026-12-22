import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'touch_targets_test.dart' show linkSize;

/// Its own file so the app theme is first built on a desktop platform, as it
/// is in the desktop app (see touch_targets_test.dart).
void main() {
  for (final platform in [TargetPlatform.linux]) {
    testWidgets('a text button stays compact on ${platform.name}', (
      tester,
    ) async {
      final size = await linkSize(tester, platform);
      expect(size.height, lessThan(48));
      expect(size.width, greaterThanOrEqualTo(40));
    });
  }

}
