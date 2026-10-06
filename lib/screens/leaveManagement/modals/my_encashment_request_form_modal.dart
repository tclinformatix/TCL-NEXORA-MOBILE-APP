import 'package:material_ui/material_ui.dart';

import '../../../models/leaveManagement/my_encashment_request_models.dart';
import '../../../utils/api_exception.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/encashment_request_form_widgets.dart';
import '../utils/my_leave_balance_widgets.dart';

/// What the form hands back: the caller does the create / update API call.
class MyEncashmentFormResult {
  final int numberOfDays;
  final String employeeComments;

  const MyEncashmentFormResult({
    required this.numberOfDays,
    required this.employeeComments,
  });
}

/// Create / edit form for a leave-encashment request.
///
/// Shows the policy and balance the request is validated against, the number of
/// days (capped at the max encashable), a live payout estimate and optional
/// remarks. Creating only produces a Draft — submitting for approval is a
/// separate action on the details page.
///
/// The summary is always fetched fresh through [loadEncashable] (the modal shows
/// a spinner / retry while it loads): the list screen's own summary follows its
/// year filter, and editing has to pass the request's id so the backend doesn't
/// count it against itself.
class MyEncashmentRequestFormModal extends StatefulWidget {
  final Future<MyEncashableModel> Function() loadEncashable;
  final MyEncashmentDetailModel? initialDetails;

  const MyEncashmentRequestFormModal.create({
    super.key,
    required this.loadEncashable,
  }) : initialDetails = null;

  const MyEncashmentRequestFormModal.edit({
    super.key,
    required this.loadEncashable,
    required MyEncashmentDetailModel this.initialDetails,
  });

  bool get isEdit => initialDetails != null;

  @override
  State<MyEncashmentRequestFormModal> createState() =>
      _MyEncashmentRequestFormModalState();
}

class _MyEncashmentRequestFormModalState
    extends State<MyEncashmentRequestFormModal> {
  final _daysController = TextEditingController();
  final _commentsController = TextEditingController();

  MyEncashableModel? _encashable;
  bool _isLoading = true;
  String? _loadError;

  /// Validation is hidden until the user has typed or tried to submit, so an
  /// untouched empty field doesn't open on an error.
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    final details = widget.initialDetails;
    if (details != null) {
      _daysController.text = formatLeaveDays(details.numberOfDaysRequested);
      _commentsController.text = details.employeeComments ?? '';
    }
    _load();
  }

  @override
  void dispose() {
    _daysController.dispose();
    _commentsController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final result = await widget.loadEncashable();
      if (!mounted) return;
      setState(() {
        _encashable = result;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.message ?? 'Failed to load encashment summary';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError =
            'Network error. Please check your connection and try again.';
      });
    }
  }

  void _submit(MyEncashableModel encashable) {
    setState(() => _showErrors = true);
    final error = encashmentDaysError(_daysController.text, encashable);
    if (error != null) {
      CustomToast.showToast(error, type: ToastType.warning);
      return;
    }
    Navigator.pop(
      context,
      MyEncashmentFormResult(
        numberOfDays: int.parse(_daysController.text.trim()),
        employeeComments: _commentsController.text.trim(),
      ),
    );
  }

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
              icon: widget.isEdit
                  ? Icons.edit_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Leave Encashment'
                  : 'Request Leave Encashment',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _buildBody()),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody() {
    final encashable = _encashable;
    if (_isLoading || _loadError != null || encashable == null) {
      return [
        EncashmentSummaryLoadView(
          isLoading: _isLoading,
          error: _loadError,
          onRetry: _load,
        ),
      ];
    }
    return [
      EncashmentRequestFormFields(
        encashable: encashable,
        daysController: _daysController,
        commentsController: _commentsController,
        isEdit: widget.isEdit,
        showErrors: _showErrors,
        onDaysChanged: (_) => setState(() => _showErrors = true),
        onCancel: () => Navigator.pop(context),
        onSubmit: () => _submit(encashable),
      ),
    ];
  }
}
