import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';

class AssetCategoryDetails extends StatefulWidget {
  const AssetCategoryDetails({super.key});

  @override
  State<AssetCategoryDetails> createState() => _AssetCategoryDetailsState();
}

class _AssetCategoryDetailsState extends State<AssetCategoryDetails> {

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetItemsFromHeaderProvider>();

    return Scaffold(
      body: DefaultTabController(
        length: 3,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
              ),
              title: 'Budget Items',
              subtitle: header != null ? "Header: ${header.title}" : null,
              actions: [
                if (header != null) ...[
                  IconButton(
                    tooltip: 'View Header details',
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => HeaderInfoDialog(onRefresh: _refresh),
                      );
                    },
                    icon: const Icon(Icons.info_outline_rounded),
                  ),

                  if (showSubmitButton)...[
                    IconButton(
                        tooltip: provider.canResubmitLoading? null
                            : provider.canResubmit ? "Resubmit for Approval"
                            : "Submit for Approval",
                        onPressed: provider.canResubmitLoading ? null
                            : provider.canResubmit ? _openConfirmResubmitDialog
                            : _openConfirmSubmitDialog,
                        icon: provider.canResubmitLoading
                            ? Container(
                            constraints: const BoxConstraints(
                              maxWidth: 20,
                              maxHeight: 20,
                            ),
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            child: const CircularProgressIndicator(strokeWidth: 3,)
                        )
                            : Icon(
                          Icons.check_circle_outline_rounded,
                          color: provider.canResubmit ? Colors.orange : Colors.green,
                        )
                    ),
                  ],

                ],
              ],
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const TabHeader(title: 'Budget Items', icon: Icons.list_rounded),
                    if (hasSignatories)
                      const TabHeader(title: 'Signatories', icon: Icons.groups_rounded),
                  ],
                ),
              ),
            ),
          ],
          body: body
        )
      ),
    );
  }
}
