import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/procurementManagement/purchase_order_models.dart';
import '../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_pickers.dart';

/// What the order filters and forms choose from.
class PurchaseOrderOptions extends ErpOptionSource {
  PurchaseOrderOptions(PurchaseOrderRepository repository, {super.companyId})
    : super(repository, ApiEndpoints.purchaseOrderUtils);

  late final suppliers = picker<ErpOption>(
    'suppliers',
    (json) => ErpOption(
      id: erpText(json['id']),
      label: erpText(json['supplier_name']),
    ),
  );

  /// The draft and published RFQs.
  late final rfqs = picker<ErpOption>('rfq', (json) {
    final id = erpText(json['id']);
    final number = erpText(json['rfq_no']);
    return ErpOption(id: id, label: number.isEmpty ? id : number);
  });

  /// Raises that still have items to order.
  late final raisedForOrders = picker<ErpOption>(
    'raised_for_po',
    (json) =>
        ErpOption(id: erpText(json['id']), label: erpText(json['raised_no'])),
  );

  late final currencies = picker<PoCurrency>('currencies', PoCurrency.fromJson);

  /// Employees, by their employee id: that is what the order keeps.
  late final employees = picker<ErpOption>(
    'employees',
    (json) => ErpOption(
      id: erpText(json['employee_id']),
      label:
          '${erpText(json['employee_full_name'])} '
          '(${erpText(json['employee_id'])})',
    ),
  );

  late final terms = picker<PoTermsTemplate>(
    'terms_and_conditions',
    PoTermsTemplate.fromJson,
  );

  /// Raises a new order can be made from.
  late final raisedSources = picker<PoSource>(
    'raised_for_po',
    PoSource.fromJson,
  );

  /// Requisitions a new order can be made from.
  late final requisitionSources = picker<PoSource>(
    'requisitions',
    PoSource.fromJson,
  );

  /// The server searches items by `item_search`.
  late final items = picker<ErpOption>('items', (json) {
    final name = erpText(json['name']);
    final sku = erpText(json['sku']);
    return ErpOption(
      id: erpText(json['id']),
      label: sku.isEmpty ? name : '$name ($sku)',
    );
  }, searchParam: 'item_search');

  late final units = picker<ErpOption>('uom', (json) {
    final name = erpText(json['name']);
    final symbol = erpText(json['symbol']);
    return ErpOption(
      id: erpText(json['id']),
      label: symbol.isEmpty ? name : '$name ($symbol)',
    );
  });
}
