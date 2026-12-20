// The second sample under "Finding the kit's controls" in README.md, what
// the kit keys itself, verbatim from the field's key down.
// docs_barrels_readme_test.dart fails when the two differ, and
// own_control_keys_test.dart runs it.

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const nameKey = ValueKey('product.name');

/// Types [text] in the French lane of the field keyed [nameKey].
Future<void> typeFrenchName(WidgetTester tester, String text) =>
    tester.enterText(
      find.descendant(
        of: find.descendant(
          of: find.byKey(nameKey),
          matching: find.byKey(LaneStack.laneKey('fr')),
        ),
        matching: find.byType(EditableText),
      ),
      text,
    );

Future<void> showLibraryAsList(WidgetTester tester) =>
    tester.tap(find.byKey(AssetLibrary.viewKey(AssetView.list)));

Future<void> pickDarkMode(WidgetTester tester) =>
    tester.tap(find.byKey(AppearancePicker.modeKey(ThemeMode.dark)));
