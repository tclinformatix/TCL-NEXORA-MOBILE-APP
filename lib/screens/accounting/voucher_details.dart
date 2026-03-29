import 'package:flutter/material.dart';
import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';
import 'package:nexora/screens/accounting/accounting_configuration.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:provider/provider.dart';

import '../../routes/app_routes.dart';

class VoucherDetails extends StatefulWidget {
  final String voucherUuid;
  const VoucherDetails({super.key, required this.voucherUuid});

  @override
  State<VoucherDetails> createState() => _VoucherDetailsState();
}

class _VoucherDetailsState extends State<VoucherDetails> {

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
  }

  _refresh() async {
    await context.read<AccountingVoucherDetailsProvider>().fetchVoucherEntryById(voucherUuid: widget.voucherUuid);
    if (!mounted) return;
    await context.read<AccountingVoucherDetailsProvider>().fetchUtils();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DefaultTabController(
          length: 3,
          child: Consumer<AccountingVoucherDetailsProvider>(
            builder: (context, provider, _) {
              final voucherDetails = provider.voucherDetails;
              return NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) => [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    leading: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      onPressed: () {
                        AppRoutes.navigatorKey.currentState?.pop();
                      },
                    ),
                    title: 'Voucher Details',
                    subtitle: voucherDetails?.voucherNumber,
                    appBarBottomWidget: const PreferredSize(
                      preferredSize: Size.fromHeight(kToolbarHeight - 14),
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        tabs: [
                          TabHeader(title: "Voucher Information", icon: Icons.info_outline_rounded),
                          TabHeader(title: "Voucher Lines", icon: Icons.list_rounded),
                          TabHeader(title: "Signatories", icon: Icons.groups_rounded),
                        ],
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    const Placeholder(),
                    const Placeholder(),
                    const Placeholder(),
                  ],
                ),
              );
            }
          )
      ),
    );
  }
}


