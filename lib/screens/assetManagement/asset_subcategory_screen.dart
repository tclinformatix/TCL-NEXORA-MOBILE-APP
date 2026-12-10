import 'package:material_ui/material_ui.dart';

import '../../repositories/assetManagementRepositories/asset_setup_repository.dart';
import 'asset_class_list_view.dart';

/// The Asset Sub Categories page.
class AssetSubCategoryScreen extends StatelessWidget {
  const AssetSubCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const AssetClassListView(kind: AssetClassKind.subCategory);
}
