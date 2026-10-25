import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/messFooding/mess_fooding_common_models.dart';
import '../../../models/messFooding/mess_fooding_config_models.dart';
import '../../../providers/messFoodingProviders/mess_fooding_config_form_provider.dart';
import '../../../repositories/messFoodingRepositories/mess_fooding_config_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';

// ── Form (create) ─────────────────────────────────────────────────────────────

/// Create form for a mess fooding config. It validates locally and pops the
/// request payload (`company`, `location`); the caller sends it
/// (`MessFoodingConfigProvider.createConfig`).
///
/// The company is the one the list is open on, shown read-only; the locations
/// are that company's, loaded by a provider the form owns.
///
/// There is no edit form: the web's edit modal locks both fields, so it could
/// never change anything.
class MessFoodingConfigFormModal extends StatelessWidget {
  final MessFoodingCompanyModel company;

  const MessFoodingConfigFormModal({super.key, required this.company});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MessFoodingConfigFormProvider(
        repository: context.read<MessFoodingConfigRepository>(),
        companyId: company.id,
      ),
      child: _MessFoodingConfigForm(company: company),
    );
  }
}

class _MessFoodingConfigForm extends StatefulWidget {
  final MessFoodingCompanyModel company;

  const _MessFoodingConfigForm({required this.company});

  @override
  State<_MessFoodingConfigForm> createState() => _MessFoodingConfigFormState();
}

class _MessFoodingConfigFormState extends State<_MessFoodingConfigForm> {
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  Timer? _locationDebounce;

  int? _locationId;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controller.
    _locationSearchController.addListener(() {
      _locationDebounce?.cancel();
      _locationDebounce = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        context.read<MessFoodingConfigFormProvider>().searchLocations(
          _locationSearchController.text,
        );
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MessFoodingConfigFormProvider>().load();
    });
  }

  @override
  void dispose() {
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _locationDebounce?.cancel();
    super.dispose();
  }

  void _submit() {
    if (_locationId == null) {
      CustomToast.showToast(
        'Please select a location',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'company': widget.company.id,
      'location': _locationId,
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MessFoodingConfigFormProvider>();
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
              icon: Icons.add_circle_outline_rounded,
              title: 'Create Mess Fooding Config',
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

                  EntityFilterDropdown<MessFoodingLocationOption>(
                    isRequired: true,
                    label: 'Location',
                    icon: Icons.location_on_outlined,
                    defaultValue: 'Select Location',
                    items: provider.locations,
                    displayText: (l) => l.label,
                    idOf: (l) => l.id,
                    selectedId: _locationId,
                    searchController: _locationSearchController,
                    isLoading: loading,
                    hasMore: provider.locationsHasMore,
                    isLoadingMore: provider.locationsLoadingMore,
                    onLoadMore: provider.loadMoreLocations,
                    onChanged: (id) {
                      setState(() => _locationId = id as int?);
                      _locationSearchController.clear();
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
                    'A company can have one config per location.',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Create Mess Fooding Config'),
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

// ── Details (read-only) ───────────────────────────────────────────────────────

/// What the list row says about a config. Actions (delete, history) live on the
/// list card.
class MessFoodingConfigDetailsModal extends StatelessWidget {
  final MessFoodingConfigModel config;

  const MessFoodingConfigDetailsModal({super.key, required this.config});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.restaurant_rounded,
              title: 'Mess Fooding Config Details',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  InfoCardDetailed(
                    icon: Icons.info_outline_rounded,
                    color: AppTheme.secondaryColor,
                    title: 'Mess Fooding Information',
                    rows: [
                      InfoRow(
                        icon: Icons.apartment_rounded,
                        label: 'Company',
                        value: config.companyName.isEmpty
                            ? '—'
                            : config.companyName,
                      ),
                      InfoRow(
                        icon: Icons.location_on_outlined,
                        label: 'Location',
                        value: config.locationName.isEmpty
                            ? '—'
                            : config.locationName,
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
