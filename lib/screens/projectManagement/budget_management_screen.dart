import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nexora/providers/projectManagementProviders/budget_management_provider.dart';
import 'package:provider/provider.dart';

import '../../modals/accounting/audit_history_modal.dart';

class BudgetManagementScreen extends StatefulWidget {
  const BudgetManagementScreen({super.key});

  @override
  State<BudgetManagementScreen> createState() => _BudgetManagementScreenState();
}

class _BudgetManagementScreenState extends State<BudgetManagementScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  Future<void> _refresh() async {
    final provider = context.read<BudgetManagementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
    if (!mounted) return;
    if (provider.selectedCompanyId == null) return;
    await Future.wait([
      provider.fetchUtilsForCompany(provider.selectedCompanyId!),
      provider.fetchProjects(),
    ]);
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => const AuditHistoryModal(
        feature: HistoryFeature.project,
      ),
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BudgetManagementProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BudgetManagementProvider>().clearSearch();
  }

  @override
  Widget build(BuildContext context) {
    return const Placeholder();
  }
}
