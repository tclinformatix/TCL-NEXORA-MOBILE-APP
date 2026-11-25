import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/profile_provider.dart';
import 'package:nexora/services/api_service.dart';

const _signed =
    'https://acc.r2.cloudflarestorage.com/bucket/employee_photo/a.jpg'
    '?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Expires=3600'
    '&X-Amz-Signature=abc123';

void main() {
  test('a signed object-store link is recognised', () {
    expect(BackendConfig.isPresignedUrl(Uri.parse(_signed)), isTrue);
    expect(
      BackendConfig.isPresignedUrl(
        Uri.parse('http://127.0.0.1:8000/media_files/a.jpg?v=2'),
      ),
      isFalse,
    );
  });

  test('only an unsigned photo link gets a cache-buster', () {
    final now = DateTime.fromMillisecondsSinceEpoch(42);

    expect(ProfileProvider.freshPictureUrl(_signed, now: now), _signed);
    expect(
      ProfileProvider.freshPictureUrl('http://x/a.jpg', now: now),
      'http://x/a.jpg?v=42',
    );
    expect(
      ProfileProvider.freshPictureUrl('http://x/a.jpg?s=1', now: now),
      'http://x/a.jpg?s=1&v=42',
    );
  });
}
