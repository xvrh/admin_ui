import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(40),
      child: SizedBox(width: 400, child: child),
    ),
  ),
);

Widget _field({int count = 0}) => FieldShell(
  label: 'Title',
  comments: CommentFieldButton(count: count, onTap: () {}, addOnHover: true),
  child: const TextField(),
);

double _opacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byType(IconAction),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .opacity;

void main() {
  testWidgets('with no threads, the button shows while the field is hovered '
      'or focused', (tester) async {
    await tester.pumpWidget(_host(_field()));
    expect(_opacity(tester), 0);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(TextField)));
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1);

    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(_opacity(tester), 0);

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1, reason: 'focus in the field');
  });

  testWidgets('a count always shows', (tester) async {
    await tester.pumpWidget(_host(_field(count: 3)));
    expect(find.text('3'), findsOneWidget);
    expect(find.byType(AnimatedOpacity), findsNothing);
  });

  testWidgets('outside a field, the button always shows', (tester) async {
    await tester.pumpWidget(
      _host(CommentFieldButton(count: 0, onTap: () {}, addOnHover: true)),
    );
    expect(_opacity(tester), 1);
  });
}
