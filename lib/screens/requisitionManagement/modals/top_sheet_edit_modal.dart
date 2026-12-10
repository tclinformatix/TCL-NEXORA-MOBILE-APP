import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/summarizer_models.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/requisition_widgets.dart';

/// Rewrites a project's summary by hand.
class TopSheetEditModal extends StatefulWidget {
  final TopSheetRow row;

  /// Saves, answering whether it worked.
  final Future<bool> Function(Map<String, dynamic> data) onSave;

  const TopSheetEditModal({super.key, required this.row, required this.onSave});

  @override
  State<TopSheetEditModal> createState() => _TopSheetEditModalState();
}

class _TopSheetEditModalState extends State<TopSheetEditModal> {
  late final TextEditingController _particulars;
  late final TextEditingController _remarks;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _particulars = TextEditingController(text: widget.row.particulars ?? '');
    _remarks = TextEditingController(text: widget.row.remarks ?? '');
  }

  @override
  void dispose() {
    _particulars.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    final saved = await widget.onSave({
      'particulars': _particulars.text.trim(),
      'remarks': _remarks.text.trim(),
    });
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RequisitionSheetFrame(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.edit_rounded,
          title: 'Edit Summary',
          onClose: () => Navigator.pop(context),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          sliver: SliverList.list(
            children: [
              Text(widget.row.projectName, style: theme.cardTitle),
              const SizedBox(height: 16),
              CustomTextFormField(
                controller: _particulars,
                label: 'Particulars',
                hint: 'What the project asked for',
                minLines: 6,
                maxLines: 12,
              ),
              const SizedBox(height: 6),
              Text(
                'Once rewritten by hand, generating leaves these particulars '
                'as they are. Regenerate this summary to replace them.',
                style: theme.cardDetail,
              ),
              const SizedBox(height: 12),
              CustomTextFormField(
                controller: _remarks,
                label: 'Remarks',
                hint: 'Optional note',
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _saving ? null : _submit,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Saving...' : 'Save Changes'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
