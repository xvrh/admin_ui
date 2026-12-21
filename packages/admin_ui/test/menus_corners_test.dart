import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A popover menu's rows keep clear of its rounded corners: from its edge to
// a row's highlight is the menu radius less the highlight's, so the two
// corners are concentric, and never under 4.

/// Iris with a large menu radius: 22 around rows rounded to 14.
final _large = irisTheme.tokens.copyWith(
  radii: irisTheme.tokens.radii.copyWith(
    radiusSmall: 14,
    radius: 16,
    radiusMenu: 22,
  ),
);

Future<void> _open(
  WidgetTester tester,
  AdminTokens tokens,
  Widget Function(Widget Function(BuildContext, PopoverController) builder)
  menu,
) async {
  // A fresh tree, so a menu left open by an earlier pump starts closed.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(tokens),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SizedBox(
              width: 240,
              child: menu(
                (context, c) =>
                    TextButton(onPressed: c.toggle, child: const Text('Open')),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> _openMenu(
  WidgetTester tester,
  AdminTokens tokens, {
  Widget? header,
}) => _open(
  tester,
  tokens,
  (builder) => Menu(
    header: header,
    entries: [
      MenuItem('Profile', onSelect: () {}),
      MenuItem('Sign out', onSelect: () {}),
    ],
    builder: builder,
  ),
);

Rect _surface(WidgetTester tester) =>
    tester.getRect(find.byType(PopoverMenuSurface));

/// The highlight of the menu row labelled [label].
Rect _row(WidgetTester tester, String label) => tester.getRect(
  find
      .ancestor(of: find.text(label), matching: find.byType(DecoratedBox))
      .first,
);

/// The gaps from the surface's edges to the first row's highlight, on the
/// start, top and end, and to the last row's below it.
List<double> _gaps(WidgetTester tester, Rect first, Rect last) {
  final surface = _surface(tester);
  return [
    first.left - surface.left,
    first.top - surface.top,
    surface.right - first.right,
    surface.bottom - last.bottom,
  ];
}

void main() {
  group('a menu', () {
    testWidgets('under every shipped theme, its rows keep 4 from the edge', (
      tester,
    ) async {
      for (final theme in adminThemes) {
        await _openMenu(tester, theme.tokens);
        expect(
          _gaps(tester, _row(tester, 'Profile'), _row(tester, 'Sign out')),
          [4, 4, 4, 4],
          reason: theme.name,
        );
      }
    });

    testWidgets('under a large menu radius, its rows keep 8 from the edge', (
      tester,
    ) async {
      await _openMenu(tester, _large);
      expect(_gaps(tester, _row(tester, 'Profile'), _row(tester, 'Sign out')), [
        8,
        8,
        8,
        8,
      ]);
    });

    testWidgets('its header lines up with the rows\' labels and moves down '
        'as they move in', (tester) async {
      for (final (tokens, inset) in [(irisTheme.tokens, 4.0), (_large, 8.0)]) {
        await _openMenu(tester, tokens, header: const Text('jane@example.com'));
        final surface = _surface(tester);
        final header = tester.getRect(find.text('jane@example.com'));
        final label = tester.getRect(find.text('Profile'));
        expect(header.left, label.left);
        expect(label.left - surface.left, inset + 8);
        expect(header.top - surface.top, inset + 4);
      }
    });
  });

  group('a select', () {
    const options = [
      SelectOption(value: 'draft', label: 'Draft'),
      SelectOption(value: 'review', label: 'In review'),
    ];

    Rect option(WidgetTester tester, String label) => tester.getRect(
      find
          .ancestor(
            of: find.descendant(
              of: find.byType(PopoverMenuSurface),
              matching: find.text(label),
            ),
            matching: find.byType(Container),
          )
          .first,
    );

    testWidgets('its options keep the corners, their text where a '
        'trigger\'s is', (tester) async {
      for (final (tokens, inset) in [(irisTheme.tokens, 4.0), (_large, 8.0)]) {
        await _open(
          tester,
          tokens,
          (_) => Select<String>(
            options: options,
            value: null,
            onChanged: (_) {},
            hint: 'Open',
          ),
        );
        final first = option(tester, 'Draft');
        expect(_gaps(tester, first, option(tester, 'In review')), [
          inset,
          inset,
          inset,
          inset,
        ]);
        final text = tester.getRect(
          find.descendant(
            of: find.byType(PopoverMenuSurface),
            matching: find.text('Draft'),
          ),
        );
        expect(text.left - _surface(tester).left, tokens.sizes.fieldPaddingX);
      }
    });
  });
}
