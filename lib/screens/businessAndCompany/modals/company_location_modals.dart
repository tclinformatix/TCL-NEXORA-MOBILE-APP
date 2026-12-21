import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/businessCompany/company_location_models.dart';
import '../../../utils/geo_data.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/country_city_fields.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../utils/company_group_utils.dart';
import '../utils/company_location_utils.dart';

/// Create and edit form for a company location. It validates locally and pops a
/// [CompanyLocationFormData]; the caller sends it (`createLocation` /
/// `updateLocation`).
///
/// Two tabs, as the web's: General (company, name, type, ID prefix, opening
/// date, status) and Address & Contact. Every tab page is kept alive, so what a
/// tab holds (a picked city, typed text) survives leaving it. The submit button
/// is below the tabs, so it is reachable from both; a validation failure
/// switches to the tab it is in.
///
/// **Country and city** are [CountryCityFields] — the same fields the company
/// and company group forms use.
///
/// The hosts hand over the options they loaded ([companies], [locationTypes]).
/// Edit seeds itself from [initial], the full details record, and keeps that
/// record's own company and type selectable even when the options lack them
/// (they failed to load, or the user may no longer see that company).
class CompanyLocationFormModal extends StatefulWidget {
  final CompanyLocationDetailModel? initial;
  final List<CompanyLocationCompany> companies;
  final List<CompanyLocationChoice> locationTypes;

  /// The company a new location starts in (the list's selected one).
  final int? preselectedCompanyId;

  /// Defaults to [GeoData.instance]; hosts hand over their provider's.
  final GeoData? geo;

  const CompanyLocationFormModal({
    super.key,
    this.initial,
    this.companies = const [],
    this.locationTypes = const [],
    this.preselectedCompanyId,
    this.geo,
  });

  bool get isEdit => initial != null;

  @override
  State<CompanyLocationFormModal> createState() =>
      _CompanyLocationFormModalState();
}

class _CompanyLocationFormModalState extends State<CompanyLocationFormModal>
    with SingleTickerProviderStateMixin {
  // `CompanyLocation` column limits (business_company/models.py).
  static const int _nameMax = 255;
  static const int _shortNameMax = 10;
  static const int _addressMax = 255;
  static const int _stateMax = 100;
  static const int _postalMax = 20;
  static const int _emailMax = 254;

  /// The model's own default location type.
  static const String _defaultType = 'HQ';

  // The tabs, by index (a validation failure switches to the one it is in).
  static const int _tabGeneral = 0;
  static const int _tabAddress = 1;

  late final TabController _tabs = TabController(length: 2, vsync: this);

  final _name = TextEditingController();
  final _shortName = TextEditingController();
  final _prefix = TextEditingController();
  final _opening = TextEditingController();
  final _address1 = TextEditingController();
  final _address2 = TextEditingController();
  final _state = TextEditingController();
  final _postal = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  // Each searchable dropdown gets its own controller, owned by this State (see
  // `EntityFilterDropdown`): the pick is remembered against it.
  final _companySearch = TextEditingController();
  final _typeSearch = TextEditingController();

  int? _companyId;
  String? _locationType;
  bool _isActive = true;
  DateTime? _openingDate;

  /// The country code and city [CountryCityFields] last reported (the stored
  /// ones until the user changes them).
  String _country = '';
  String _city = '';

  @override
  void initState() {
    super.initState();
    final location = widget.initial;
    if (location != null) {
      _name.text = location.name;
      _shortName.text = location.shortName;
      _prefix.text = location.locationIdPrefix;
      _address1.text = location.addressLine1;
      _address2.text = location.addressLine2;
      _state.text = location.stateProvince;
      _postal.text = location.postalCode;
      _phone.text = location.phone;
      _email.text = location.email;

      _companyId = location.companyId == 0 ? null : location.companyId;
      _locationType = location.locationType.isEmpty
          ? null
          : location.locationType;
      _isActive = location.isActive;
      _openingDate = location.openingDate;
      _opening.text = _dateText(location.openingDate);
      _country = GeoData.normalizeCode(location.country);
      _city = location.city;
    } else {
      final preselected = widget.preselectedCompanyId;
      _companyId =
          preselected ??
          (widget.companies.isEmpty ? null : widget.companies.first.id);
      _locationType = widget.locationTypes.any((t) => t.value == _defaultType)
          ? _defaultType
          : widget.locationTypes.firstOrNull?.value;
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final controller in [
      _name,
      _shortName,
      _prefix,
      _opening,
      _address1,
      _address2,
      _state,
      _postal,
      _phone,
      _email,
      _companySearch,
      _typeSearch,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _dateText(DateTime? date) =>
      date == null ? '' : formatCompanyGroupDate(date);

  // ── Date ──────────────────────────────────────────────────────────────────

  Future<void> _pickOpeningDate() async {
    final now = DateTime.now();
    final initial = _openingDate ?? DateTime(now.year, now.month, now.day);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      // A location may be opened ahead of time.
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (picked == null || !mounted) return;
    _setOpeningDate(DateTime(picked.year, picked.month, picked.day));
  }

  void _setOpeningDate(DateTime? date) {
    setState(() {
      _openingDate = date;
      _opening.text = _dateText(date);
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
    final prefix = _prefix.text.trim();
    final email = _email.text.trim();
    final phone = _phone.text.trim();
    final companyId = _companyId;
    final type = _locationType;

    if (companyId == null) {
      _warn('Please select a company', tab: _tabGeneral);
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a location name', tab: _tabGeneral);
      return;
    }
    if (name.length < 2) {
      _warn('Location name must be at least 2 characters', tab: _tabGeneral);
      return;
    }
    if (type == null) {
      _warn('Please select a location type', tab: _tabGeneral);
      return;
    }
    if (prefix.isEmpty) {
      _warn('Please enter the location ID prefix', tab: _tabGeneral);
      return;
    }
    if (!isValidLocationIdPrefix(prefix)) {
      _warn('Location ID prefix must be a positive integer', tab: _tabGeneral);
      return;
    }
    if (_country.isEmpty) {
      _warn('Please select a country', tab: _tabAddress);
      return;
    }
    if (_city.isEmpty) {
      _warn('Please enter a city', tab: _tabAddress);
      return;
    }
    if (_address1.text.trim().isEmpty) {
      _warn('Please enter address line 1', tab: _tabAddress);
      return;
    }
    if (email.isNotEmpty && !_emailPattern.hasMatch(email)) {
      _warn('Please enter a valid email address', tab: _tabAddress);
      return;
    }
    if (!isValidLocationPhone(phone)) {
      _warn(
        'Enter the phone number with its country code, e.g. +880 1700-000000',
        tab: _tabAddress,
      );
      return;
    }

    Navigator.pop(
      context,
      CompanyLocationFormData(
        companyId: companyId,
        name: name,
        shortName: _shortName.text.trim(),
        locationType: type,
        locationIdPrefix: prefix,
        openingDate: _openingDate,
        isActive: _isActive,
        country: _country,
        city: _city,
        addressLine1: _address1.text.trim(),
        addressLine2: _address2.text.trim(),
        stateProvince: _state.text.trim(),
        postalCode: _postal.text.trim(),
        phone: phone,
        email: email,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  static const Widget _gap = SizedBox(height: 16);

  /// The sheet's side margin, applied to the header, the tab bar, each tab page
  /// and the button separately.
  static const EdgeInsets _sidePadding = EdgeInsets.symmetric(horizontal: 16);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        // No side padding here: the header, tab bar and button each carry their
        // own, and so does each tab page. A shared outer padding would leave a
        // tab page clipped flush against its neighbour while the tabs slide.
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
                          : Icons.add_location_alt_outlined,
                      title: widget.isEdit
                          ? 'Edit Company Location'
                          : 'Create Company Location',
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
                    title: 'Address & Contact',
                    icon: Icons.contact_mail_outlined,
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _TabPage(children: _generalTab()),
                  _TabPage(children: _addressTab()),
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
                  widget.isEdit ? 'Update Location' : 'Create Location',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  List<Widget> _generalTab() => [
    _companyField(),
    _gap,
    CustomTextFormField(
      isRequired: true,
      controller: _name,
      label: 'Location Name',
      hint: 'e.g. Corporate Headquarters, Site Office #4',
      inputFormatters: [LengthLimitingTextInputFormatter(_nameMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _shortName,
      label: 'Short Name',
      hint: 'e.g. HQ, SITE-04',
      inputFormatters: [LengthLimitingTextInputFormatter(_shortNameMax)],
    ),
    _gap,
    _typeField(),
    _gap,
    CustomTextFormField(
      isRequired: true,
      controller: _prefix,
      label: 'Location ID Prefix',
      hint: 'Positive whole number, e.g. 101',
      textInputType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    ),
    _gap,
    CustomTextFormField(
      controller: _opening,
      label: 'Opening Date',
      hint: 'Select date',
      isReadOnly: true,
      onTap: _pickOpeningDate,
      suffixIcon: _openingDate != null
          ? IconButton(
              tooltip: 'Clear date',
              onPressed: () => _setOpeningDate(null),
              icon: const Icon(Icons.close_rounded, size: 18),
            )
          : const Icon(Icons.calendar_today_outlined, size: 18),
    ),
    _gap,
    SwitchListTile.adaptive(
      dense: true,
      key: const ValueKey('location-is-active'),
      contentPadding: EdgeInsets.zero,
      value: _isActive,
      onChanged: (value) => setState(() => _isActive = value),
      title: Text(
        'Active Location',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'Whether this location is operational.',
        style: Theme.of(context).textTheme.labelLarge,
      ),
    ),
  ];

  List<Widget> _addressTab() => [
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
    CustomTextFormField(
      isRequired: true,
      controller: _address1,
      label: 'Address Line 1',
      hint: 'Street address, building name, floor',
      inputFormatters: [LengthLimitingTextInputFormatter(_addressMax)],
    ),
    _gap,
    CustomTextFormField(
      controller: _address2,
      label: 'Address Line 2',
      hint: 'Suite, unit, area, landmark (optional)',
      inputFormatters: [LengthLimitingTextInputFormatter(_addressMax)],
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
            hint: 'e.g. Dhaka Division',
            inputFormatters: [LengthLimitingTextInputFormatter(_stateMax)],
          ),
        ),
        Expanded(
          flex: 2,
          child: CustomTextFormField(
            controller: _postal,
            label: 'Postal Code',
            hint: 'e.g. 1212',
            inputFormatters: [LengthLimitingTextInputFormatter(_postalMax)],
          ),
        ),
      ],
    ),
    _gap,
    CustomTextFormField(
      controller: _phone,
      label: 'Phone Number',
      hint: '+880 1700-000000',
      textInputType: TextInputType.phone,
    ),
    _gap,
    CustomTextFormField(
      controller: _email,
      label: 'Email Address',
      hint: 'location@example.com',
      textInputType: TextInputType.emailAddress,
      inputFormatters: [LengthLimitingTextInputFormatter(_emailMax)],
    ),
  ];

  // ── Pickers ───────────────────────────────────────────────────────────────

  Widget _companyField() {
    final initial = widget.initial;
    final stored = _companyId;
    // The record's own company stays selectable even when the options lack it.
    final items =
        stored != null &&
            initial != null &&
            !widget.companies.any((c) => c.id == stored)
        ? [
            CompanyLocationCompany(
              id: stored,
              name: initial.companyName.isEmpty
                  ? 'Company #$stored'
                  : initial.companyName,
            ),
            ...widget.companies,
          ]
        : widget.companies;

    return CompanyFilterDropdown<CompanyLocationCompany>(
      label: 'Affiliated Company',
      isRequired: true,
      items: items,
      displayText: (c) => c.name,
      idOf: (c) => c.id,
      selectedId: _companyId,
      searchController: _companySearch,
      filterLocally: true,
      onChanged: (value) {
        // A company is required, so clearing it keeps the current one.
        if (value != null) setState(() => _companyId = value as int);
        _companySearch.clear();
      },
    );
  }

  Widget _typeField() {
    final initial = widget.initial;
    final stored = _locationType;
    final items =
        stored != null && !widget.locationTypes.any((t) => t.value == stored)
        ? [
            CompanyLocationChoice(
              stored,
              initial?.typeLabel.isNotEmpty == true
                  ? initial!.typeLabel
                  : stored,
            ),
            ...widget.locationTypes,
          ]
        : widget.locationTypes;

    return EntityFilterDropdown<CompanyLocationChoice>(
      label: 'Location Type',
      icon: Icons.category_outlined,
      isRequired: true,
      defaultValue: 'Select Location Type',
      items: items,
      displayText: (t) => t.label,
      idOf: (t) => t.value,
      selectedId: _locationType,
      searchController: _typeSearch,
      filterLocally: true,
      onChanged: (value) {
        setState(() => _locationType = value as String?);
        _typeSearch.clear();
      },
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
