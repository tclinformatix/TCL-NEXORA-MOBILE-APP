import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../utils/date_formats.dart';

// ── Export Report Generic Modal ────────────────────────────────────────────────

class ModalNote {
  final IconData? icon;
  final String title;
  final String note;
  final MaterialColor? color;

  ModalNote({
    this.icon,
    required this.title,
    required this.note,
    this.color = Colors.teal,
  });
}

/// Renders a [ModalNote] as a tinted, rounded info card.
class ModalNoteCard extends StatelessWidget {
  final ModalNote note;
  const ModalNoteCard({super.key, required this.note});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: note.color!.withAlpha(30),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          if (note.icon != null) ...[
            Icon(
              note.icon!,
              color: note.color,
              size: Theme.of(context).textTheme.bodyMedium?.fontSize,
            ),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  note.title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: note.color,
                  ),
                ),
                Text(
                  note.note,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: note.color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Builds the "Selected Range" note shown once both custom-range dates are set.
ModalNote selectedRangeNote(DateTime start, DateTime end) {
  final formatter = DateFormat('MMM d, yyyy');
  final days = end.difference(start).inDays.abs() + 1;
  return ModalNote(
    icon: Icons.date_range_rounded,
    title: 'Selected Range',
    note:
        '${formatter.format(start)} to ${formatter.format(end)}\n'
        'Duration: $days day${days == 1 ? '' : 's'}',
  );
}

class ExportReportGenericModal extends StatelessWidget {
  final String modalTitle;
  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget? subTitle;
  final Map<String, String>? details;
  final Widget? child;
  final ModalNote? modalNote;
  final List<Widget>? actions;

  const ExportReportGenericModal({
    super.key,
    required this.modalTitle,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subTitle,
    this.details,
    this.child,
    this.modalNote,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          physics: const NeverScrollableScrollPhysics(),
          slivers: [
            ModalHeaderSliverAppBar(
              icon: icon,
              title: modalTitle,
              onClose: () => Navigator.pop(context),
            ),
            SliverFillRemaining(
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      children: [
                        Center(
                          child: Column(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                alignment: Alignment.center,
                                decoration: ShapeDecoration(
                                  color: iconColor.withAlpha(40),
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: Icon(icon, color: iconColor, size: 28),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                title,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                              if (subTitle != null) ...[
                                const SizedBox(height: 6),
                                subTitle!,
                              ],
                            ],
                          ),
                        ),

                        if (details != null && details!.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blueGrey.withAlpha(40),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              spacing: 16,
                              children: [
                                for (var detail in details!.entries) ...[
                                  Row(
                                    spacing: 6,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 1,
                                        child: Text(
                                          detail.key,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          detail.value,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        if (child != null) ...[
                          const SizedBox(height: 16),
                          child!,
                        ],

                        if (modalNote != null) ...[
                          const SizedBox(height: 16),
                          ModalNoteCard(note: modalNote!),
                        ],
                      ],
                    ),
                  ),
                  if (actions != null && actions!.isNotEmpty) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 12,
                        children: actions!,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExportMainModal extends StatelessWidget {
  final IconData icon;
  final String modalTitle;
  final IconTitleSubtitleObject exportModalHeader;
  final String description;
  final List<ExportTypeButton> exportButtons;

  /// A control shown under the description, above the report types (a date to
  /// pick, say).
  final Widget? extra;
  const ExportMainModal({
    super.key,
    required this.icon,
    required this.modalTitle,
    required this.exportModalHeader,
    required this.description,
    required this.exportButtons,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: icon,
              title: modalTitle,
              onClose: () => Navigator.pop(context),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Center(
                    child: ExportModalHeader(
                      exportModalHeader: exportModalHeader,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),

                  const SizedBox(height: 20),

                  if (extra != null) ...[extra!, const SizedBox(height: 16)],

                  GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: exportButtons,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExportModalHeader extends StatelessWidget {
  final IconTitleSubtitleObject exportModalHeader;
  const ExportModalHeader({super.key, required this.exportModalHeader});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        color: Colors.blueGrey.withAlpha(40),
      ),
      child: Row(
        spacing: 16,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.blue.withAlpha(40),
            ),
            child: exportModalHeader.icon != null
                ? Icon(exportModalHeader.icon, color: Colors.blue)
                : Text(
                    exportModalHeader.textIcon ?? 'N/A',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue
                    ),
                ),
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  exportModalHeader.title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (exportModalHeader.widgetSubtitle != null) ...[
                  exportModalHeader.widgetSubtitle!,
                ],
                if (exportModalHeader.subtitle != null) ...[
                  Text(
                    exportModalHeader.subtitle!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ExportTypeButton extends StatelessWidget {
  final IconTitleSubtitleObject uiData;
  final VoidCallback onTap;
  const ExportTypeButton({
    super.key,
    required this.uiData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.blueGrey.withAlpha(20),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).dividerColor.withAlpha(130),
          ),
        ),
        child: Column(
          spacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: uiData.color.withAlpha(40),
              ),
              child: Icon(uiData.icon, color: uiData.color),
            ),

            Text(
              uiData.title,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),

            if (uiData.subtitle != null) ...[
              Text(
                uiData.subtitle!,
                style: Theme.of(context).textTheme.labelLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class IconTitleSubtitleObject {
  final IconData? icon;
  final String? textIcon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? widgetSubtitle;

  IconTitleSubtitleObject({
    this.icon,
    this.textIcon,
    required this.color,
    required this.title,
    this.subtitle,
    this.widgetSubtitle,
  });
}

/// Read-only date field with a calendar affordance and an optional clear button,
/// used by the employee and company custom-range export modals.
class DateSelectionField extends StatefulWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  const DateSelectionField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  @override
  State<DateSelectionField> createState() => _DateSelectionFieldState();
}

class _DateSelectionFieldState extends State<DateSelectionField> {
  final _controller = TextEditingController();

  String _format(DateTime? date) =>
      date == null ? '' : dateFormat('dd/MM/yyyy').format(date);

  @override
  void initState() {
    super.initState();
    _controller.text = _format(widget.value);
  }

  @override
  void didUpdateWidget(covariant DateSelectionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.text = _format(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomTextFormField(
    controller: _controller,
    label: widget.label,
    isRequired: true,
    isReadOnly: true,
    hint: 'dd/mm/yyyy',
    suffix: (widget.value != null && widget.onClear != null)
        ? IconButton(
            tooltip: 'Clear',
            onPressed: widget.onClear,
            icon: const Icon(Icons.close),
          )
        : null,
    suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
    onTap: widget.onTap,
  );
}
