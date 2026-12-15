import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';
import '../../../utils/decode_size.dart';

const _imageExtensions = ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'];

String employeeLeaveFileExtension(String fileName) {
  final dotIndex = fileName.lastIndexOf('.');
  if (dotIndex <= 0 || dotIndex == fileName.length - 1) return '';
  return fileName.substring(dotIndex + 1).toLowerCase();
}

IconData _fileIcon(String extension) {
  switch (extension.toLowerCase()) {
    case 'pdf':
      return Icons.picture_as_pdf_rounded;
    case 'doc':
    case 'docx':
      return Icons.description_rounded;
    default:
      return Icons.insert_drive_file_rounded;
  }
}

Color _fileIconColor(String extension) {
  switch (extension.toLowerCase()) {
    case 'pdf':
      return Colors.redAccent;
    case 'doc':
    case 'docx':
      return Colors.blueAccent;
    default:
      return AppTheme.primaryColor;
  }
}

/// Shared "supporting document" row used by both the leave request Details
/// screen and the create/edit form modal.
///
/// The leading slot shows a real thumbnail for image files (network,
/// in-memory, or local-file bytes — whichever is supplied) and falls back to
/// a file-type icon for everything else (PDFs/docs) or on a load failure.
/// Actions (view/download/remove) are shown in a compact trailing row. Pass
/// only the callbacks that apply to the screen/document (e.g. the Details
/// screen never passes [onRemove], the form modal never passes [onDownload]).
class EmployeeLeaveDocumentTile extends StatelessWidget {
  final String fileName;
  final String extension;
  final String? subtitle;
  final Widget? trailingBadge;
  final String? networkImageUrl;
  final Uint8List? localImageBytes;
  final String? localImagePath;
  final VoidCallback? onView;
  final VoidCallback? onDownload;
  final VoidCallback? onRemove;
  final bool isOpening;
  final bool isDownloading;

  const EmployeeLeaveDocumentTile({
    super.key,
    required this.fileName,
    required this.extension,
    this.subtitle,
    this.trailingBadge,
    this.networkImageUrl,
    this.localImageBytes,
    this.localImagePath,
    this.onView,
    this.onDownload,
    this.onRemove,
    this.isOpening = false,
    this.isDownloading = false,
  });

  bool get _isImage => _imageExtensions.contains(extension.toLowerCase());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainer,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.dividerColor.withAlpha(60)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: _leading(context),
          ),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  Text(
                    fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _extensionBadge(context),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      if (trailingBadge != null) trailingBadge!,
                    ],
                  ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(4),
            child: _actions(context),
          ),
        ],
      ),
    );
  }

  Widget _extensionBadge(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = extension.trim().isEmpty ? 'FILE' : extension.toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _leading(BuildContext context) {
    const size = 52.0;
    final iconSize = Theme.of(context).textTheme.bodyLarge?.fontSize;
    Widget child;
    if (_isImage) {
      if (localImageBytes != null) {
        child = Image.memory(
          localImageBytes!,
          cacheWidth: DecodeSize.coverWidth(context, size),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackIcon(context),
        );
      } else if (!kIsWeb && localImagePath != null) {
        child = Image.file(
          File(localImagePath!),
          cacheWidth: DecodeSize.coverWidth(context, size),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackIcon(context),
        );
      } else if (networkImageUrl != null && networkImageUrl!.isNotEmpty) {
        child = CachedNetworkImage(
          imageUrl: networkImageUrl!,
          memCacheWidth: DecodeSize.coverWidth(context, size),
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (_, __) => Center(
            child: SizedBox.square(
              dimension: iconSize,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          errorWidget: (_, __, ___) => _fallbackIcon(context),
        );
      } else {
        child = _fallbackIcon(context);
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: size, height: size, child: child),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: AppTheme.primaryColor.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Icon(
        _fileIcon(extension),
        color: _fileIconColor(extension),
        size: Theme.of(context).textTheme.titleLarge?.fontSize
      ),
    );
  }

  Widget _fallbackIcon(BuildContext context) {
    return Container(
      color: AppTheme.primaryColor.withAlpha(30),
      alignment: Alignment.center,
      child: Icon(
        _fileIcon(extension),
        color: _fileIconColor(extension),
        size: Theme.of(context).textTheme.titleLarge?.fontSize,
      ),
    );
  }

  Widget _actions(BuildContext context) {
    final buttons = <Widget>[];
    if (onView != null || isOpening) {
      buttons.add(
        isOpening
            ? const _ActionProgressIndicator()
            : _actionButton(
                context: context,
                icon: Icons.open_in_new_rounded,
                tooltip: 'Open document',
                onPressed: onView,
              ),
      );
    }
    if (onDownload != null || isDownloading) {
      buttons.add(
        isDownloading
            ? const _ActionProgressIndicator()
            : _actionButton(
                context: context,
                icon: Icons.download_outlined,
                tooltip: 'Download document',
                onPressed: onDownload,
              ),
      );
    }
    if (onRemove != null) {
      buttons.add(
        _actionButton(
          context: context,
          icon: Icons.delete_outline_rounded,
          tooltip: 'Remove document',
          onPressed: onRemove,
          color: AppTheme.dangerColor,
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, spacing: 4, children: buttons);
  }

  Widget _actionButton({
    required BuildContext context,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    Color? color,
  }) {
    final resolvedColor = color ?? Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: resolvedColor.withAlpha(40),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          child: InkWell(
            customBorder: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                icon,
                size: Theme.of(context).textTheme.bodyLarge?.fontSize,
                color: resolvedColor
              )
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionProgressIndicator extends StatelessWidget {
  const _ActionProgressIndicator();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: SizedBox.square(
          dimension: Theme.of(context).textTheme.bodyLarge?.fontSize,
          child: const CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}
