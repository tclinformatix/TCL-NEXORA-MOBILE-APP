import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/general/show_toast_message.dart';

/// Opens [uri] in the app that handles it: the browser, the email app, the
/// phone dialer.
///
/// A device may have none (a tablet that cannot call, a desktop with no mail
/// client), and then the platform either says no or throws. Either way the
/// person is told, rather than the tap doing nothing or the error escaping.
Future<bool> openExternal(
  Uri uri, {
  LaunchMode mode = LaunchMode.externalApplication,
}) async {
  try {
    if (await launchUrl(uri, mode: mode)) return true;
  } on Object catch (error) {
    debugPrint('openExternal($uri): $error');
  }
  CustomToast.showToast(switch (uri.scheme) {
    'mailto' => 'No email app on this device can send this.',
    'tel' => 'This device cannot make phone calls.',
    _ => 'Could not open the link.',
  }, type: ToastType.error);
  return false;
}
