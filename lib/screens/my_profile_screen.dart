import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/profile_model.dart';
import '../providers/common_properties_provider.dart';
import '../providers/profile_provider.dart';
import '../routes/app_routes.dart';
import '../theme/app_theme.dart';
import '../utils/common_primitives.dart';
import '../utils/name_utils.dart';
import '../utils/string_transformations.dart';
import '../widgets/cards/info_card.dart';
import '../widgets/general/custom_sliver_app_bar.dart';
import '../widgets/general/show_toast_message.dart';
import '../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'app_shell.dart';

class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProfileProvider>().fetchProfile();
    });
  }

  Future<void> _pickAndUploadPicture() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty || !mounted) return;

    final file = result.files.first;
    const maxBytes = 5 * 1024 * 1024;
    if (file.size > maxBytes) {
      CustomToast.showToast('Image must be 5MB or smaller', type: ToastType.error);
      return;
    }

    final profileProvider = context.read<ProfileProvider>();
    final success = await profileProvider.uploadProfilePicture(file);
    if (!mounted) return;

    if (success) {
      CustomToast.showToast('Profile picture updated', type: ToastType.success);
      context.read<CommonPropertiesProvider>().fetch(force: true);
      return;
    }

    CustomToast.showToast(
      profileProvider.pictureUploadError ?? 'Failed to update profile picture',
      type: ToastType.error,
    );
  }

  void _copyToClipboard(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    CustomToast.showToast('$label copied to clipboard', type: ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    final profileProvider = context.watch<ProfileProvider>();

    return AppShell(
      currentRoute: AppRoutes.myProfile,
      child: RefreshIndicator(
        onRefresh: () => profileProvider.fetchProfile(force: true),
        child: CustomScrollView(
          slivers: [
            const CustomSliverAppBar(title: 'My Profile'),
            if (profileProvider.status == DataUiStatus.loading ||
                profileProvider.status == DataUiStatus.initial)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 4, itemHeight: 130),
              )
            else if (profileProvider.status == DataUiStatus.error)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      profileProvider.errorMessage ?? 'Failed to load profile',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else if (profileProvider.profile case final profile?)
              SliverList.list(
                children: [
                  _headerCard(context, profile, profileProvider),
                  _personalInformationCard(context, profile),
                  _employmentCard(context, profile),
                  _contactInformationCard(context, profile),
                  _addressInformationCard(context, profile),
                  const SizedBox(height: 16),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _headerCard(
    BuildContext context,
    UserProfileModel profile,
    ProfileProvider profileProvider,
  ) {
    final designationDepartment = [
      profile.designation?.title,
      profile.department?.name,
    ].where((s) => s != null && s.isNotEmpty).join(' • ');

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: AppTheme.primaryColor.withAlpha(30),
                      child: ClipOval(
                        child: SizedBox.square(
                          dimension: 80,
                          child: profile.picture == null
                              ? _initialsAvatar(context, profile.fullName)
                              : CachedNetworkImage(
                                  imageUrl: profile.picture!,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) =>
                                      _initialsAvatar(context, profile.fullName),
                                  errorWidget: (_, _, _) =>
                                      _initialsAvatar(context, profile.fullName),
                                ),
                        ),
                      ),
                    ),
                    if (profileProvider.isUploadingPicture)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(120),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: SizedBox.square(
                              dimension: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: -2,
                      right: -2,
                      child: Material(
                        color: AppTheme.primaryColor,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: profileProvider.isUploadingPicture
                              ? null
                              : _pickAndUploadPicture,
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        profile.fullName,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      if (designationDepartment.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          designationDepartment,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (profile.employeeId.isNotEmpty)
                  _badge(context, 'ID: ${profile.employeeId}', Colors.blueGrey),
                if (profile.employeeStatus.isNotEmpty)
                  _badge(context, profile.employeeStatus, _employeeStatusColor(profile.employeeStatus)),
                if (profile.workingLocation?.name.isNotEmpty == true)
                  _badge(context, profile.workingLocation!.name, Colors.blueGrey),
                if (profile.company?.shortName?.isNotEmpty == true)
                  _badge(context, profile.company!.shortName!, AppTheme.primaryColor),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _initialsAvatar(BuildContext context, String name) {
    return Center(
      child: Text(
        getInitials(name).isEmpty ? 'U' : getInitials(name),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppTheme.primaryColor,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Widget _badge(BuildContext context, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        border: Border.all(color: color.withAlpha(130)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Color _employeeStatusColor(String status) {
    return switch (status.toLowerCase()) {
      'active' => Colors.green,
      'inactive' => AppTheme.dangerColor,
      'terminated' => AppTheme.dangerColor,
      _ => Colors.grey,
    };
  }

  String _formatDateOfBirth(String dateOfBirth) {
    final parsed = DateTime.tryParse(dateOfBirth);
    if (parsed == null) return dateOfBirth.isEmpty ? '-' : dateOfBirth;

    final now = DateTime.now();
    var age = now.year - parsed.year;
    if (now.month < parsed.month ||
        (now.month == parsed.month && now.day < parsed.day)) {
      age--;
    }
    return '${DateFormat('dd MMM yyyy').format(parsed)} ($age yrs)';
  }

  Widget _personalInformationCard(BuildContext context, UserProfileModel profile) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.badge_outlined,
      color: AppTheme.primaryColor,
      title: 'Personal Information',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Full Name',
          value: profile.fullName.isEmpty ? '-' : profile.fullName,
        ),
        InfoRow(
          icon: Icons.badge_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Employee ID',
          value: profile.employeeId.isEmpty ? '-' : profile.employeeId,
        ),
        InfoRow(
          icon: Icons.wc_rounded,
          iconColor: AppTheme.primaryColor,
          label: 'Gender',
          value: profile.gender.isEmpty ? '-' : profile.gender.capitalize(),
        ),
        InfoRow(
          icon: Icons.cake_outlined,
          iconColor: AppTheme.primaryColor,
          label: 'Date of Birth',
          value: _formatDateOfBirth(profile.dateOfBirth),
        ),
        if (profile.bloodGroup.isNotEmpty)
          InfoRow(
            icon: Icons.bloodtype_outlined,
            iconColor: AppTheme.primaryColor,
            label: 'Blood Group',
            valueWidget: _badge(context, profile.bloodGroup, AppTheme.dangerColor),
          ),
      ],
    );
  }

  Widget _employmentCard(BuildContext context, UserProfileModel profile) {
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.apartment_rounded,
      color: Colors.deepPurple,
      title: 'Employment & Organization',
      rows: [
        InfoRow(
          icon: Icons.business_outlined,
          iconColor: Colors.deepPurple,
          label: 'Company',
          value: profile.company?.name.isNotEmpty == true ? profile.company!.name : '-',
        ),
        InfoRow(
          icon: Icons.groups_outlined,
          iconColor: Colors.deepPurple,
          label: 'Department',
          value: profile.department?.name.isNotEmpty == true ? profile.department!.name : '-',
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          iconColor: Colors.deepPurple,
          label: 'Designation',
          value: profile.designation?.title.isNotEmpty == true ? profile.designation!.title : '-',
        ),
        InfoRow(
          icon: Icons.location_on_outlined,
          iconColor: Colors.deepPurple,
          label: 'Working Location',
          value: profile.workingLocation?.name.isNotEmpty == true
              ? profile.workingLocation!.name
              : '-',
        ),
        InfoRow(
          icon: Icons.verified_user_outlined,
          iconColor: Colors.deepPurple,
          label: 'User Role',
          valueWidget: _badge(
            context,
            profile.isSuperuser ? 'Super Admin' : (profile.isEmployee ? 'Employee' : 'User'),
            AppTheme.primaryColor,
          ),
        ),
      ],
    );
  }

  Widget _copyableRow({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
  }) {
    final hasValue = value.isNotEmpty;
    return InfoRow(
      icon: icon,
      iconColor: Colors.teal,
      label: label,
      valueWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              hasValue ? value : '-',
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          if (hasValue) ...[
            const SizedBox(width: 4),
            InkWell(
              onTap: () => _copyToClipboard(value, label),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.copy_rounded, size: 14),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _contactInformationCard(BuildContext context, UserProfileModel profile) {
    final contact = profile.contactInformation;
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.contact_phone_outlined,
      color: Colors.teal,
      title: 'Contact Information',
      rows: [
        _copyableRow(
          context: context,
          icon: Icons.email_outlined,
          label: 'Personal Email',
          value: contact.personalEmail,
        ),
        _copyableRow(
          context: context,
          icon: Icons.alternate_email_rounded,
          label: 'Office Email',
          value: contact.officeEmail,
        ),
        _copyableRow(
          context: context,
          icon: Icons.phone_outlined,
          label: 'Personal Contact',
          value: contact.personalContactNo,
        ),
        _copyableRow(
          context: context,
          icon: Icons.phone_in_talk_outlined,
          label: 'Office Contact',
          value: contact.officeContactNo,
        ),
        _copyableRow(
          context: context,
          icon: Icons.contact_phone_outlined,
          label: 'Alternative Contact',
          value: contact.alternativeContactNo,
        ),
      ],
    );
  }

  Widget _addressInformationCard(BuildContext context, UserProfileModel profile) {
    final contact = profile.contactInformation;
    return InfoCardDetailed(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      icon: Icons.home_outlined,
      color: Colors.orange,
      title: 'Address Information',
      rows: [
        _copyableRow(
          context: context,
          icon: Icons.maps_home_work_outlined,
          label: 'Present Address',
          value: contact.presentAddress,
        ),
        _copyableRow(
          context: context,
          icon: Icons.home_work_outlined,
          label: 'Permanent Address',
          value: contact.permanentAddress,
        ),
      ],
    );
  }
}
