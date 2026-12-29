import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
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

  group('a drag selects, and Ctrl+C or ⌘C copies,', () {
    /// Drags a mouse from the start of the text that holds [from] to the end
    /// of the one that holds [to], and says what the keys then copy.
    Future<String?> copy(WidgetTester tester, String from, String to) async {
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      Rect place(String text) =>
          tester.getRect(find.textContaining(text, findRichText: true).first);
      final start = place(from).topLeft + const Offset(1, 4);
      final end = place(to).bottomRight - const Offset(1, 4);
      final mouse = await tester.startGesture(start, kind: .mouse);
      for (var step = 1; step <= 40; step++) {
        await mouse.moveTo(Offset.lerp(start, end, step / 40)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await mouse.up();
      await tester.pumpAndSettle();
      final modifier = defaultTargetPlatform == .macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(modifier);
      await tester.pump();
      return copied;
    }

    const lines = [
      LogLine('Fetching the sources', prefix: '0.4 s'),
      LogLine('Building the site', prefix: '2.1 s'),
      LogLine('Published', prefix: '9.8 s', severity: .success),
    ];
    const log = SizedBox(width: 400, height: 200, child: LogView(lines: lines));

    final views = <String, (Widget, String, String, String)>{
      'the lines of a LogView': (
        log,
        'Fetching',
        'Building',
        'Fetching the sources\n2.1 s\tBuilding the site\n',
      ),
      'the rows of a JsonView': (
        const SizedBox(
          width: 400,
          child: JsonView(
            data: {'order': 1042, 'city': 'London', 'late': true},
          ),
        ),
        'order',
        'late',
        '"order": 1042,\n"city": "London",\n"late": true',
      ),
      'recovery codes': (
        SizedBox(
          width: 400,
          child: RecoveryCodesView(
            codes: const ['4F7Q-19KD', '8WZN-52RM'],
            onDone: () {},
          ),
        ),
        '4F7Q-19KD',
        '8WZN-52RM',
        '4F7Q-19KD\t8WZN-52RM',
      ),
      'a LogView in a themed part of the page': (
        SizedBox(
          width: 400,
          height: 300,
          child: AdminScope(
            tokens: defaultTokens,
            child: const Material(child: log),
          ),
        ),
        'Fetching',
        'Fetching',
        'Fetching the sources\n',
      ),
    };
    for (final MapEntry(key: name, value: (view, from, to, text))
        in views.entries) {
      for (final page in [true, false]) {
        testWidgets('$name${page ? '' : ', on a page that selects nothing'}', (
          tester,
        ) async {
          await tester.pumpWidget(
            _app(
              selectableText: page,
              page: Center(child: view),
            ),
          );
          await tester.pumpAndSettle();
          expect(await copy(tester, from, to), text);
        }, variant: const TargetPlatformVariant({.macOS, .windows}));
      }
    }

    testWidgets('a LogView in a dialog of a navigator inside the page', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          page: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => Material(
                child: Center(
                  child: Button(
                    'Output',
                    onPressed: () => showDialog<void>(
                      context: context,
                      useRootNavigator: false,
                      builder: (_) => const Center(child: Material(child: log)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Output'));
      await tester.pumpAndSettle();
      expect(await copy(tester, 'Building', 'Building'), 'Building the site\n');
    }, variant: const TargetPlatformVariant({.macOS, .windows}));
  });
}
