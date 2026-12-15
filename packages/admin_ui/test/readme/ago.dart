// The age sample under "How long ago" in README.md, verbatim below the
// imports. docs_barrels_readme_test.dart fails when the two differ, and
// l10n_ago_test.dart runs it.

import 'package:admin_ui/admin_ui.dart';
import 'package:material_ui/material_ui.dart';

class const OrderAge({
  super.key,
  required final DateTime placedAt,

  /// The moment the page was built at, which every row counts from.
  required final DateTime now,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Text(context.adminFormats.ago(placedAt, now: now));
  }
}
