import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/businessCompany/company_models.dart';
import '../../../providers/businessCompanyProviders/company_form_provider.dart';
import '../../../repositories/businessCompanyRepositories/company_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/geo_data.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/country_city_fields.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../utils/company_group_utils.dart';
import '../../../utils/decode_size.dart';

/// Create and edit form for a company. It validates locally and pops a
/// [CompanyFormData]; the caller sends it (`createCompany` / `updateCompany`).
///
/// The sheet owns a [CompanyFormProvider] (read from the app-wide
/// [CompanyRepository]) that loads the company types, statuses and the first
/// pages of groups and industries in one call, so the same form opens from the
/// list screen and from a route-scoped details page.
///
/// Four tabs, as the web's: General (and legal), Contact (and location),
/// Statements, Brand Assets. Every tab page is kept alive, so what a tab holds
/// (a picked city, a typed search) survives leaving it. The submit button is
/// below the tabs, so it is reachable from each; a validation failure switches
/// to the tab it is in.
///
/// **Country and city** are [CountryCityFields] — the same fields the company
/// group form uses. The company group is one server-searched pick; industries
/// are many.
///
/// Edit seeds itself from [initial], the full details record.
class CompanyFormModal extends StatelessWidget {
  final CompanyDetailModel? initial;

  /// Defaults to [GeoData.instance]; hosts hand over their provider's.
  final GeoData? geo;

  /// Opens the image picker for an asset; tests replace it.
  final Future<PlatformFile?> Function(CompanyAsset asset)? pickImage;

  const CompanyFormModal({super.key, this.initial, this.geo, this.pickImage});

  bool get isEdit => initial != null;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          CompanyFormProvider(repository: context.read<CompanyRepository>()),
      child: _CompanyFormView(initial: initial, geo: geo, pickImage: pickImage),
    );
  }
}

class _CompanyFormView extends StatefulWidget {
  final CompanyDetailModel? initial;
  final GeoData? geo;
  final Future<PlatformFile?> Function(CompanyAsset asset)? pickImage;

  const _CompanyFormView({
    required this.initial,
    required this.geo,
    required this.pickImage,
  });

  bool get isEdit => initial != null;

  @override
  State<_CompanyFormView> createState() => _CompanyFormViewState();
}

class _CompanyFormViewState extends State<_CompanyFormView>
    with SingleTickerProviderStateMixin {
  // `Company` column limits (business_company/models.py).
  static const int _nameMax = 255;
  static const int _shortNameMax = 50;
  static const int _prefixMax = 10;
  static const int _registrationMax = 100;
  static const int _addressMax = 255;
  static const int _stateMax = 100;
  static const int _postalMax = 20;
  static const int _taglineMax = 255;

  /// `website` is a `URLField` (default 200) and `email` an `EmailField` (254).
  static const int _websiteMax = 200;
  static const int _emailMax = 254;

  static const Duration _searchDelay = Duration(milliseconds: 400);

  // The tabs, by index (a validation failure switches to the one it is in).
  static const int _tabGeneral = 0;
  static const int _tabContact = 1;

  late final TabController _tabs = TabController(length: 4, vsync: this);

  final _name = TextEditingController();
  final _legalName = TextEditingController();
  final _tradingName = TextEditingController();
  final _shortName = TextEditingController();
  final _prefix = TextEditingController();
  final _registration = TextEditingController();
  final _taxId = TextEditingController();
  final _founded = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _website = TextEditingController();
  final _address1 = TextEditingController();
  final _address2 = TextEditingController();
  final _state = TextEditingController();
  final _postal = TextEditingController();
  final _tagline = TextEditingController();
  final _description = TextEditingController();
  final _mission = TextEditingController();
  final _vision = TextEditingController();

  // Each searchable dropdown gets its own controller, owned by this State (see
  // `EntityFilterDropdown`): the pick is remembered against it.
  final _typeSearch = TextEditingController();
  final _statusSearch = TextEditingController();
  final _groupSearch = TextEditingController();
  final _industrySearch = TextEditingController();

  Timer? _groupDebounce;
  Timer? _industryDebounce;
  String _lastGroupQuery = '';
  String _lastIndustryQuery = '';

  String? _companyType;
  String _status = 'ACTIVE';
  int? _groupId;

  /// The edited company's own group, so the picker can show it even when it is
  /// not on the page of groups that was loaded.
  CompanyGroupOption? _currentGroup;
  bool _isParent = false;
  DateTime? _foundedDate;
  List<CompanyIndustryOption> _industries = const [];

  /// The country code and city [CountryCityFields] last reported (the stored
  /// ones until the user changes them).
  String _country = '';
  String _city = '';

  final Map<CompanyAsset, PlatformFile> _pickedFiles = {};
  final Map<CompanyAsset, Uint8List> _pickedBytes = {};

  @override
  void initState() {
    super.initState();
    final company = widget.initial;
    if (company != null) {
      _name.text = company.name;
      _legalName.text = company.legalName;
      _tradingName.text = company.tradingName;
      _shortName.text = company.shortName;
      _prefix.text = company.employeeIdPrefix;
      _registration.text = company.registrationNumber;
      _taxId.text = company.taxId;
      _email.text = company.email;
      _phone.text = company.phone;
      _website.text = company.website;
      _address1.text = company.addressLine1;
      _address2.text = company.addressLine2;
      _state.text = company.stateProvince;
      _postal.text = company.postalCode;
      _tagline.text = company.tagLine;
      _description.text = company.description;
      _mission.text = company.missionStatement;
      _vision.text = company.visionStatement;

      _companyType = company.companyType.isEmpty ? null : company.companyType;
      _status = company.status.isEmpty ? 'ACTIVE' : company.status;
      _isParent = company.isParentCompany;
      _foundedDate = company.foundedDate;
      _founded.text = _dateText(company.foundedDate);
      _industries = company.industries;
      _country = GeoData.normalizeCode(company.country);
      _city = company.city;

      final groupId = company.companyGroupId;
      if (groupId != null) {
        _groupId = groupId;
        _currentGroup = CompanyGroupOption(
          id: groupId,
          name: company.companyGroupName.isEmpty
              ? 'Group #$groupId'
              : company.companyGroupName,
        );
      }
    }

    _groupSearch.addListener(_onGroupSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CompanyFormProvider>().load();
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _groupDebounce?.cancel();
    _industryDebounce?.cancel();
    _groupSearch.removeListener(_onGroupSearchChanged);
    for (final controller in [
      _name,
      _legalName,
      _tradingName,
      _shortName,
      _prefix,
      _registration,
      _taxId,
      _founded,
      _email,
      _phone,
      _website,
      _address1,
      _address2,
      _state,
      _postal,
      _tagline,
      _description,
      _mission,
      _vision,
      _typeSearch,
      _statusSearch,
      _groupSearch,
      _industrySearch,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _dateText(DateTime? date) =>
      date == null ? '' : formatCompanyGroupDate(date);

  // ── Server-searched pickers ───────────────────────────────────────────────

  /// The dropdown has no search callback, so the controller is listened to. The
  /// host clearing it after a pick fires this too; an unchanged query is
  /// skipped so a pick does not re-request the same page.
  void _onGroupSearchChanged() {
    _groupDebounce?.cancel();
    _groupDebounce = Timer(_searchDelay, () {
      if (!mounted) return;
      final query = _groupSearch.text.trim();
      if (query == _lastGroupQuery) return;
      _lastGroupQuery = query;
      context.read<CompanyFormProvider>().searchGroups(query);
    });
  }

  void _onIndustrySearchChanged(String value) {
    _industryDebounce?.cancel();
    _industryDebounce = Timer(_searchDelay, () {
      if (!mounted) return;
      final query = value.trim();
      if (query == _lastIndustryQuery) return;
      _lastIndustryQuery = query;
      context.read<CompanyFormProvider>().searchIndustries(query);
    });
  }

  // ── Date ──────────────────────────────────────────────────────────────────

  Future<void> _pickFoundedDate() async {
    final now = DateTime.now();
    final initial = _foundedDate ?? DateTime(now.year, now.month, now.day);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1800),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    _setFoundedDate(DateTime(picked.year, picked.month, picked.day));
  }

  void _setFoundedDate(DateTime? date) {
    setState(() {
      _foundedDate = date;
      _founded.text = _dateText(date);
    });
  }

  // ── Images ────────────────────────────────────────────────────────────────

  Future<PlatformFile?> _defaultPickImage(CompanyAsset asset) {
    return FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: asset.allowedExtensions,
    );
  }

  Future<void> _pickAsset(CompanyAsset asset) async {
    final file = await (widget.pickImage ?? _defaultPickImage)(asset);
    if (file == null) return;
    Uint8List? bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      bytes = null;
    }
    if (!mounted) return;
    setState(() {
      _pickedFiles[asset] = file;
      if (bytes != null) {
        _pickedBytes[asset] = bytes;
      } else {
        _pickedBytes.remove(asset);
      }
    });
  }

  void _clearPickedAsset(CompanyAsset asset) {
    setState(() {
      _pickedFiles.remove(asset);
      _pickedBytes.remove(asset);
    });
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// Warns, and brings the tab holding the problem to the front.
  void _warn(String message, {required int tab}) {
    if (_tabs.index != tab) _tabs.animateTo(tab);
    CustomToast.showToast(message, type: ToastType.warning);
  }

  void _submit() {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final website = _website.text.trim();

    if (name.isEmpty) {
      _warn('Please enter a company name', tab: _tabGeneral);
      return;
    }
    if (_companyType == null) {
      _warn('Please select a company type', tab: _tabGeneral);
      return;
    }
    if (email.isNotEmpty && !_emailPattern.hasMatch(email)) {
      _warn('Please enter a valid email address', tab: _tabContact);
      return;
    }
    if (!isValidWebsite(website)) {
      _warn('Please enter a valid website URL', tab: _tabContact);
      return;
    }
    // Mirrors the serializer, so the user hears it here, not as a 400.
    if (_isParent && _groupId == null) {
      _warn(
        'A parent company must belong to a company group',
        tab: _tabGeneral,
      );
      return;
    }
    // A multipart update without industries means "leave them", and an empty
    // value is refused, so the last industry can never be removed.
    final hadIndustries = widget.initial?.industries.isNotEmpty ?? false;
    if (hadIndustries && _industries.isEmpty) {
      _warn(
        'A company that has industries must keep at least one: '
        'the server cannot remove them all',
        tab: _tabGeneral,
      );
      return;
    }

    Navigator.pop(
      context,
      CompanyFormData(
        name: name,
        legalName: _legalName.text.trim(),
        tradingName: _tradingName.text.trim(),
        shortName: _shortName.text.trim(),
        employeeIdPrefix: _prefix.text.trim(),
        companyType: _companyType!,
        registrationNumber: _registration.text.trim(),
        taxId: _taxId.text.trim(),
        companyGroupId: _groupId,
        isParentCompany: _isParent,
        status: _status,
        foundedDate: _foundedDate,
        industryIds: [for (final industry in _industries) industry.id],
        email: email,
        phone: _phone.text.trim(),
        website: normalizeWebsite(website),
        addressLine1: _address1.text.trim(),
        addressLine2: _address2.text.trim(),
        country: _country,
        city: _city,
        stateProvince: _state.text.trim(),
        postalCode: _postal.text.trim(),
        tagLine: _tagline.text.trim(),
        description: _description.text.trim(),
        missionStatement: _mission.text.trim(),
        visionStatement: _vision.text.trim(),
        files: Map.unmodifiable(_pickedFiles),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  static const Widget _gap = SizedBox(height: 16);

  /// The sheet's side margin, applied to the header, the tab bar, the error row,
  /// each tab page and the button separately.
  static const EdgeInsets _sidePadding = EdgeInsets.symmetric(horizontal: 16);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyFormProvider>();

    return SafeArea(
      child: Padding(
        // No side padding here: the header, tab bar, error row and button each
        // carry their own, and so does each tab page. A shared outer padding
        // would leave a tab page clipped flush against its neighbour while the
        // tabs slide.
        padding: EdgeInsets.only(
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: Column(
          children: [
            // `ModalHeaderSliverAppBar` is a sliver; this gives it its own
            // one-toolbar-high scroll view so it can sit above the tabs.
            Padding(
              padding: _sidePadding,
              child: SizedBox(
                height: kToolbarHeight,
                child: CustomScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  slivers: [
                    ModalHeaderSliverAppBar(
                      icon: widget.isEdit
                          ? Icons.edit_note_rounded
                          : Icons.add_circle_outline_rounded,
                      title: widget.isEdit ? 'Edit Company' : 'Create Company',
                      onClose: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: _sidePadding,
              child: TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(title: 'General', icon: Icons.info_outline_rounded),
                  TabHeader(
                    title: 'Contact',
                    icon: Icons.contact_mail_outlined,
                  ),
                  TabHeader(title: 'Statements', icon: Icons.notes_rounded),
                  TabHeader(
                    title: 'Brand Assets',
                    icon: Icons.collections_outlined,
                  ),
                ],
              ),
            ),
            if (provider.status == DataUiStatus.error)
              Padding(
                padding: _sidePadding.copyWith(top: 12),
                child: _optionsError(provider),
              ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _TabPage(children: _generalTab(provider)),
                  _TabPage(children: _contactTab()),
                  _TabPage(children: _statementsTab()),
                  _TabPage(children: [_buildAssets()]),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: _sidePadding,
              child: ElevatedButton.icon(
                onPressed: _submit,
                icon: Icon(
                  widget.isEdit
                      ? Icons.check_circle_outline_rounded
                      : Icons.save_rounded,
                ),
                label: Text(
                  widget.isEdit ? 'Update Company' : 'Create Company',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  List<Widget> _generalTab(CompanyFormProvider provider) => [
    CustomTextFormField(
      isRequired: true,
      controller: _name,
      label: 'Company Name',
      hint: 'e.g. Tanvir Constructions Limited',
      inputFormatters: [LengthLimitingTextInputFormatter(_nameMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _legalName,
      label: 'Legal Name',
      hint: 'Official registered entity name',
      inputFormatters: [LengthLimitingTextInputFormatter(_nameMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _tradingName,
      label: 'Trading Name',
      hint: 'Doing business as',
      inputFormatters: [LengthLimitingTextInputFormatter(_nameMax)],
    ),
    _gap,
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          child: CustomTextFormField(
            controller: _shortName,
            label: 'Short Name',
            hint: 'e.g. TCL',
            inputFormatters: [LengthLimitingTextInputFormatter(_shortNameMax)],
          ),
        ),
        Expanded(
          child: CustomTextFormField(
            controller: _prefix,
            label: 'Employee ID Prefix',
            hint: 'e.g. TCL-',
            inputFormatters: [LengthLimitingTextInputFormatter(_prefixMax)],
          ),
        ),
      ],
    ),
    _gap,
    _typeField(provider),
    _gap,
    _statusField(provider),
    _gap,
    _groupField(provider),
    _gap,
    SwitchListTile.adaptive(
      dense: true,
      key: const ValueKey('company-is-parent'),
      contentPadding: EdgeInsets.zero,
      value: _isParent,
      onChanged: (value) => setState(() => _isParent = value),
      title: Text(
        'Is Parent / Holding Company',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'The parent company of its group. It needs a company '
        'group.',
        style: Theme.of(context).textTheme.labelLarge,
      ),
    ),
    _gap,
    CustomTextFormField(
      controller: _registration,
      label: 'Registration Number',
      hint: 'Company registration no.',
      inputFormatters: [LengthLimitingTextInputFormatter(_registrationMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _taxId,
      label: 'Tax ID / TIN / BIN',
      hint: 'Tax identification number',
      inputFormatters: [LengthLimitingTextInputFormatter(_registrationMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _founded,
      label: 'Founded Date',
      hint: 'Select date',
      isReadOnly: true,
      onTap: _pickFoundedDate,
      suffixIcon: _foundedDate != null
          ? IconButton(
              tooltip: 'Clear date',
              onPressed: () => _setFoundedDate(null),
              icon: const Icon(Icons.close_rounded, size: 18),
            )
          : const Icon(Icons.calendar_today_outlined, size: 18),
    ),
    _gap,
    _industriesField(provider),
  ];

  List<Widget> _contactTab() => [
    CustomTextFormField(
      controller: _email,
      label: 'Email Address',
      hint: 'info@example.com',
      textInputType: TextInputType.emailAddress,
      inputFormatters: [LengthLimitingTextInputFormatter(_emailMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _phone,
      label: 'Phone Number',
      hint: '+880 9638-993333',
      textInputType: TextInputType.phone,
    ),
    _gap,
    CustomTextFormField(
      controller: _website,
      label: 'Official Website',
      hint: 'https://example.com',
      textInputType: TextInputType.url,
      inputFormatters: [LengthLimitingTextInputFormatter(_websiteMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _address1,
      label: 'Address Line 1',
      hint: 'Street address, building, floor',
      inputFormatters: [LengthLimitingTextInputFormatter(_addressMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _address2,
      label: 'Address Line 2',
      hint: 'Suite, unit, area (optional)',
      inputFormatters: [LengthLimitingTextInputFormatter(_addressMax)],
    ),
    _gap,
    CountryCityFields(
      geo: widget.geo,
      initialCountry: _country,
      initialCity: _city,
      onChanged: (country, city) {
        _country = country;
        _city = city;
      },
    ),
    _gap,
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          flex: 3,
          child: CustomTextFormField(
            controller: _state,
            label: 'State / Province',
            hint: 'e.g. Dhaka',
            inputFormatters: [LengthLimitingTextInputFormatter(_stateMax)],
          ),
        ),
        Expanded(
          flex: 2,
          child: CustomTextFormField(
            controller: _postal,
            label: 'Postal Code',
            hint: 'e.g. 1205',
            inputFormatters: [LengthLimitingTextInputFormatter(_postalMax)],
          ),
        ),
      ],
    ),
  ];

  List<Widget> _statementsTab() => [
    CustomTextFormField(
      controller: _tagline,
      label: 'Tagline',
      hint: "e.g. Building Tomorrow's Infrastructure",
      inputFormatters: [LengthLimitingTextInputFormatter(_taglineMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _description,
      label: 'Company Description',
      hint: 'Overview of the company background and operations',
      minLines: 3,
      maxLines: 8,
    ),
    _gap,
    CustomTextFormField(
      controller: _mission,
      label: 'Mission Statement',
      hint: 'Our core purpose and mission',
      minLines: 2,
      maxLines: 6,
    ),
    _gap,
    CustomTextFormField(
      controller: _vision,
      label: 'Vision Statement',
      hint: 'Our long-term aspirations and vision',
      minLines: 2,
      maxLines: 6,
    ),
  ];

  Widget _optionsError(CompanyFormProvider provider) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              provider.error ?? 'The form options could not be loaded.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.dangerColor,
              ),
            ),
          ),
          TextButton(
            onPressed: provider.load,
            child: Text(
              'Retry',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Pickers ───────────────────────────────────────────────────────────────

  /// [options] plus the stored choice when the list lacks it, so an existing
  /// value always resolves.
  List<CompanyChoice> _withStored(
    List<CompanyChoice> options,
    String? stored,
    String storedLabel,
  ) {
    if (stored == null || options.any((o) => o.value == stored)) return options;
    return [CompanyChoice(stored, storedLabel), ...options];
  }

  Widget _typeField(CompanyFormProvider provider) {
    final initial = widget.initial;
    return EntityFilterDropdown<CompanyChoice>(
      label: 'Company Type',
      icon: Icons.business_center_outlined,
      isRequired: true,
      defaultValue: provider.status == DataUiStatus.loading
          ? 'Loading...'
          : 'Select Company Type',
      items: _withStored(
        provider.companyTypes,
        _companyType,
        initial?.typeLabel ?? _companyType ?? '',
      ),
      displayText: (c) => c.label,
      idOf: (c) => c.value,
      selectedId: _companyType,
      searchController: _typeSearch,
      filterLocally: true,
      isLoading: provider.status == DataUiStatus.loading,
      onChanged: (value) {
        setState(() => _companyType = value as String?);
        _typeSearch.clear();
      },
    );
  }

  Widget _statusField(CompanyFormProvider provider) {
    final initial = widget.initial;
    return EntityFilterDropdown<CompanyChoice>(
      label: 'Status',
      icon: Icons.flag_outlined,
      isRequired: true,
      defaultValue: 'Select Status',
      items: _withStored(
        provider.statuses,
        _status,
        initial?.statusLabel ?? _status,
      ),
      displayText: (c) => c.label,
      idOf: (c) => c.value,
      selectedId: _status,
      searchController: _statusSearch,
      filterLocally: true,
      isLoading: provider.status == DataUiStatus.loading,
      onChanged: (value) {
        // Status always has a value (the model defaults to Active).
        if (value != null) setState(() => _status = value as String);
        _statusSearch.clear();
      },
    );
  }

  Widget _groupField(CompanyFormProvider provider) {
    final current = _currentGroup;
    final loaded = provider.groups;
    final items = current != null && !loaded.any((g) => g.id == current.id)
        ? [current, ...loaded]
        : loaded;

    return EntityFilterDropdown<CompanyGroupOption>(
      label: 'Company Group',
      icon: Icons.account_tree_outlined,
      defaultValue: 'Select Company Group (optional)',
      items: items,
      displayText: (g) => g.name,
      idOf: (g) => g.id,
      selectedId: _groupId,
      searchController: _groupSearch,
      isLoading: provider.status == DataUiStatus.loading,
      hasMore: provider.groupsHasMore,
      isLoadingMore: provider.groupsLoadingMore,
      onLoadMore: provider.loadMoreGroups,
      onChanged: (value) {
        setState(() {
          _groupId = value as int?;
          // A pick comes from `items`; once another group is chosen (or the
          // field is cleared) the stored one is no longer needed.
          _currentGroup = items.where((g) => g.id == _groupId).firstOrNull;
        });
        _groupSearch.clear();
      },
    );
  }

  Widget _industriesField(CompanyFormProvider provider) {
    return MultiSelectSearchableDropdown<CompanyIndustryOption>(
      label: 'Industries',
      icon: Icons.category_outlined,
      hint: 'Select industries…',
      searchHint: 'Search industries…',
      isLoading: provider.status == DataUiStatus.loading,
      options: provider.industries,
      selectedItems: _industries,
      idOf: (industry) => industry.id,
      chipLabel: (industry) => industry.name,
      searchController: _industrySearch,
      onSearchChanged: _onIndustrySearchChanged,
      hasMore: provider.industriesHasMore,
      isLoadingMore: provider.industriesLoadingMore,
      onLoadMore: provider.loadMoreIndustries,
      optionBuilder: (context, industry, _) =>
          Text(industry.name, style: Theme.of(context).textTheme.bodySmall),
      onChanged: (value) => setState(() => _industries = value),
    );
  }

  // ── Images ────────────────────────────────────────────────────────────────

  Widget _buildAssets() {
    final theme = Theme.of(context);
    const assets = CompanyAsset.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.isEdit
              ? 'Choose a new image to replace a stored one. An image you '
                    'leave alone is kept.'
              : 'Optional. PNG, JPG or WebP (a favicon may also be .ico).',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < assets.length; i += 2) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              for (final asset in assets.skip(i).take(2))
                Expanded(
                  child: _AssetTile(
                    asset: asset,
                    storedUrl: widget.initial?.assetUrl(asset),
                    pickedBytes: _pickedBytes[asset],
                    pickedName: _pickedFiles[asset]?.name,
                    onPick: () => _pickAsset(asset),
                    onClearPicked: () => _clearPickedAsset(asset),
                  ),
                ),
              if (assets.skip(i).take(2).length == 1)
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// One tab's page: a scrolling list that stays alive while another tab is in
/// front, so its fields keep their state (the country / city pickers above all,
/// which would otherwise be rebuilt from scratch when the tab is re-entered).
class _TabPage extends StatefulWidget {
  final List<Widget> children;

  const _TabPage({required this.children});

  @override
  State<_TabPage> createState() => _TabPageState();
}

class _TabPageState extends State<_TabPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: widget.children,
    );
  }
}

/// One image slot of the form: the newly picked image if any, else the stored
/// one, else a placeholder. Tapping picks (or replaces); the close button drops
/// a newly picked image again.
class _AssetTile extends StatelessWidget {
  final CompanyAsset asset;
  final String? storedUrl;
  final Uint8List? pickedBytes;
  final String? pickedName;
  final VoidCallback onPick;
  final VoidCallback onClearPicked;

  const _AssetTile({
    required this.asset,
    required this.storedUrl,
    required this.pickedBytes,
    required this.pickedName,
    required this.onPick,
    required this.onClearPicked,
  });

  bool get _hasPicked => pickedName != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stored = storedUrl;

    final Widget preview;
    if (pickedBytes != null) {
      preview = Image.memory(
        pickedBytes!,
        cacheHeight: DecodeSize.of(context, 80),
        fit: BoxFit.contain,
      );
    } else if (_hasPicked) {
      // Picked, but the bytes could not be read for a preview.
      preview = const Icon(Icons.image_rounded, size: 32);
    } else if (stored != null) {
      preview = CachedNetworkImage(
        imageUrl: stored,
        memCacheHeight: DecodeSize.of(context, 80),
        fit: BoxFit.contain,
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => const Icon(Icons.broken_image_outlined),
      );
    } else {
      preview = Icon(
        Icons.add_photo_alternate_outlined,
        size: 32,
        color: theme.textTheme.labelLarge?.color,
      );
    }

    final status = _hasPicked
        ? pickedName!
        : stored != null
        ? 'Tap to replace'
        : 'Tap to upload';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          asset.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          asset.dimensions,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 6),
        InkWell(
          key: ValueKey('company-asset-${asset.field}'),
          onTap: onPick,
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              Container(
                height: 96,
                padding: const EdgeInsets.all(8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _hasPicked
                        ? AppTheme.primaryColor
                        : theme.dividerColor,
                  ),
                ),
                child: preview,
              ),
              if (_hasPicked)
                Positioned(
                  top: 2,
                  right: 2,
                  child: IconButton(
                    key: ValueKey('company-asset-clear-${asset.field}'),
                    tooltip: 'Remove ${asset.title}',
                    visualDensity: VisualDensity.compact,
                    onPressed: onClearPicked,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          status,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium,
        ),
      ],
    );
  }
}
