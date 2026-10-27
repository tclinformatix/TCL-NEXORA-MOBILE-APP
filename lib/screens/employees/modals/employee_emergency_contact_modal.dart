import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/employee/add_employee_models.dart';
import '../../../models/employee/employee_details_models.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/add_employee_fields.dart';

/// What is wrong with an emergency contact being filed on its own, or null: the
/// serializer's rules. [ownNumbers] are the employee's own contact numbers and
/// [otherNumbers] those of their other emergency contacts.
String? employeeEmergencyContactProblem({
  required String name,
  required String relationship,
  required String number,
  required String address,
  Set<String> ownNumbers = const {},
  Set<String> otherNumbers = const {},
}) {
  final missing = <String>[
    if (name.trim().isEmpty) 'Name',
    if (relationship.isEmpty) 'Relationship',
    if (number.trim().isEmpty) 'Contact Number',
  ];
  if (missing.isNotEmpty) {
    return 'Please fill in required fields: ${missing.join(', ')}';
  }
  if (!isValidEmployeePhone(number)) {
    return 'Enter a valid phone number (6-20 digits, optional leading +)';
  }
  final normalized = normalizeEmployeePhone(number);
  if (ownNumbers.map(normalizeEmployeePhone).contains(normalized)) {
    return "The emergency contact cannot use the employee's own number";
  }
  if (otherNumbers.map(normalizeEmployeePhone).contains(normalized)) {
    return 'This number is already an emergency contact of the employee';
  }
  if (relationship == 'Others' && address.trim().isEmpty) {
    return "Address is required when the relationship is 'Others'";
  }
  return null;
}

/// The form of one emergency contact, for filing a new one ([contact] null) or
/// changing one. It checks what the serializer will, then hands the fields to
/// [onSave]; the sheet closes once that says the contact was saved.
class EmployeeEmergencyContactModal extends StatefulWidget {
  final EmployeeEmergencyContact? contact;
  final Map<String, String> relationships;
  final Set<String> ownNumbers;
  final Set<String> otherNumbers;
  final Future<bool> Function(Map<String, Object?> fields) onSave;

  const EmployeeEmergencyContactModal({
    super.key,
    required this.relationships,
    required this.onSave,
    this.contact,
    this.ownNumbers = const {},
    this.otherNumbers = const {},
  });

  @override
  State<EmployeeEmergencyContactModal> createState() =>
      _EmployeeEmergencyContactModalState();
}

class _EmployeeEmergencyContactModalState
    extends State<EmployeeEmergencyContactModal> {
  late String _name = widget.contact?.name ?? '';
  late String _relationship = widget.contact?.relationship ?? '';
  late String _number = widget.contact?.number ?? '';
  late String _address = widget.contact?.address ?? '';
  bool _saving = false;

  Future<void> _save() async {
    final problem = employeeEmergencyContactProblem(
      name: _name,
      relationship: _relationship,
      number: _number,
      address: _address,
      ownNumbers: widget.ownNumbers,
      otherNumbers: widget.otherNumbers,
    );
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    setState(() => _saving = true);
    final saved = await widget.onSave({
      'employee_emergency_contact_name': _name.trim(),
      'employee_emergency_contact_relationship': _relationship,
      'employee_emergency_contact_no': _number.trim(),
      'employee_emergency_contact_address': _address.trim().isEmpty
          ? null
          : _address.trim(),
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
    final adding = widget.contact == null;
    final needsAddress = _relationship == 'Others';
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.emergency_rounded,
              title: adding
                  ? 'Add Emergency Contact'
                  : 'Edit Emergency Contact',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 16,
                    children: [
                      EmployeeTextField(
                        label: 'Name',
                        isRequired: true,
                        value: _name,
                        onChanged: (value) => _name = value,
                      ),
                      EmployeeChoiceField(
                        label: 'Relationship',
                        icon: Icons.family_restroom_rounded,
                        placeholder: 'Select Relationship',
                        isRequired: true,
                        options: widget.relationships,
                        value: _relationship.isEmpty ? null : _relationship,
                        onChanged: (value) =>
                            setState(() => _relationship = value ?? ''),
                      ),
                      EmployeeTextField(
                        label: 'Contact Number',
                        isRequired: true,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9+\-\s()]'),
                          ),
                          LengthLimitingTextInputFormatter(25),
                        ],
                        value: _number,
                        onChanged: (value) => _number = value,
                      ),
                      EmployeeTextField(
                        label: needsAddress ? 'Address' : 'Address (optional)',
                        isRequired: needsAddress,
                        minLines: 2,
                        maxLines: 3,
                        value: _address,
                        onChanged: (value) => _address = value,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(adding ? 'Add Contact' : 'Save Changes'),
                      ),
                    ],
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
