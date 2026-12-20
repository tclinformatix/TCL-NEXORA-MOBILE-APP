import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/businessCompany/company_group_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/geo_data.dart';
import '../../../widgets/forms/country_city_fields.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/company_group_utils.dart';
import '../../../utils/decode_size.dart';

/// Create and edit form for a company group. It validates locally and pops a
/// [CompanyGroupFormData]; the caller sends it (`createCompanyGroup` /
/// `updateCompanyGroup`).
///
/// **Country and city** have no backend lists, so both come from [GeoData]
/// through [CountryCityFields] (the same fields the company form uses): the
/// country is stored as its ISO-2 code, the city as free text.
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

  final _nameController = TextEditingController();
  final _websiteController = TextEditingController();
  final _foundedController = TextEditingController();
  final _descriptionController = TextEditingController();

  DateTime? _foundedDate;

  /// The country code and city [CountryCityFields] last reported (the stored
  /// ones until the user changes them).
  String _countryCode = '';
  String _city = '';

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
      _countryCode = GeoData.normalizeCode(group.headquartersCountry);
      _city = group.headquartersCity;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _websiteController.dispose();
    _foundedController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  static String _dateText(DateTime? date) =>
      date == null ? '' : formatCompanyGroupDate(date);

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

    Navigator.pop(
      context,
      CompanyGroupFormData(
        name: name,
        description: _descriptionController.text.trim(),
        website: normalizeWebsite(website),
        foundedDate: _foundedDate,
        headquartersCountry: _countryCode,
        headquartersCity: _city,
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
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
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

                  CountryCityFields(
                    geo: widget.geo,
                    initialCountry: widget.initial?.headquartersCountry,
                    initialCity: widget.initial?.headquartersCity ?? '',
                    countryLabel: 'Headquarters Country',
                    cityLabel: 'Headquarters City',
                    onChanged: (country, city) {
                      _countryCode = country;
                      _city = city;
                    },
                  ),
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
