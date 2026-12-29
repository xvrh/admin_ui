@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// A target with an address has an `<a>` under it while the mouse is over it.
// The browser follows it on the clicks that open a link elsewhere, and
// Flutter hears of the plain ones. The clicks here are sent to the element by
// hand, after the press Flutter sees, as a browser sends them. Run with
// `fvm flutter test --platform chrome test/browser`.

final _uri = Uri.parse('/orders/2');

/// What the app was asked to do.
final _done = <String>[];

/// The addresses the kit opened itself, in place of the browser.
final _opened = <String>[];

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(irisTheme.tokens),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 700, height: 500, child: child),
        ),
      ),
    ),
  );
  // The browser's answer to what the app told it comes with a timer.
  await tester.pump(const Duration(milliseconds: 1));
}

Widget _target({bool link = true}) => Tappable(
  onTap: () => _done.add('open'),
  uri: link ? _uri : null,
  child: SizedBox(
    height: 60,
    child: Row(
      children: [
        const Text('Order 2'),
        const Spacer(),
        ExcludeFocus(
          child: TextLink('Approve', onPressed: () => _done.add('approve')),
        ),
      ],
    ),
  ),
);

Widget _table({List<MenuEntry> Function(int row)? rowMenu}) =>
    CollectionTable<int>(
      rows: const [1, 2, 3],
      rowKey: (r) => r,
      columns: [
        TableColumn(label: 'Name', flex: 1, cell: (r) => Text('Order $r')),
        TableColumn(
          label: 'Do',
          flex: 1,
          cell: (r) =>
              TextLink('Approve $r', onPressed: () => _done.add('approve $r')),
        ),
      ],
      onRowTap: (r) => _done.add('open $r'),
      rowUri: (r) => Uri.parse('/orders/$r'),
      rowMenu: rowMenu,
    );

final _element = find.byType(HtmlElementView);

/// The `<a>` under the mouse.
web.HTMLAnchorElement _link(WidgetTester tester) {
  final surface = tester.widget<PlatformViewSurface>(
    find.descendant(of: _element, matching: find.byType(PlatformViewSurface)),
  );
  return ui_web.platformViewRegistry.getViewById(surface.controller.viewId)
      as web.HTMLAnchorElement;
}

/// Whether the browser would follow the link on this click. It does not here.
bool _follows(
  web.Element element, {
  int button = 0,
  bool ctrl = false,
  bool shift = false,
  bool meta = false,
}) {
  bool? followed;
  final type = button == 0 ? 'click' : 'auxclick';
  final listener = ((web.Event event) {
    followed = !event.defaultPrevented;
    event.preventDefault();
  }).toJS;
  // After the kit's own.
  element.addEventListener(type, listener);
  element.dispatchEvent(
    web.MouseEvent(
      type,
      web.MouseEventInit(
        bubbles: true,
        cancelable: true,
        button: button,
        ctrlKey: ctrl,
        shiftKey: shift,
        metaKey: meta,
      ),
    ),
  );
  element.removeEventListener(type, listener);
  return followed!;
}

Future<TestGesture> _hover(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(780, 590));
  addTearDown(mouse.removePointer);
  await _moveTo(tester, mouse, tester.getCenter(target));
  return mouse;
}

Future<void> _moveTo(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await tester.pump();
  // The browser's element comes in the browser's own time.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
  await tester.pumpAndSettle();
}

/// A click as the browser reports it: the press to Flutter, then its own to
/// the link, when [browser] sends one. Returns whether it follows the link.
Future<bool?> _click(
  WidgetTester tester,
  Finder target, {
  LogicalKeyboardKey? key,
  int buttons = kPrimaryButton,
  bool browser = true,
}) async {
  if (_element.evaluate().isEmpty) await _hover(tester, target);
  if (key != null) await tester.sendKeyDownEvent(key);
  web.window.dispatchEvent(web.PointerEvent('pointerdown'));
  final press = await tester.startGesture(
    tester.getCenter(target),
    kind: PointerDeviceKind.mouse,
    buttons: buttons,
  );
  await press.up();
  final follows = browser
      ? _follows(
          _link(tester),
          button: buttons == kMiddleMouseButton ? 1 : 0,
          ctrl: key == LogicalKeyboardKey.controlLeft,
          shift: key == LogicalKeyboardKey.shiftLeft,
          meta: key == LogicalKeyboardKey.metaLeft,
        )
      : null;
  if (key != null) await tester.sendKeyUpEvent(key);
  await tester.pumpAndSettle();
  // The kit waits for the browser's click with a timer.
  await tester.pump(const Duration(milliseconds: 1));
  return follows;
}

/// A browser on Windows unless [platform] says, whatever runs the tests: the
/// key that opens another tab depends on it.
void _test(
  String name,
  WidgetTesterCallback body, {
  TargetPlatform platform = TargetPlatform.windows,
}) => testWidgets(name, body, variant: TargetPlatformVariant.only(platform));

void main() {
  setUpAll(() {
    // Flutter's test environment, but for its deaf ear to platform messages,
    // which would leave an HtmlElementView with no element.
    ui_web.TestEnvironment.setUp(
      const ui_web.TestEnvironment(
        forceTestFonts: true,
        disableFontFallbacks: true,
        keepSemanticsDisabledOnUpdate: true,
        defaultToTestUrlStrategy: true,
      ),
    );
    ui_web.urlStrategy = const ui_web.HashUrlStrategy();
    // The kit opens an address with a click on an `<a>` of no page.
    final link = globalContext['HTMLAnchorElement']! as JSObject;
    final prototype = link['prototype']! as JSObject;
    prototype['dispatchEvent'] = ((web.HTMLAnchorElement self, web.Event e) {
      if (self.isConnected || self.target != '_blank') {
        final target = globalContext['EventTarget']! as JSObject;
        final dispatch =
            (target['prototype']! as JSObject)['dispatchEvent']! as JSFunction;
        return dispatch.callAsFunction(self, e);
      }
      _opened.add(self.href);
      return true.toJS;
    }).toJSCaptureThis;
  });

  setUp(() {
    _done.clear();
    _opened.clear();
  });

  const ctrl = LogicalKeyboardKey.controlLeft;
  const shift = LogicalKeyboardKey.shiftLeft;
  const meta = LogicalKeyboardKey.metaLeft;
  final order = find.text('Order 2');

  _test('a link lies under the mouse alone, with the address in full', (
    tester,
  ) async {
    await _pump(tester, _table());
    expect(_element, findsNothing);

    final mouse = await _hover(tester, order);
    expect(_element, findsOneWidget);
    final link = _link(tester);
    expect(link.href, startsWith(web.window.location.origin));
    expect(link.href, endsWith('#/orders/2'));
    expect(link.tabIndex, -1);

    await _moveTo(tester, mouse, tester.getCenter(find.text('Order 3')));
    expect(_element, findsOneWidget);
    expect(_link(tester).href, endsWith('#/orders/3'));

    await _moveTo(tester, mouse, const Offset(780, 590));
    expect(_element, findsNothing);
  });

  _test('no address, no link', (tester) async {
    await _pump(tester, _target(link: false));
    await _hover(tester, order);
    expect(_element, findsNothing);
  });

  _test('a plain click is the app\'s', (tester) async {
    await _pump(tester, _target());
    expect(await _click(tester, order), isFalse);
    expect(_done, ['open']);
    expect(_opened, isEmpty);
  });

  for (final (name, key) in [('Ctrl', ctrl), ('Shift', shift)]) {
    _test('$name and a click is the browser\'s', (tester) async {
      await _pump(tester, _target());
      expect(await _click(tester, order, key: key), isTrue);
      expect(_done, isEmpty);
      expect(_opened, isEmpty);
      expect(await _click(tester, order), isFalse);
      expect(_done, ['open']);
    });
  }

  _test('on a Mac it is ⌘, and Ctrl and a click is a right-click', (
    tester,
  ) async {
    await _pump(tester, _target());
    expect(await _click(tester, order, key: meta), isTrue);
    expect(await _click(tester, order, key: ctrl), isFalse);
    expect(_done, isEmpty);
    expect(_opened, isEmpty);
  }, platform: TargetPlatform.macOS);

  _test('a middle click is the browser\'s', (tester) async {
    await _pump(tester, _target());
    expect(await _click(tester, order, buttons: kMiddleMouseButton), isTrue);
    expect(_done, isEmpty);
    expect(_opened, isEmpty);
  });

  _test('the kit opens a link the browser was not given', (tester) async {
    await _pump(tester, _target());
    await _click(tester, order, key: ctrl, browser: false);
    await _click(tester, order, buttons: kMiddleMouseButton, browser: false);
    expect(_done, isEmpty);
    expect(_opened, [endsWith('#/orders/2'), endsWith('#/orders/2')]);
  });

  _test('a control inside keeps its clicks, whatever key is held', (
    tester,
  ) async {
    await _pump(tester, _target());
    final approve = find.text('Approve');
    expect(await _click(tester, approve), isFalse);
    expect(await _click(tester, approve, key: ctrl), isFalse);
    expect(await _click(tester, approve, key: shift), isFalse);
    expect(await _click(tester, approve, buttons: kMiddleMouseButton), isFalse);
    expect(_done, ['approve', 'approve', 'approve']);
    expect(_opened, isEmpty);
  });

  _test('a table\'s row is a link, but for the button in it', (tester) async {
    await _pump(tester, _table());
    expect(await _click(tester, order), isFalse);
    expect(_done, ['open 2']);
    expect(await _click(tester, order, key: ctrl), isTrue);
    expect(_done, ['open 2']);
  });

  _test('a button in a table\'s row keeps its clicks', (tester) async {
    await _pump(tester, _table());
    final approve = find.text('Approve 2');
    expect(await _click(tester, approve, key: ctrl), isFalse);
    expect(_done, ['approve 2']);
    expect(_opened, isEmpty);
  });

  _test('the box of a card that is a link only ticks it', (tester) async {
    await _pump(
      tester,
      CollectionCards<int>(
        rows: const [2],
        rowKey: (r) => r,
        cardBuilder: (_, r) =>
            SizedBox(height: 90, child: Center(child: Text('Order $r'))),
        onCardTap: (r) => _done.add('open $r'),
        cardUri: (_) => _uri,
        selected: const {},
        onSelectionChanged: (keys) => _done.add('tick $keys'),
      ),
    );
    expect(await _click(tester, order, key: ctrl), isTrue);
    expect(_done, isEmpty);
    expect(await _click(tester, find.byType(Check), key: ctrl), isFalse);
    expect(_done, ['tick {2}']);
    expect(_opened, isEmpty);
  });

  _test('Ctrl+Enter opens the focused link in another tab', (tester) async {
    await _pump(
      tester,
      Column(
        children: [
          _target(),
          Expanded(child: _table()),
        ],
      ),
    );
    Future<void> ctrlEnter() async {
      await tester.sendKeyDownEvent(ctrl);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(ctrl);
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await ctrlEnter();
    expect(_opened, [endsWith('#/orders/2')]);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await ctrlEnter();
    expect(_opened.last, endsWith('#/orders/3'));
    expect(_done, isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(_done, ['open 3']);
    expect(_opened, hasLength(2));
  });

  _test('a row menu starts with what the browser\'s would offer', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await _pump(
      tester,
      _table(rowMenu: (r) => [MenuItem('Archive', onSelect: () {})]),
    );
    Future<void> choose(String entry) async {
      await tester.tapAt(tester.getCenter(order), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Archive'), findsOneWidget);
      await tester.tap(find.text(entry));
      await tester.pumpAndSettle();
    }

    await choose('Open in new tab');
    expect(_opened, [endsWith('#/orders/2')]);
    await choose('Copy link');
    expect(copied, _opened.single);
    expect(_done, isEmpty);
  });

  _test('a right-click on a row that is a link opens the browser\'s menu, '
      'unless the row has one', (tester) async {
    final view = web.document.querySelector('flutter-view')!;
    bool opens(Offset at) {
      final box = view.getBoundingClientRect();
      web.window.dispatchEvent(web.PointerEvent('pointerdown'));
      return view.dispatchEvent(
        web.PointerEvent(
          'contextmenu',
          web.PointerEventInit(
            bubbles: true,
            cancelable: true,
            pointerType: 'mouse',
            clientX: (box.left + at.dx).round(),
            clientY: (box.top + at.dy).round(),
          ),
        ),
      );
    }

    await _pump(tester, _table());
    final at = tester.getCenter(order);
    final mouse = await _hover(tester, order);
    expect(_element, findsOneWidget);
    expect(opens(at), isTrue);

    await _pump(
      tester,
      _table(rowMenu: (_) => [MenuItem('Archive', onSelect: () {})]),
    );
    await _moveTo(tester, mouse, at + const Offset(1, 0));
    expect(_element, findsOneWidget);
    expect(opens(at), isFalse);
  });

  // With the browser's accessibility tree on, a node with a `linkUrl` is an
  // `<a>` over the page, and one it holds is an element inside it.
  _test('the link of a semantics node leaves a plain click to Flutter', (
    tester,
  ) async {
    await _pump(tester, _target());
    final link = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = '#/orders/2'
      ..setAttribute('flt-semantics-identifier', 'admin_ui-link')
      ..setAttribute('flt-tappable', '');
    final button = web.document.createElement('span')
      ..setAttribute('flt-tappable', '');
    link.append(button);
    final other = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = '#/orders/3';
    web.document.body!
      ..append(link)
      ..append(other);
    addTearDown(() {
      link.remove();
      other.remove();
    });

    expect(_follows(link), isFalse);
    expect(_follows(link, ctrl: true), isTrue);
    expect(_follows(link, button: 1), isTrue);
    expect(_follows(button, ctrl: true), isFalse);
    expect(_follows(other), isTrue, reason: 'an app\'s own link is its own');
  });
}
