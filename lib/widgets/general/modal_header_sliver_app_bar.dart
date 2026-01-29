import 'package:flutter/material.dart';

class ModalHeaderSliverAppBar extends StatelessWidget {
  final IconData icon;
  final String title;
  final void Function() onClose;

  const ModalHeaderSliverAppBar({super.key, required this.icon, required this.title, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      leadingWidth: 20,
      actionsPadding: const EdgeInsets.all(0),
      shape: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      leading: const Icon(Icons.upload_file_outlined),
      title: const Text('Export Employee Data', maxLines: 2,),
      titleTextStyle: Theme.of(context).textTheme.bodyMedium,
      backgroundColor: Theme.of(context).bottomSheetTheme.modalBackgroundColor,
      actions: [
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close),
          tooltip: 'Close',
        ),
      ],
    );
  }
}