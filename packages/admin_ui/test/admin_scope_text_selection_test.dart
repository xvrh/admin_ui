import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({bool selectableText = true, required Widget page}) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: AdminScope(
    selectableText: selectableText,
    child: Material(child: page),
  ),
);

Finder _areasAround(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byType(TextSelectionArea),
);

/// A page with its text and a button that opens [open] from below the scope.
class _Page extends StatefulWidget {
  final Future<void> Function(BuildContext context)? open;

  const _Page({this.open});

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  var _presses = 0;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    children: [
      const Text('Order 1042 shipped on Monday'),
      Button(
        'Ship',
        onPressed: () {
          setState(() => _presses++);
          widget.open?.call(context);
        },
      ),
      Text('Shipped $_presses times'),
    ],
  );
}

Future<void> _slide(WidgetTester tester, Finder finder, int distance) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(finder));
  await mouse.down(tester.getCenter(finder));
  for (var moved = 0; moved < distance; moved++) {
    await mouse.moveBy(const Offset(1, 0));
  }
  await mouse.up();
  await mouse.removePointer();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the page selects its text, and a click that slides on it is '
      'still a click', (tester) async {
    await tester.pumpWidget(_app(page: const _Page()));
    expect(_areasAround('Order 1042 shipped on Monday'), findsOneWidget);

    await _slide(tester, find.text('Ship'), 10);
    expect(find.text('Shipped 1 times'), findsOneWidget);
  });

  testWidgets('selectableText: false leaves the page out of any area', (
    tester,
  ) async {
    await tester.pumpWidget(_app(selectableText: false, page: const _Page()));
    expect(find.text('Order 1042 shipped on Monday'), findsOneWidget);
    expect(_areasAround('Order 1042 shipped on Monday'), findsNothing);
  });

  testWidgets('the page keeps its state when the choice changes', (
    tester,
  ) async {
    await tester.pumpWidget(_app(page: const _Page()));
    await tester.tap(find.text('Ship'));
    await tester.pump();
    expect(find.text('Shipped 1 times'), findsOneWidget);

    await tester.pumpWidget(_app(selectableText: false, page: const _Page()));
    expect(_areasAround('Shipped 1 times'), findsNothing);

    await tester.pumpWidget(_app(page: const _Page()));
    expect(_areasAround('Shipped 1 times'), findsOneWidget);
  });

  final opens = <String, Future<void> Function(BuildContext)>{
    'on the anchor': (context) =>
        ModalAnchor.of(context)
            .show<void>(builder: (_) => const Text('In the modal')),
    'through showModal': (context) =>
        showModal<void>(context, builder: (_) => const Text('In the modal')),
    'through showSideSheet': (context) => showSideSheet<void>(
      context,
      builder: (_) => const Text('In the modal'),
    ),
  };
  for (final MapEntry(key: how, value: open) in opens.entries) {
    group('a modal opened $how', () {
      testWidgets('selects its text in an area of its own', (tester) async {
        await tester.pumpWidget(_app(page: _Page(open: open)));
        await tester.tap(find.text('Ship'));
        await tester.pumpAndSettle();
        expect(find.text('In the modal'), findsOneWidget);
        expect(_areasAround('In the modal'), findsOneWidget);
        expect(
          find.descendant(
            of: _areasAround('In the modal'),
            matching: find.text('Order 1042 shipped on Monday'),
          ),
          findsNothing,
        );
      });

      testWidgets('follows the page where it selects nothing', (tester) async {
        await tester.pumpWidget(
          _app(selectableText: false, page: _Page(open: open)),
        );
        await tester.tap(find.text('Ship'));
        await tester.pumpAndSettle();
        expect(find.text('In the modal'), findsOneWidget);
        expect(_areasAround('In the modal'), findsNothing);
      });
    });
  }
}
