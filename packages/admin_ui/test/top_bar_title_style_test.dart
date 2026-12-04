import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A top bar whose title names where the person works, in a quieter style.

void main() {
  Future<BuildContext> pump(WidgetTester tester, {TextStyle? style}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Shell(
          topBar: TopBar(title: 'North Clinic', titleStyle: style),
          child: const SizedBox(),
        ),
      ),
    );
    return tester.element(find.text('North Clinic'));
  }

  TextStyle styleOf(WidgetTester tester) =>
      tester.widget<Text>(find.text('North Clinic')).style!;

  testWidgets('without one, the title is a heading', (tester) async {
    final context = await pump(tester);
    expect(styleOf(tester).fontSize, context.type.heading.fontSize);
  });

  testWidgets('its own style, over the heading', (tester) async {
    final context = await pump(
      tester,
      style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
    );
    expect(styleOf(tester).fontSize, 13);
    expect(styleOf(tester).color, const Color(0xFF6B7280));
    expect(
      styleOf(tester).fontWeight,
      context.type.heading.fontWeight,
      reason: 'what it does not set stays the heading\'s',
    );
  });
}
