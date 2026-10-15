import 'package:material_ui/material_ui.dart';

class ModalHeaderSliverAppBar extends StatelessWidget {
  final IconData icon;
  final Widget? leading;
  final String? title;
  final Widget? titleWidget;
  final void Function() onClose;

  const ModalHeaderSliverAppBar({super.key, required this.icon, this.leading, this.title, this.titleWidget, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      leadingWidth: 20,
      actionsPadding: const EdgeInsets.all(0),
      shape: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      leading: leading ?? Icon(icon),
      title: titleWidget ?? Text(title ?? '', maxLines: 2,),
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