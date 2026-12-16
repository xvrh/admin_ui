// The sample under "Clipboard" in README.md, verbatim below the
// imports. docs_barrels_readme_test.dart fails when the two differ.

import 'package:admin_ui/clipboard.dart';

Future<void> copyRows(List<String> names) => writeClipboard(
  text: names.join('\n'),
  html: '<ul>${[for (final name in names) '<li>$name</li>'].join()}</ul>',
);

Future<String?> pastedHtml() async => (await readClipboard()).html;
