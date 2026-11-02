import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/businessCompany/company_group_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/geo_data.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_group_utils.dart';

/// Create and edit form for a company group. It validates locally and pops a
/// [CompanyGroupFormData]; the caller sends it (`createCompanyGroup` /
/// `updateCompanyGroup`).
///
/// **Country and city** have no backend lists, so both come from [GeoData]:
/// the country is stored as its ISO-2 code, the city as free text. Picking a
/// country loads that country's cities into a searchable picker. A city that is
/// not in the list (or a country with no cities in the dataset) is typed
/// instead, and "Type manually" / "Select from list" switch between the two.
/// Changing the country clears the city. An existing city that the list does
/// not contain is kept and shown, never dropped.
///
/// Edit seeds itself from [initial], the full details record.
class CompanyGroupFormModal extends StatefulWidget {
  final CompanyGroupDetailModel? initial;

  /// Defaults to [GeoData.instance]; tests pass their own.
  final GeoData? geo;

  /// Opens the image picker for an asset; tests replace it.
  final Future<PlatformFile?> Function(CompanyGroupAsset asset)? pickImage;

  const CompanyGroupFormModal({
    super.key,
    this.initial,
    this.geo,
    this.pickImage,
  });

  bool get isEdit => initial != null;

  @override
  State<CompanyGroupFormModal> createState() => _CompanyGroupFormModalState();
}

class _CompanyGroupFormModalState extends State<CompanyGroupFormModal> {
  /// `CompanyGroup.name` is a `CharField(max_length=255)`.
  static const int _nameMaxLength = 255;

  /// `CompanyGroup.headquarters_city` is a `CharField(max_length=100)`.
  static const int _cityMaxLength = 100;

  late final GeoData _geo = widget.geo ?? GeoData.instance;

  final _nameController = TextEditingController();
  final _websiteController = TextEditingController();
  final _foundedController = TextEditingController();
  final _cityController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _countrySearchController = TextEditingController();
  final _citySearchController = TextEditingController();

  DateTime? _foundedDate;
  String? _countryCode;

  /// The chosen city, in either mode (the dropdown's pick or the typed text).
  String _city = '';

  List<GeoCountry> _countries = const [];
  List<String> _cityOptions = const [];
  bool _countriesLoading = true;
  bool _countriesFailed = false;
  bool _citiesLoading = false;
  bool _citiesFailed = false;

  /// The user chose to type the city instead of picking it.
  bool _manualCity = false;

  /// Bumped per country change: a slow city list for an earlier country must
  /// not replace the current one.
  int _citiesToken = 0;

  final Map<CompanyGroupAsset, PlatformFile> _pickedFiles = {};
  final Map<CompanyGroupAsset, Uint8List> _pickedBytes = {};

  @override
  void initState() {
    super.initState();
    final group = widget.initial;
    if (group != null) {
      _nameController.text = group.name;
      _websiteController.text = group.website;
      _descriptionController.text = group.description;
      _foundedDate = group.foundedDate;
      _foundedController.text = _dateText(group.foundedDate);
      final country = GeoData.normalizeCode(group.headquartersCountry);
      _countryCode = country.isEmpty ? null : country;
      _city = group.headquartersCity;
      _cityController.text = group.headquartersCity;
    }
    final preloaded = _geo.loadedCountries;
    if (preloaded != null) {
      // Opened before: no loading state to show.
      _countries = preloaded;
      _countriesLoading = false;
    } else {
      _loadCountries();
    }
    final country = _countryCode;
    if (country != null) {
      _citiesLoading = true;
      _loadCities(country);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _websiteController.dispose();
    _foundedController.dispose();
    _cityController.dispose();
    _descriptionController.dispose();
    _countrySearchController.dispose();
    _citySearchController.dispose();
    super.dispose();
  }

  static String _dateText(DateTime? date) =>
      date == null ? '' : formatCompanyGroupDate(date);

  // ── Country / city ────────────────────────────────────────────────────────

  Future<void> _loadCountries() async {
    try {
      final countries = await _geo.countries();
      if (!mounted) return;
      setState(() {
        _countries = countries;
        _countriesLoading = false;
        _countriesFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _countriesLoading = false;
        _countriesFailed = true;
      });
    }
  }

  /// The caller has already put the form in its loading state.
  Future<void> _loadCities(String countryCode) async {
    final token = ++_citiesToken;
    try {
      final names = await _geo.cityNamesOf(countryCode);
      if (!mounted || token != _citiesToken) return;
      setState(() {
        _cityOptions = names;
        _citiesLoading = false;
      });
    } catch (_) {
      if (!mounted || token != _citiesToken) return;
      setState(() {
        _citiesLoading = false;
        _citiesFailed = true;
      });
    }
  }

  void _onCountryChanged(Object? value) {
    final code = (value as String?)?.trim();
    final next = (code == null || code.isEmpty) ? null : code;
    if (next == _countryCode) return;

    _citiesToken++; // drop any city list still loading for the old country
    setState(() {
      _countryCode = next;
      _city = '';
      _cityController.clear();
      _citySearchController.clear();
      _manualCity = false;
      _cityOptions = const [];
      _citiesLoading = next != null;
      _citiesFailed = false;
    });
    if (next != null) _loadCities(next);
  }

  /// The picker is used when the country has cities to pick from; with none
  /// (no country yet, a country the dataset has no cities for, or a failed
  /// load) the city is typed. A city the user switched to typing stays typed.
  bool get _useCityPicker =>
      _countryCode != null && !_manualCity && _cityOptions.isNotEmpty;

  /// The country's cities, plus the current city when the list lacks it, so an
  /// existing value always resolves in the picker.
  List<String> get _cityItems {
    final current = _city.trim();
    if (current.isEmpty) return _cityOptions;
    final known = _cityOptions.any(
      (name) => name.toLowerCase() == current.toLowerCase(),
    );
    return known ? _cityOptions : [current, ..._cityOptions];
  }

  void _setManualCity(bool manual) {
    setState(() {
      _manualCity = manual;
      if (manual) {
        _cityController.text = _city;
      } else {
        _citySearchController.clear();
      }
    });
  }

  // ── Date ──────────────────────────────────────────────────────────────────

  Future<void> _pickFoundedDate() async {
    final now = DateTime.now();
    final initial = _foundedDate ?? DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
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
      _foundedController.text = _dateText(date);
    });
  }

  // ── Images ────────────────────────────────────────────────────────────────

  Future<PlatformFile?> _defaultPickImage(CompanyGroupAsset asset) {
    return FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: asset.allowedExtensions,
    );
  }

  Future<void> _pickAsset(CompanyGroupAsset asset) async {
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

  void _clearPickedAsset(CompanyGroupAsset asset) {
    setState(() {
      _pickedFiles.remove(asset);
      _pickedBytes.remove(asset);
    });
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final website = _websiteController.text.trim();

    if (name.isEmpty) {
      _warn('Please enter a company group name');
      return;
    }
    if (!isValidWebsite(website)) {
      _warn('Please enter a valid website URL');
      return;
    }

    final city = (_useCityPicker ? _city : _cityController.text).trim();

    Navigator.pop(
      context,
      CompanyGroupFormData(
        name: name,
        description: _descriptionController.text.trim(),
        website: normalizeWebsite(website),
        foundedDate: _foundedDate,
        headquartersCountry: _countryCode ?? '',
        headquartersCity: city,
        files: Map.unmodifiable(_pickedFiles),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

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
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Company Group'
                  : 'Create Company Group',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Company Group Name',
                    hint: 'e.g. TCL Group, Apex Holdings',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _websiteController,
                    label: 'Website',
                    hint: 'https://example.com',
                    textInputType: TextInputType.url,
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _foundedController,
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
                  const SizedBox(height: 16),

                  _buildCountryField(),
                  const SizedBox(height: 16),

                  _buildCityField(),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Brief description of the company group',
                    minLines: 3,
                    maxLines: 8,
                  ),
                  const SizedBox(height: 20),

                  _buildAssets(),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      widget.isEdit
                          ? 'Update Company Group'
                          : 'Create Company Group',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCountryField() {
    // A stored code the dataset does not know must still resolve, so it is
    // shown rather than silently dropped.
    final items = List<GeoCountry>.from(_countries);
    final code = _countryCode;
    if (code != null && !items.any((c) => c.isoCode == code)) {
      items.insert(0, GeoCountry(isoCode: code, name: code));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EntityFilterDropdown<GeoCountry>(
          label: 'Headquarters Country',
          icon: Icons.public_rounded,
          defaultValue: _countriesLoading
              ? 'Loading countries...'
              : 'Select Country',
          items: items,
          // No flag emoji: Windows renders it as two letters.
          displayText: (c) => c.name,
          idOf: (c) => c.isoCode,
          selectedId: _countryCode,
          searchController: _countrySearchController,
          filterLocally: true,
          isLoading: _countriesLoading,
          onChanged: (value) {
            _onCountryChanged(value);
            _countrySearchController.clear();
          },
        ),
        if (_countriesFailed)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'The country list could not be loaded.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppTheme.dangerColor),
            ),
          ),
      ],
    );
  }

  Widget _buildCityField() {
    final theme = Theme.of(context);
    final hasList = _cityOptions.isNotEmpty;
    final linkStyle = theme.textTheme.labelLarge?.copyWith(
      color: AppTheme.primaryColor,
      fontWeight: FontWeight.bold,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_useCityPicker)
          EntityFilterDropdown<String>(
            label: 'Headquarters City',
            icon: Icons.location_city_rounded,
            defaultValue: 'Select or search city',
            items: _cityItems,
            displayText: (name) => name,
            idOf: (name) => name,
            selectedId: _city.trim().isEmpty ? null : _city.trim(),
            searchController: _citySearchController,
            filterLocally: true,
            onChanged: (value) {
              setState(() => _city = (value as String?) ?? '');
              _citySearchController.clear();
            },
          )
        else
          CustomTextFormField(
            controller: _cityController,
            label: 'Headquarters City',
            hint: _countryCode == null
                ? 'Select a country first, or type a city'
                : 'e.g. Dhaka, London, New York',
            inputFormatters: [LengthLimitingTextInputFormatter(_cityMaxLength)],
            onChanged: (value) => _city = value ?? '',
          ),

        if (_citiesLoading)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Loading cities...', style: theme.textTheme.bodySmall),
          )
        else if (_citiesFailed)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'The city list could not be loaded; type the city instead.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.dangerColor,
              ),
            ),
          ),

        if (hasList)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _setManualCity(!_manualCity),
              child: Text(
                _manualCity ? 'Select from list' : 'Type manually',
                style: linkStyle,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAssets() {
    final theme = Theme.of(context);
    const assets = CompanyGroupAsset.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Brand & Logo Assets',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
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

/// One image slot of the form: the newly picked image if any, else the stored
/// one, else a placeholder. Tapping picks (or replaces); the close button drops
/// a newly picked image again.
class _AssetTile extends StatelessWidget {
  final CompanyGroupAsset asset;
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
      preview = Image.memory(pickedBytes!, fit: BoxFit.contain);
    } else if (_hasPicked) {
      // Picked, but the bytes could not be read for a preview.
      preview = const Icon(Icons.image_rounded, size: 32);
    } else if (stored != null) {
      preview = CachedNetworkImage(
        imageUrl: stored,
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
          key: ValueKey('company-group-asset-${asset.field}'),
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
                    key: ValueKey('company-group-asset-clear-${asset.field}'),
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
