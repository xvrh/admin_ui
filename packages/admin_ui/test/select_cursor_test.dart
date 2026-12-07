import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _fruits = [
  SelectOption(value: 'apple', label: 'Apple'),
  SelectOption(value: 'pear', label: 'Pear'),
  SelectOption(value: 'plum', label: 'Plum'),
];

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 40),
        child: SizedBox(width: 300, child: child),
      ),
    ),
  ),
);

Widget _live({
  bool readOnly = false,
  bool enabled = true,
  bool searchable = false,
}) {
  String? value = 'apple';
  return StatefulBuilder(
    builder: (context, setState) => Select<String>(
      value: value,
      options: _fruits,
      readOnly: readOnly,
      enabled: enabled,
      searchable: searchable,
      onChanged: (v) => setState(() => value = v),
    ),
  );
}

final _button = find.byType(FieldTrigger);

Future<TestGesture> _mouseOverButton(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: tester.getCenter(_button));
  await tester.pump();
  return mouse;
}

MouseCursor? _cursor() =>
    RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

void main() {
  testWidgets('the button shows the hand, closed and open', (tester) async {
    await tester.pumpWidget(_host(_live(searchable: true)));
    final mouse = await _mouseOverButton(tester);
    expect(_cursor(), SystemMouseCursors.click);

    await mouse.down(tester.getCenter(_button));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('Pear'), findsOneWidget);
    expect(_cursor(), SystemMouseCursors.click);

    // Typing goes into the filter box, which shows the I-beam.
    final box = find.descendant(
      of: find.byType(ListboxMenu),
      matching: find.byType(TextField),
    );
    await mouse.moveTo(tester.getCenter(box));
    await tester.pump();
    expect(_cursor(), SystemMouseCursors.text);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Pear'), findsNothing);
    await mouse.moveTo(tester.getCenter(_button));
    await tester.pump();
    expect(_cursor(), SystemMouseCursors.click);
  });

  testWidgets('a read-only select shows the arrow over its value', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_live(readOnly: true)));
    await _mouseOverButton(tester);
    expect(_cursor(), SystemMouseCursors.basic);
  });

  testWidgets('a disabled select shows the arrow', (tester) async {
    await tester.pumpWidget(_host(_live(enabled: false)));
    await _mouseOverButton(tester);
    expect(_cursor(), SystemMouseCursors.basic);
  });
}
