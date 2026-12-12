// The amount field sample under "Numbers and money" in README.md, verbatim
// below the imports. docs_barrels_readme_test.dart fails when the two
// differ, and number_field_currency_test.dart runs it.

import 'package:admin_ui/admin_ui.dart';
import 'package:material_ui/material_ui.dart';

class const RefundAmount({
  super.key,
  required final Cell<double> amount,

  /// An ISO 4217 code: 'EUR'.
  required final String currency,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DecimalField(amount, label: 'Amount', currency: currency);
  }
}
