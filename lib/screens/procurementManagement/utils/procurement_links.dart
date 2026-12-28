import '../../../routes/app_routes.dart';

/// Opens the accounting voucher a procurement document posted. [entryId] is
/// the journal entry's id, not its number.
Future<Object?> openVoucher(String entryId) async => AppRoutes
    .navigatorKey
    .currentState
    ?.pushNamed(AppRoutes.accountingVoucherDetails, arguments: entryId);
