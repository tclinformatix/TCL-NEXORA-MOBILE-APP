import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/geo_data.dart';
import '../filters/entity_filter_dropdown.dart';
import 'custom_text_form_field.dart';

/// A country picker and the city field under it, fed by [GeoData] (the app's
/// offline country / state / city lists): the same two fields, with the same
/// behaviour, wherever a record stores a country and a city.
///
/// The country is stored as its ISO-2 code, the city as free text. Picking a
/// country loads that country's cities into a searchable picker. A city that is
/// not in the list (or a country with no cities in the dataset) is typed
/// instead, and "Type manually" / "Select from list" switch between the two.
/// Changing the country clears the city. An existing city that the list does
/// not contain is kept and shown, never dropped; so is an existing country the
/// dataset lacks.
///
/// The widget owns the pickers' state; the host owns the **value**, taking it
/// from [onChanged] (called with the country code — `''` for none — and the
/// effective city on every change) and seeding it through [initialCountry] and
/// [initialCity], which are read once.
///
/// Reference: the company group and company forms.
class CountryCityFields extends StatefulWidget {
  /// Defaults to [GeoData.instance]; hosts hand over their provider's instance
  /// (and tests their own).
  final GeoData? geo;
  final String? initialCountry;
  final String initialCity;
  final String countryLabel;
  final String cityLabel;

  /// `CharField(max_length=100)` on both models that use this.
  final int cityMaxLength;
  final void Function(String countryCode, String city) onChanged;

  const CountryCityFields({
    super.key,
    this.geo,
    this.initialCountry,
    this.initialCity = '',
    this.countryLabel = 'Country',
    this.cityLabel = 'City',
    this.cityMaxLength = 100,
    required this.onChanged,
  });

  @override
  State<CountryCityFields> createState() => _CountryCityFieldsState();
}

class _CountryCityFieldsState extends State<CountryCityFields> {
  late final GeoData _geo = widget.geo ?? GeoData.instance;

  final _cityController = TextEditingController();
  final _countrySearchController = TextEditingController();
  final _citySearchController = TextEditingController();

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

  @override
  void initState() {
    super.initState();
    final country = GeoData.normalizeCode(widget.initialCountry ?? '');
    _countryCode = country.isEmpty ? null : country;
    _city = widget.initialCity;
    _cityController.text = widget.initialCity;

    final preloaded = _geo.loadedCountries;
    if (preloaded != null) {
      // Opened before: no loading state to show.
      _countries = preloaded;
      _countriesLoading = false;
    } else {
      _loadCountries();
    }
    final code = _countryCode;
    if (code != null) {
      _citiesLoading = true;
      _loadCities(code);
    }
  }

  @override
  void dispose() {
    _cityController.dispose();
    _countrySearchController.dispose();
    _citySearchController.dispose();
    super.dispose();
  }

  /// What the host stores: the picker's city, or the typed one.
  String get _effectiveCity => (_useCityPicker ? _city : _cityController.text);

  void _emit() => widget.onChanged(_countryCode ?? '', _effectiveCity.trim());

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
      // The picker may now be the active mode, which changes the value's source.
      _emit();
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
    _emit();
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
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCountryField(),
        const SizedBox(height: 16),
        _buildCityField(),
      ],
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
          label: widget.countryLabel,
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
            label: widget.cityLabel,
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
              _emit();
            },
          )
        else
          CustomTextFormField(
            controller: _cityController,
            label: widget.cityLabel,
            hint: _countryCode == null
                ? 'Select a country first, or type a city'
                : 'e.g. Dhaka, London, New York',
            inputFormatters: [
              LengthLimitingTextInputFormatter(widget.cityMaxLength),
            ],
            onChanged: (value) {
              _city = value ?? '';
              _emit();
            },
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
}
