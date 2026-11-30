import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/general/show_toast_message.dart';

/// Shared by the avatar on My Profile and the picture in the preview.
const String profilePictureHeroTag = 'my-profile-picture';

/// The same for another employee's picture, on Employee Details.
String employeePictureHeroTag(String employeeId) =>
    'employee-picture-$employeeId';

/// Lets the user pick a new profile picture; null when they backed out or the
/// file can't be used (which is toasted).
Future<PlatformFile?> pickProfilePicture() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  if (file == null) return null;

  const maxBytes = 5 * 1024 * 1024;
  final size = await file.length();
  if (size == null) {
    CustomToast.showToast('Failed to get file size', type: ToastType.error);
    return null;
  }
  if (size > maxBytes) {
    CustomToast.showToast(
      'Image must be 5MB or smaller',
      type: ToastType.error,
    );
    return null;
  }
  return file;
}

ImageProvider _cachedImage(String url) => CachedNetworkImageProvider(url);

/// The preview as a fade over the page, so the hero flight is what moves. See
/// [ProfilePicturePreviewScreen] for the parameters.
Route<void> profilePicturePreviewRoute({
  required Listenable source,
  required String? Function() pictureUrl,
  required bool Function() isUploading,
  VoidCallback? onChangePhoto,
  String heroTag = profilePictureHeroTag,
  ImageProvider Function(String url) imageProviderOf = _cachedImage,
}) => PageRouteBuilder<void>(
  transitionDuration: const Duration(milliseconds: 300),
  reverseTransitionDuration: const Duration(milliseconds: 250),
  pageBuilder: (_, _, _) => ProfilePicturePreviewScreen(
    source: source,
    pictureUrl: pictureUrl,
    isUploading: isUploading,
    onChangePhoto: onChangePhoto,
    heroTag: heroTag,
    imageProviderOf: imageProviderOf,
  ),
  transitionsBuilder: (_, animation, _, child) =>
      FadeTransition(opacity: animation, child: child),
);

/// Draws the picture in flight, going from the avatar's circle to the square
/// corners of the preview and back.
Widget profilePictureFlight(Animation<double> animation, ImageProvider image) =>
    AnimatedBuilder(
      animation: animation,
      child: Image(image: image, fit: BoxFit.cover, gaplessPlayback: true),
      builder: (context, child) => LayoutBuilder(
        builder: (context, constraints) => ClipRRect(
          borderRadius: BorderRadius.circular(
            constraints.biggest.shortestSide / 2 * (1 - animation.value),
          ),
          child: SizedBox.expand(child: child),
        ),
      ),
    );

/// A profile picture on its own: pinch to zoom, close at the top right and
/// Change Photo at the bottom. It follows [source], so a newly uploaded picture
/// shows in place.
class ProfilePicturePreviewScreen extends StatefulWidget {
  /// What [pictureUrl] and [isUploading] read from.
  final Listenable source;
  final String? Function() pictureUrl;
  final bool Function() isUploading;

  /// Null hides Change Photo, for someone who may only look.
  final VoidCallback? onChangePhoto;

  /// The tag of the avatar the preview opens from.
  final String heroTag;
  final ImageProvider Function(String url) imageProviderOf;

  const ProfilePicturePreviewScreen({
    super.key,
    required this.source,
    required this.pictureUrl,
    required this.isUploading,
    this.onChangePhoto,
    this.heroTag = profilePictureHeroTag,
    this.imageProviderOf = _cachedImage,
  });

  @override
  State<ProfilePicturePreviewScreen> createState() =>
      _ProfilePicturePreviewScreenState();
}

class _ProfilePicturePreviewScreenState
    extends State<ProfilePicturePreviewScreen> {
  /// Width over height of the picture, so the hero lands on exactly the area
  /// the picture fills.
  double _aspectRatio = 1;
  String? _measuredUrl;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A cached picture answers at once, in time for the first frame.
    final url = widget.pictureUrl();
    if (url != null) _measure(url);
  }

  void _measure(String url) {
    if (url == _measuredUrl) return;
    _measuredUrl = url;
    _stopListening();
    final stream = widget
        .imageProviderOf(url)
        .resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((info, synchronous) {
      final ratio = info.image.width / info.image.height;
      info.dispose();
      if (!mounted || ratio == _aspectRatio) return;
      if (synchronous) {
        _aspectRatio = ratio;
      } else {
        setState(() => _aspectRatio = ratio);
      }
    }, onError: (_, _) {});
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _stopListening() {
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.source, builder: _preview);

  Widget _preview(BuildContext context, Widget? _) {
    final url = widget.pictureUrl();
    if (url != null) _measure(url);
    final uploading = widget.isUploading();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: SizedBox.expand(
                  child: Center(
                    child: url == null
                        ? const _MissingPicture()
                        : AspectRatio(
                            aspectRatio: _aspectRatio,
                            child: _picture(widget.imageProviderOf(url)),
                          ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                minimum: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    if (widget.onChangePhoto != null)
                      ElevatedButton.icon(
                        onPressed: uploading ? null : widget.onChangePhoto,
                        icon: uploading
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.camera_alt_rounded),
                        label: Text(uploading ? 'Uploading…' : 'Change Photo'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white24,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.white12,
                          disabledForegroundColor: Colors.white70,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _picture(ImageProvider image) => Hero(
    tag: widget.heroTag,
    flightShuttleBuilder: (_, animation, _, _, _) =>
        profilePictureFlight(animation, image),
    child: Image(
      image: image,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      semanticLabel: 'Profile picture',
      errorBuilder: (_, _, _) => const _MissingPicture(),
    ),
  );
}

class _MissingPicture extends StatelessWidget {
  const _MissingPicture();

  @override
  Widget build(BuildContext context) => const Center(
    child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 56),
  );
}
