import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import '../../../models/leaveManagement/signatory_layer_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/signatory_layer_utils.dart';

/// Every signatory of one layer, opened from the `+N more` badge on a list
/// card.
class SignatoryLayerSignatoriesSheet extends StatelessWidget {
  final SignatoryLayerListItemModel layer;

  const SignatoryLayerSignatoriesSheet({super.key, required this.layer});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = layer.signatories.length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.groups_outlined,
              title:
                  'Signatories — Layer ${layer.layer} (${layer.leavePolicy.leaveType})',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    color: Colors.grey.withAlpha(40),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          Wrap(
                            spacing: 24,
                            runSpacing: 4,
                            children: [
                              TitleValueText(
                                title: 'Location',
                                value: layer.location.name,
                                style: theme.textTheme.labelLarge,
                              ),
                              TitleValueText(
                                title: 'Department',
                                value: departmentLabel(layer.department),
                                style: theme.textTheme.labelLarge,
                              ),
                            ],
                          ),

                          Align(
                            alignment: Alignment.centerRight,
                            child: GenericChip(
                              label: '$count Signator${count == 1 ? 'y' : 'ies'} Assigned',
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (var i = 0; i < layer.signatories.length; i++)
                    SignatoryLayerSignatoryTile(
                      index: i + 1,
                      signatory: layer.signatories[i],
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
