import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/employees/utils/employee_widgets.dart';

void main() {
  testWidgets('a photo is decoded for the size of its avatar', (tester) async {
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: EmployeeAvatar(
          photoUrl: 'https://files.test/a.jpg',
          initials: 'AK',
          radius: 20,
        ),
      ),
    );
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    // 40 wide, half as much again for a landscape photo, at 3 pixels each.
    expect(image.memCacheWidth, 180);
    expect(image.memCacheHeight, isNull, reason: 'both would stretch it');
  });

  testWidgets('the bundled logos are small copies of the originals', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final logos = Directory('assets/logos').listSync().whereType<File>();
      expect(logos, isNotEmpty);
      for (final logo in logos) {
        final name = logo.uri.pathSegments.last;
        final codec = await ui.instantiateImageCodec(await logo.readAsBytes());
        final image = (await codec.getNextFrame()).image;
        expect(image.width, lessThanOrEqualTo(800), reason: name);
        image.dispose();
        codec.dispose();
        expect(File('assets_src/logos/$name').existsSync(), isTrue);
      }
    });
  });
}
