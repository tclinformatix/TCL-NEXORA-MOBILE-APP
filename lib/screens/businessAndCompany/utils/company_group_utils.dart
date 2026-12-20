import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';
import '../../../utils/decode_size.dart';
import '../../../utils/date_formats.dart';

/// "Dhaka, Bangladesh" from the stored city and the country's display name;
/// either part may be missing, and `null` when both are.
String? formatHeadquarters({String? city, String? countryName}) {
  final parts = [
    (city ?? '').trim(),
    (countryName ?? '').trim(),
  ].where((part) => part.isNotEmpty).toList();
  return parts.isEmpty ? null : parts.join(', ');
}

/// `Apr 02, 2018` for a calendar date (the founded date), `—` when absent.
String formatCompanyGroupDate(DateTime? date) =>
    date == null ? '—' : dateFormat('MMM dd, yyyy').format(date);

/// `Apr 02, 2018  09:30 AM` for a moment (created / updated), `—` when absent.
String formatCompanyGroupDateTime(DateTime? dateTime) => dateTime == null
    ? '—'
    : dateFormat('MMM dd, yyyy  hh:mm a').format(dateTime.toLocal());

// ── Website ─────────────────────────────────────────────────────────────────

/// The website as the backend stores it. `Website` is a Django `URLField`,
/// which refuses an address without a scheme, while people type `example.com`,
/// so a missing scheme becomes `https://`. Empty stays empty.
String normalizeWebsite(String input) {
  final text = input.trim();
  if (text.isEmpty) return '';
  final hasScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*://').hasMatch(text);
  return hasScheme ? text : 'https://$text';
}

/// Whether [input] is something the backend will accept as a website: an
/// `http(s)` address with a real host (`localhost` or a dotted name). Empty is
/// valid (the field is optional).
bool isValidWebsite(String input) {
  final text = normalizeWebsite(input);
  if (text.isEmpty) return true;
  if (text.contains(RegExp(r'\s'))) return false;
  final uri = Uri.tryParse(text);
  if (uri == null) return false;
  if (uri.scheme != 'http' && uri.scheme != 'https') return false;
  final host = uri.host;
  if (host.isEmpty) return false;
  return host == 'localhost' || host.contains('.') && !host.endsWith('.');
}

/// The website without its scheme and trailing slash, for display.
String websiteLabel(String url) =>
    url.replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'/$'), '');

// ── Logo ────────────────────────────────────────────────────────────────────

/// A group's picture: the image at [url] in a rounded square, or a building
/// icon while there is none (or it cannot be loaded).
class CompanyGroupLogo extends StatelessWidget {
  final String? url;
  final double size;

  const CompanyGroupLogo({super.key, required this.url, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.apartment_rounded,
      size: size * 0.5,
      color: AppTheme.primaryColor,
    );
    final address = url;

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.08),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: address == null
          ? fallback
          : CachedNetworkImage(
              imageUrl: address,
              memCacheWidth: DecodeSize.of(context, size),
              width: size,
              height: size,
              fit: BoxFit.contain,
              placeholder: (_, _) => fallback,
              errorWidget: (_, _, _) => fallback,
            ),
    );
  }
}
