import 'package:material_ui/material_ui.dart';

import '../../../widgets/cards/standard_list_card.dart';

/// The chip of a template's active flag.
CardStatus termsStatus(bool isActive) => isActive
    ? (label: 'Active', color: Colors.green)
    : (label: 'Inactive', color: Colors.blueGrey);
