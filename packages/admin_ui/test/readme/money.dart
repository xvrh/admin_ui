// The total sample under "Numbers and money" in README.md, verbatim below
// the imports. docs_barrels_readme_test.dart fails when the two differ, and
// l10n_money_test.dart runs it.

import 'package:admin_ui/admin_ui.dart';
import 'package:material_ui/material_ui.dart';

class const OrderTotal({
  super.key,

  /// The total in the currency's smallest unit: cents, for euros.
  required final int total,

  /// An ISO 4217 code: 'EUR'.
  required final String currency,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Text(context.adminFormats.moneyMinor(total, currency));
  }
}
