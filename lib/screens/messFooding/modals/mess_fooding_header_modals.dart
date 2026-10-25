import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/messFooding/mess_fooding_common_models.dart';
import '../../../models/messFooding/mess_fooding_header_models.dart';
import '../../../providers/messFoodingProviders/mess_fooding_header_form_provider.dart';
import '../../../repositories/messFoodingRepositories/mess_fooding_header_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

/// Create and edit form for a mess fooding header. It validates locally and
/// pops the request payload (`mess_fooding`, `pay_period`); the caller sends it
/// (`MessFoodingHeaderProvider.createHeader` /
/// `MessFoodingHeaderDetailsProvider.updateHeader`).
///
/// The company is the one the list (or the header) belongs to, shown read-only;
/// the mess foodings and pay periods are that company's, loaded by a provider
/// the form owns. Edit ([initial]) is only offered for a draft header.
class MessFoodingHeaderFormModal extends StatelessWidget {
  final MessFoodingCompanyModel company;
  final MessFoodingHeaderDetailModel? initial;

  const MessFoodingHeaderFormModal({
    super.key,
    required this.company,
    this.initial,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MessFoodingHeaderFormProvider(
        repository: context.read<MessFoodingHeaderRepository>(),
        companyId: company.id,
      ),
      child: _MessFoodingHeaderForm(company: company, initial: initial),
    );
  }
}

class _MessFoodingHeaderForm extends StatefulWidget {
  final MessFoodingCompanyModel company;
  final MessFoodingHeaderDetailModel? initial;

  const _MessFoodingHeaderForm({required this.company, required this.initial});

  @override
  State<_MessFoodingHeaderForm> createState() => _MessFoodingHeaderFormState();
}

class _MessFoodingHeaderFormState extends State<_MessFoodingHeaderForm> {
  final _companySearchController = TextEditingController();
  final _messFoodingSearchController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();

  Timer? _messFoodingDebounce;
  Timer? _payPeriodDebounce;

  int? _messFoodingId;
  int? _payPeriodId;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controllers.
    _messFoodingSearchController.addListener(() {
      _messFoodingDebounce?.cancel();
      _messFoodingDebounce = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        context.read<MessFoodingHeaderFormProvider>().searchMessFoodings(
          _messFoodingSearchController.text,
        );
      });
    });
    _payPeriodSearchController.addListener(() {
      _payPeriodDebounce?.cancel();
      _payPeriodDebounce = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        context.read<MessFoodingHeaderFormProvider>().searchPayPeriods(
          _payPeriodSearchController.text,
        );
      });
    });

    final header = widget.initial;
    if (header != null) {
      _messFoodingId = header.messFoodingId;
      _payPeriodId = header.payPeriod?.id;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MessFoodingHeaderFormProvider>().load();
    });
  }

  @override
  void dispose() {
    _companySearchController.dispose();
    _messFoodingSearchController.dispose();
    _payPeriodSearchController.dispose();
    _messFoodingDebounce?.cancel();
    _payPeriodDebounce?.cancel();
    super.dispose();
  }

  /// The loaded mess foodings plus the header's own when the page lacks it.
  List<MessFoodingOption> _messFoodingItems(List<MessFoodingOption> loaded) {
    final header = widget.initial;
    final id = header?.messFoodingId;
    if (header == null || id == null || loaded.any((m) => m.id == id)) {
      return loaded;
    }
    return [
      MessFoodingOption(
        id: id,
        companyName: header.companyName,
        locationName: header.locationName,
      ),
      ...loaded,
    ];
  }

  List<MessFoodingPayPeriodModel> _payPeriodItems(
    List<MessFoodingPayPeriodModel> loaded,
  ) {
    final own = widget.initial?.payPeriod;
    if (own == null || loaded.any((p) => p.id == own.id)) return loaded;
    return [own, ...loaded];
  }

  void _submit() {
    String? problem;
    if (_messFoodingId == null) {
      problem = 'Please select a mess fooding';
    } else if (_payPeriodId == null) {
      problem = 'Please select a pay period';
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'mess_fooding': _messFoodingId,
      'pay_period': _payPeriodId,
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingHeaderFormProvider>();
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;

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
              icon: _isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit
                  ? 'Edit Mess Fooding Header'
                  : 'Create Mess Fooding Header',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<MessFoodingCompanyModel>(
                    isRequired: true,
                    items: [widget.company],
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: widget.company.id,
                    searchController: _companySearchController,
                    filterLocally: true,
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<MessFoodingOption>(
                    isRequired: true,
                    label: 'Mess Fooding Setup',
                    icon: Icons.restaurant_rounded,
                    defaultValue: 'Select Setup',
                    items: _messFoodingItems(provider.messFoodings),
                    displayText: (m) => m.label,
                    idOf: (m) => m.id,
                    selectedId: _messFoodingId,
                    searchController: _messFoodingSearchController,
                    isLoading: loading,
                    hasMore: provider.messFoodingsHasMore,
                    isLoadingMore: provider.messFoodingsLoadingMore,
                    onLoadMore: provider.loadMoreMessFoodings,
                    onChanged: (id) {
                      setState(() => _messFoodingId = id as int?);
                      _messFoodingSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<MessFoodingPayPeriodModel>(
                    isRequired: true,
                    label: 'Pay Period',
                    icon: Icons.calendar_month_outlined,
                    defaultValue: 'Select Pay Period',
                    items: _payPeriodItems(provider.payPeriods),
                    displayText: (p) => p.periodName,
                    idOf: (p) => p.id,
                    selectedId: _payPeriodId,
                    searchController: _payPeriodSearchController,
                    isLoading: loading,
                    hasMore: provider.payPeriodsHasMore,
                    isLoadingMore: provider.payPeriodsLoadingMore,
                    onLoadMore: provider.loadMorePayPeriods,
                    onChanged: (id) {
                      setState(() => _payPeriodId = id as int?);
                      _payPeriodSearchController.clear();
                    },
                  ),
                  if (provider.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        provider.error!,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'A mess fooding has one header per pay period.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      _isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(_isEdit ? 'Update Header' : 'Create Header'),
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
