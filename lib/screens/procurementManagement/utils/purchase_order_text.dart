import 'package:material_ui/material_ui.dart';

/// The text sizes of the Purchase Order screens: one step under the app theme's
/// scale, which is generous for forms and cards this dense. Change them here.
extension PurchaseOrderText on TextTheme {
  /// Section and card headings (theme title small is 18).
  TextStyle? get poTitle => titleSmall?.copyWith(fontSize: 15);

  /// The one figure a card is about, such as the net payable (theme is 22).
  TextStyle? get poAmount => titleMedium?.copyWith(fontSize: 18);

  /// Ordinary rows and paragraphs (theme body medium is 16).
  TextStyle? get poBody => bodyMedium?.copyWith(fontSize: 14);

  /// Hints, captions and descriptions (theme body small is 14).
  TextStyle? get poSmall => bodySmall?.copyWith(fontSize: 12);
}
