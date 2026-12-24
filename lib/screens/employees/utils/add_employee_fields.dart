import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_details_models.dart';
import '../../../services/download_manager.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../leaveManagement/utils/employee_leave_document_tile.dart';

// The fields the Add Employee steps are made of. Every one of them is a view of
// a value held in the draft: it shows `value`, reports a change, and follows the
// draft when something else changes it (a new blank form, the same-as-present
// address), so no step keeps a copy of its own.

/// A text field bound to a draft value.
class EmployeeTextField extends StatefulWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? hint;
  final bool isRequired;
  final bool isReadOnly;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int minLines;
  final int maxLines;
  final Widget? suffixIcon;
  final String? errorText;

  const EmployeeTextField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.isRequired = false,
    this.isReadOnly = false,
    this.keyboardType,
    this.inputFormatters,
    this.minLines = 1,
    this.maxLines = 1,
    this.suffixIcon,
    this.errorText,
  });

  @override
  State<EmployeeTextField> createState() => _EmployeeTextFieldState();
}

class _EmployeeTextFieldState extends State<EmployeeTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(EmployeeTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // What the user typed already is the draft's value; anything else changed
    // behind the field's back.
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextFormField(
      controller: _controller,
      label: widget.label,
      hint: widget.hint,
      isRequired: widget.isRequired,
      isReadOnly: widget.isReadOnly,
      textInputType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      suffixIcon: widget.suffixIcon,
      errorText: widget.errorText,
      onChanged: (value) => widget.onChanged(value ?? ''),
    );
  }
}

/// A date field bound to a draft value; a tap opens the picker. An optional date
/// can be cleared again.
class EmployeeDateField extends StatefulWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool isRequired;
  final DateTime? firstDate;
  final DateTime? lastDate;

  /// The month the picker opens on when there is no value yet.
  final DateTime? initialDate;

  const EmployeeDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isRequired = false,
    this.firstDate,
    this.lastDate,
    this.initialDate,
  });

  @override
  State<EmployeeDateField> createState() => _EmployeeDateFieldState();
}

class _EmployeeDateFieldState extends State<EmployeeDateField> {
  late final TextEditingController _controller = TextEditingController(
    text: _text(widget.value),
  );

  static String _text(DateTime? date) =>
      date == null ? '' : formatEmployeeDate(date);

  @override
  void didUpdateWidget(EmployeeDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final text = _text(widget.value);
    if (text != _controller.text) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final first = widget.firstDate ?? DateTime(1950);
    final last = widget.lastDate ?? DateTime(2100);
    var initial = widget.value ?? widget.initialDate ?? employeeToday();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    widget.onChanged(employeeDateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final canClear = !widget.isRequired && widget.value != null;
    return CustomTextFormField(
      controller: _controller,
      label: widget.label,
      hint: 'Select date',
      isRequired: widget.isRequired,
      isReadOnly: true,
      onTap: _pick,
      suffixIcon: canClear
          ? IconButton(
              tooltip: 'Clear date',
              onPressed: () => widget.onChanged(null),
              icon: const Icon(Icons.close_rounded, size: 18),
            )
          : const Icon(Icons.calendar_today_outlined, size: 18),
    );
  }
}

/// A pick from a fixed list of `key → label` choices. The list is small enough
/// to search in memory.
class EmployeeChoiceField extends StatefulWidget {
  final String label;
  final IconData icon;
  final String placeholder;
  final Map<String, String> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool isRequired;

  const EmployeeChoiceField({
    super.key,
    required this.label,
    required this.icon,
    required this.placeholder,
    required this.options,
    required this.value,
    required this.onChanged,
    this.isRequired = false,
  });

  @override
  State<EmployeeChoiceField> createState() => _EmployeeChoiceFieldState();
}

class _EmployeeChoiceFieldState extends State<EmployeeChoiceField> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EntityFilterDropdown<MapEntry<String, String>>(
      label: widget.label,
      icon: widget.icon,
      isRequired: widget.isRequired,
      defaultValue: widget.placeholder,
      items: widget.options.entries.toList(),
      displayText: (entry) => entry.value,
      idOf: (entry) => entry.key,
      selectedId: widget.value,
      searchController: _searchController,
      filterLocally: true,
      onChanged: (id) => widget.onChanged(id as String?),
    );
  }
}

/// A pick from a company's long list (locations, departments…), searched and
/// paged on the server. The search box is driven from here: a keystroke asks
/// [onSearch] for the new list half a second after the last one.
class EmployeeLookupField<T> extends StatefulWidget {
  final String label;
  final IconData icon;
  final String placeholder;
  final List<T> items;
  final String Function(T item) displayText;
  final Object? Function(T item) idOf;
  final Object? selectedId;
  final ValueChanged<Object?> onChanged;
  final Future<void> Function(String query) onSearch;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;
  final bool isRequired;
  final bool enabled;
  final String? disabledHint;

  const EmployeeLookupField({
    super.key,
    required this.label,
    required this.icon,
    required this.placeholder,
    required this.items,
    required this.displayText,
    required this.idOf,
    required this.selectedId,
    required this.onChanged,
    required this.onSearch,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
    this.isRequired = false,
    this.enabled = true,
    this.disabledHint,
  });

  @override
  State<EmployeeLookupField<T>> createState() => _EmployeeLookupFieldState<T>();
}

class _EmployeeLookupFieldState<T> extends State<EmployeeLookupField<T>> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _searched = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final text = _searchController.text.trim();
      // A pick empties the box; that only needs a search when the list was last
      // searched for something.
      if (text == _searched) return;
      _searched = text;
      widget.onSearch(text);
    });
  }

  @override
  Widget build(BuildContext context) {
    return EntityFilterDropdown<T>(
      label: widget.label,
      icon: widget.icon,
      isRequired: widget.isRequired,
      defaultValue: widget.placeholder,
      enabled: widget.enabled,
      disabledHint: widget.disabledHint,
      items: widget.items,
      displayText: widget.displayText,
      idOf: widget.idOf,
      selectedId: widget.selectedId,
      searchController: _searchController,
      hasMore: widget.hasMore,
      isLoadingMore: widget.isLoadingMore,
      onLoadMore: widget.onLoadMore,
      onChanged: (id) {
        widget.onChanged(id);
        _searchController.clear();
      },
    );
  }
}

/// A switch row for a yes / no field.
class EmployeeSwitchTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const EmployeeSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: textTheme.bodySmall),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: textTheme.labelMedium),
      value: value,
      onChanged: onChanged,
    );
  }
}

// ── Documents ───────────────────────────────────────────────────────────────

String _megabytes(int bytes) => '${bytes ~/ (1024 * 1024)}MB';

String _fileSize(int? bytes) {
  if (bytes == null) return 'Error reading size';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Lets the user pick one file and returns it when it is of an allowed type and
/// within [maxBytes]; an oversized file is rejected with a warning toast.
Future<PlatformFile?> pickEmployeeFile({
  required List<String> extensions,
  required int maxBytes,
}) async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: extensions,
  );
  if (file == null) return null;
  final size = await file.length();
  if (size == null) {
    CustomToast.showToast('Failed to get file size', type: ToastType.error);
    return null;
  }
  if (size > maxBytes) {
    CustomToast.showToast(
      '${file.name} exceeds the ${_megabytes(maxBytes)} limit and was not added',
      type: ToastType.warning,
    );
    return null;
  }
  return file;
}

/// A document (or photo) slot: what was picked, with the button that picks or
/// replaces it. The draft owns the file.
class EmployeeFileField extends StatefulWidget {
  final String label;
  final PlatformFile? value;
  final ValueChanged<PlatformFile?> onChanged;
  final List<String> extensions;
  final int maxBytes;
  final bool isRequired;

  /// The document already on file (Edit); it stays unless a new one is picked.
  final EmployeeDocument? existing;

  const EmployeeFileField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.extensions = employeeDocumentExtensions,
    this.maxBytes = employeeDocumentMaxBytes,
    this.isRequired = false,
    this.existing,
  });

  @override
  State<EmployeeFileField> createState() => _EmployeeFileFieldState();
}

class _EmployeeFileFieldState extends State<EmployeeFileField> {
  bool _opening = false;
  bool _openingExisting = false;

  Future<void> _openExisting() async {
    final document = widget.existing;
    if (document == null) return;
    setState(() => _openingExisting = true);
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: document.url,
        fileName: document.name,
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _openingExisting = false);
    }
  }

  Future<void> _pick() async {
    final file = await pickEmployeeFile(
      extensions: widget.extensions,
      maxBytes: widget.maxBytes,
    );
    if (file == null || !mounted) return;
    widget.onChanged(file);
  }

  Future<void> _open() async {
    final file = widget.value;
    if (file == null) return;
    setState(() => _opening = true);
    try {
      await context.read<DownloadManager>().openLocalFile(
        fileName: file.name,
        filePath: file.path,
        bytes: await file.readAsBytes(),
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final file = widget.value;
    final types = widget.extensions.map((e) => e.toUpperCase()).join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: widget.label,
            style: textTheme.bodySmall,
            children: [
              if (widget.isRequired)
                TextSpan(
                  text: ' *',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppTheme.dangerColor,
                  ),
                ),
            ],
          ),
        ),
        Text(
          '$types (Max ${_megabytes(widget.maxBytes)})',
          style: textTheme.labelMedium,
        ),
        const SizedBox(height: 8),
        if (file == null && widget.existing != null)
          EmployeeLeaveDocumentTile(
            fileName: widget.existing!.name,
            extension: widget.existing!.extension,
            subtitle: 'Replaced when you choose another file',
            trailingBadge: GenericChip(
              label: 'On file',
              color: AppStatusColors.base(StatusTone.neutral),
              fontSize: textTheme.labelMedium?.fontSize,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            ),
            networkImageUrl: widget.existing!.url,
            onView: _openExisting,
            isOpening: _openingExisting,
          ),
        if (file != null)
          EmployeeLeaveDocumentTile(
            fileName: file.name,
            extension: file.extension ?? '',
            subtitle: _fileSize(file.lengthSync()),
            trailingBadge: GenericChip(
              label: 'New',
              color: AppStatusColors.base(StatusTone.success),
              fontSize: textTheme.labelMedium?.fontSize,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            ),
            localImagePath: file.path,
            onView: _open,
            onRemove: () => widget.onChanged(null),
            isOpening: _opening,
          ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: _pick,
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(
            file != null
                ? 'Choose Another File'
                : widget.existing != null
                ? 'Replace File'
                : 'Choose File',
          ),
        ),
      ],
    );
  }
}

// ── Layout ──────────────────────────────────────────────────────────────────

/// A heading that sets one group of fields of a long step apart.
class EmployeeSectionHeading extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? caption;
  final Widget? trailing;

  const EmployeeSectionHeading({
    super.key,
    required this.title,
    required this.icon,
    this.caption,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          spacing: 8,
          children: [
            Icon(icon, size: 18, color: AppTheme.primaryColor),
            Expanded(
              child: Text(
                title,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (caption != null) Text(caption!, style: textTheme.labelLarge),
        const Divider(height: 8),
      ],
    );
  }
}

/// A tinted note inside a step.
class EmployeeNote extends StatelessWidget {
  final IconData icon;

  /// Defaults to the info tone.
  final Color? color;
  final String text;

  const EmployeeNote({
    super.key,
    required this.icon,
    required this.text,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.statusColors;
    final color = this.color ?? AppStatusColors.base(StatusTone.info);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: palette.tint(color),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Icon(icon, color: palette.readableGraphic(color), size: 20),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.labelLarge),
          ),
        ],
      ),
    );
  }
}

/// Two short fields side by side.
class EmployeeFieldPair extends StatelessWidget {
  final Widget first;
  final Widget second;

  const EmployeeFieldPair({
    super.key,
    required this.first,
    required this.second,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(child: first),
        Expanded(child: second),
      ],
    );
  }
}
