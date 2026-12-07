import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// An outlined tag is neutral, or drawn in the accent it is given.

const _accent = Color(0xFFF59E0B);

Future<AdminPalette> _pump(WidgetTester tester, Widget tag) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      themeAnimationDuration: Duration.zero,
      home: Scaffold(body: Center(child: tag)),
    ),
  );
  return defaultTokens.palette;
}

Container _pill(WidgetTester tester) => tester.widget<Container>(
  find.descendant(of: find.byType(Tag), matching: find.byType(Container)).first,
);

Color? _border(WidgetTester tester) =>
    ((_pill(tester).foregroundDecoration! as BoxDecoration).border! as Border)
        .top
        .color;

Color? _fill(WidgetTester tester) =>
    (_pill(tester).decoration! as BoxDecoration).color;

Color? _label(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!.color;

void main() {
  testWidgets('without a colour, an outline keeps the token border', (
    tester,
  ) async {
    final colors = await _pump(
      tester,
      const Tag('EN', variant: TagVariant.outline),
    );
    expect(_border(tester), colors.border);
    expect(_fill(tester), colors.surface);
    expect(_label(tester, 'EN'), colors.foregroundSecondary);
  });

  testWidgets("given a colour, the border is that colour and the label "
      'reads on the surface', (tester) async {
    final colors = await _pump(
      tester,
      const Tag(
        'Alert 1',
        color: _accent,
        variant: TagVariant.outline,
        icon: Icons.notifications_none,
      ),
    );
    expect(_border(tester), _accent);
    expect(_fill(tester), colors.surface);
    final label = _label(tester, 'Alert 1')!;
    expect(label, colors.readableOn(_accent, surfaces: [colors.surface]));
    expect(contrastRatio(label, colors.surface), greaterThanOrEqualTo(4.5));
    expect(
      tester.widget<Icon>(find.byIcon(Icons.notifications_none)).color,
      label,
    );
  });

  testWidgets("given a severity, the border is the severity's accent", (
    tester,
  ) async {
    await _pump(
      tester,
      const Tag(
        'Urgent',
        severity: Severity.danger,
        variant: TagVariant.outline,
      ),
    );
    final context = tester.element(find.byType(Tag));
    expect(_border(tester), severityStyleOf(context, Severity.danger).accent);
  });

  testWidgets('a coloured outline is the size of a soft tag', (tester) async {
    await _pump(
      tester,
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tag('Same', color: _accent),
          Tag('Same', color: _accent, variant: TagVariant.outline),
        ],
      ),
    );
    final sizes = tester
        .widgetList(find.byType(Tag))
        .map((tag) => tester.getSize(find.byWidget(tag)));
    expect(sizes.first, sizes.last);
  });
}
