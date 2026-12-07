import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _fruits = [
  ComboboxOption('apple', 'Apple'),
  ComboboxOption('pear', 'Pear'),
  ComboboxOption('plum', 'Plum'),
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

Widget _live({bool readOnly = false, bool enabled = true}) {
  String? value = 'apple';
  return StatefulBuilder(
    builder: (context, setState) => Combobox<String>(
      value: value,
      options: _fruits,
      readOnly: readOnly,
      enabled: enabled,
      onChanged: (v) => setState(() => value = v),
    ),
  );
}

Future<TestGesture> _mouseOverField(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: tester.getCenter(find.byType(TextField)));
  await tester.pump();
  return mouse;
}

MouseCursor? _cursor() =>
    RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

void main() {
  testWidgets('a closed combobox shows the hand, an open one the I-beam', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_live()));
    final mouse = await _mouseOverField(tester);
    expect(_cursor(), SystemMouseCursors.click);

    await mouse.down(tester.getCenter(find.byType(TextField)));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('Pear'), findsOneWidget);
    expect(_cursor(), SystemMouseCursors.text);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Pear'), findsNothing);
    expect(_cursor(), SystemMouseCursors.click);
  });

  testWidgets('a read-only combobox keeps the I-beam over its value', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_live(readOnly: true)));
    await _mouseOverField(tester);
    expect(_cursor(), SystemMouseCursors.text);
  });

  testWidgets('a disabled combobox keeps the arrow', (tester) async {
    await tester.pumpWidget(_host(_live(enabled: false)));
    await _mouseOverField(tester);
    expect(_cursor(), SystemMouseCursors.basic);
  });
}
