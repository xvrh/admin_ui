import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Search = Future<List<SelectOption<String>>> Function(String query);

Widget _host(_Search search) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 40),
        // Wide enough that the failed-search message and its Retry button
        // share one line in the test font, whose glyphs are square.
        child: SizedBox(
          width: 480,
          child: Select<String>(onChanged: (_) {}, onSearch: search),
        ),
      ),
    ),
  ),
);

/// The "Select / a search’s answers" catalog page pins a search that is
/// still running, one that finds nothing and one that fails. Each list is
/// the filter box over one message, not a panel stretched to the list's
/// full height with the message centred in it.
void main() {
  final cases = <String, (_Search, String, {bool row})>{
    'still running': (
      (_) => Completer<List<SelectOption<String>>>().future,
      'Searching…',
      row: true,
    ),
    'finding nothing': ((_) async => const [], 'No results', row: false),
    'failing': (
      (_) async => throw StateError('offline'),
      'Couldn’t load results',
      row: true,
    ),
  };
  for (final MapEntry(key: name, value: (search, text, :row))
      in cases.entries) {
    testWidgets('a search $name opens onto one message', (tester) async {
      await tester.pumpWidget(_host(search));
      await tester.tap(find.byType(FieldTrigger));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(text), findsOneWidget);

      final context = tester.element(find.text(text));
      if (row) {
        final message = tester.getSize(
          find
              .ancestor(of: find.text(text), matching: find.byType(Container))
              .first,
        );
        expect(message.height, context.sizes.medium + 2 * AdminSpacing.xs);
      }
      final surface = tester.getRect(find.byType(PopoverMenuSurface));
      final box = tester.getRect(
        find.descendant(
          of: find.byType(ListboxMenu),
          matching: find.byType(TextField),
        ),
      );
      // The box, the message and their padding, nothing more.
      expect(
        surface.bottom - tester.getRect(find.text(text)).bottom,
        lessThan(box.height + 2 * AdminSpacing.xl),
      );
    });
  }
}
