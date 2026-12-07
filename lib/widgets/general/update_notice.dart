import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/app_update_service.dart';

/// Tells the user, once per start, that a newer build can be downloaded.
/// Does nothing where a store updates the app.
class UpdateNotice extends StatefulWidget {
  final Widget child;
  final AppUpdateService? service;
  final Future<bool> Function(Uri url)? open;

  const UpdateNotice({super.key, required this.child, this.service, this.open});

  @override
  State<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends State<UpdateNotice> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final update = await (widget.service ?? AppUpdateService()).check();
    if (update == null || !mounted) return;
    toastification.show(
      type: ToastificationType.info,
      style: ToastificationStyle.minimal,
      title: Text('Nexora ${update.version} is available'),
      description: const Text('Click to download it'),
      callbacks: ToastificationCallbacks(
        onTap: (item) {
          toastification.dismiss(item);
          (widget.open ?? launchUrl)(update.url);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
