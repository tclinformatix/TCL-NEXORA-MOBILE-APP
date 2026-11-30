import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/profile_model.dart';
import 'package:nexora/providers/profile_provider.dart';
import 'package:nexora/repositories/profile_repository.dart';
import 'package:nexora/screens/profile_picture_preview_screen.dart';
import 'package:nexora/theme/app_theme.dart';

/// A 1x1 PNG.
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Repository extends Fake implements ProfileRepository {
  @override
  Future<UserProfileModel> fetchMyProfile() async => UserProfileModel.fromJson({
    'full_name': 'Ayesha Rahman',
    'picture': 'https://example.com/me.png',
  });
}

void main() {
  testWidgets('offers no Change Photo to someone who may only look', (
    tester,
  ) async {
    final provider = ProfileProvider(repository: _Repository());
    await provider.fetchProfile();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ProfilePicturePreviewScreen(
          source: provider,
          pictureUrl: () => provider.profile?.picture,
          isUploading: () => false,
          imageProviderOf: (_) => MemoryImage(_pixel),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Close'), findsOneWidget);
    expect(find.text('Change Photo'), findsNothing);
  });

  testWidgets('opens from the avatar, offers Change Photo and closes', (
    tester,
  ) async {
    final provider = ProfileProvider(repository: _Repository());
    await provider.fetchProfile();
    var changes = 0;
    final image = MemoryImage(_pixel);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  profilePicturePreviewRoute(
                    source: provider,
                    pictureUrl: () => provider.profile?.picture,
                    isUploading: () => provider.isUploadingPicture,
                    onChangePhoto: () => changes++,
                    imageProviderOf: (_) => image,
                  ),
                ),
                child: Hero(
                  tag: profilePictureHeroTag,
                  child: SizedBox.square(
                    dimension: 120,
                    child: Image(image: image, fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(Hero));
    // Mid-flight the picture is drawn by the shuttle, without errors.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();

    // Two fingers moving apart zoom in.
    final center = tester.getCenter(find.byType(InteractiveViewer));
    final left = await tester.startGesture(center - const Offset(30, 0));
    final right = await tester.startGesture(center + const Offset(30, 0));
    await left.moveBy(const Offset(-120, 0));
    await right.moveBy(const Offset(120, 0));
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    final zoomed = tester.widget<Transform>(
      find
          .descendant(
            of: find.byType(InteractiveViewer),
            matching: find.byType(Transform),
          )
          .first,
    );
    expect(zoomed.transform.getMaxScaleOnAxis(), greaterThan(1.5));

    await tester.tap(find.text('Change Photo'));
    expect(changes, 1);

    // The close button sits at the top right.
    final close = tester.getCenter(find.byTooltip('Close'));
    expect(close.dx, greaterThan(400));
    expect(close.dy, lessThan(100));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePicturePreviewScreen), findsNothing);
  });
}
