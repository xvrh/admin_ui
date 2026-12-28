@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// The browser's own right-click menu: closed where the kit opens one, and
// open, with its Copy, everywhere else. Run with
// `fvm flutter test --platform chrome test/browser`.

const _desktop = TargetPlatformVariant({.macOS, .windows});

/// What a right-click opened of the kit's: a row's menu, a region's, a tab's.
final _menu = find.byType(PopoverMenuSurface);

/// The Cut, Copy and Paste that Flutter draws for a text field.
final _fieldMenu = find.byType(AdaptiveTextSelectionToolbar);

/// The element under the page's text that the browser copies from: without
/// it, a right-click on a word selects nothing for the browser's Copy.
final _copied = find.descendant(
  of: find.byType(TextSelectionArea),
  matching: find.byType(HtmlElementView),
);

web.Element get _view => web.document.querySelector('flutter-view')!;

/// Has the browser tell the page that it is about to open its menu at [at],
/// or for a key, and says whether the page leaves it to.
bool _browserOpens(Offset at, {bool key = false, web.Element? view}) {
  view ??= _view;
  final box = view.getBoundingClientRect();
  final event = web.PointerEvent(
    'contextmenu',
    web.PointerEventInit(
      bubbles: true,
      cancelable: true,
      composed: true,
      button: key ? 0 : 2,
      pointerType: key ? '' : 'mouse',
      clientX: (box.left + at.dx).round(),
      clientY: (box.top + at.dy).round(),
    ),
  );
  view.dispatchEvent(event);
  return !event.defaultPrevented;
}

/// Right-clicks with a mouse that is at [at] already, with Control and the
/// main button if [control], and says whether the browser opens its menu too:
/// it asks as the button goes down on a Mac, and as it comes up on Windows.
Future<bool> _rightPress(
  WidgetTester tester,
  Offset at, {
  bool control = false,
}) async {
  final mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
    buttons: control ? kPrimaryButton : kSecondaryMouseButton,
  );
  if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  web.window.dispatchEvent(web.PointerEvent('pointerdown'));
  await mouse.down(at);
  final onPress = defaultTargetPlatform == TargetPlatform.macOS;
  var opens = onPress && _browserOpens(at);
  await mouse.up();
  if (!onPress) opens = _browserOpens(at);
  if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
  return opens;
}

/// A mouse at [at].
Future<TestGesture> _mouseAt(WidgetTester tester, Offset at) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: at);
  await tester.pumpAndSettle();
  return mouse;
}

/// Brings a mouse to [at], right-clicks there as [_rightPress] does, and
/// takes the mouse away.
Future<bool> _rightClick(
  WidgetTester tester,
  Offset at, {
  bool control = false,
}) async {
  final mouse = await _mouseAt(tester, at);
  final opens = await _rightPress(tester, at, control: control);
  await mouse.removePointer();
  await tester.pumpAndSettle();
  return opens;
}

/// What the browser does with its menu while the app has it off.
final _refuse = ((web.Event event) => event.preventDefault()).toJS;

/// Every turn of the switch that takes the browser's menu from the page.
final _switched = <String>[];

Future<void> _pump(WidgetTester tester, Widget app) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemChannels.platform_views,
    (_) async => null,
  );
  // The engine's own part, which a test does not reach.
  messenger.setMockMethodCallHandler(SystemChannels.contextMenu, (call) async {
    _switched.add(call.method);
    call.method == 'disableContextMenu'
        ? _view.addEventListener('contextmenu', _refuse)
        : _view.removeEventListener('contextmenu', _refuse);
    return null;
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      localizationsDelegates: const AdminLanguages([adminEn]).delegates,
      home: app,
    ),
  );
  await tester.pumpAndSettle();
}

/// A list, and the page that a click in it opens. The [AdminScope] is built
/// again with each, as under a router that builds the whole frame.
class const _App({
  required final Widget Function(ValueChanged<String> open) list,
}) extends StatefulWidget {
  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  String? _open;

  @override
  Widget build(BuildContext context) => AdminScope(
    child: Scaffold(
      body: switch (_open) {
        null => widget.list((name) => setState(() => _open = name)),
        final open => Center(child: Text('Parcel of $open')),
      },
    ),
  );
}

const _names = ['Fern', 'Ivy', 'Moss'];

/// Rows with a menu, but for the last, whose second column is [second].
Widget _table({
  ValueChanged<String>? open,
  Widget Function(String name)? second,
  bool sliver = false,
}) {
  final columns = [
    const TableColumn<String>(label: 'Name', cell: Text.new),
    TableColumn<String>(
      label: 'Note',
      cell: second ?? (name) => Text('Note on $name'),
    ),
  ];
  List<MenuEntry> menu(String name) => [
    if (name != _names.last) MenuItem('Archive $name', onSelect: () {}),
  ];
  return sliver
      ? CustomScrollView(
          slivers: [
            SliverCollectionTable<String>(
              rows: _names,
              rowKey: (name) => name,
              onRowTap: open,
              rowMenu: menu,
              columns: columns,
            ),
          ],
        )
      : CollectionTable<String>(
          rows: _names,
          rowKey: (name) => name,
          onRowTap: open,
          rowMenu: menu,
          columns: columns,
        );
}

void main() {
  setUp(_switched.clear);

  for (final (name, list) in <(String, Widget Function(ValueChanged<String>))>[
    ('a table', (open) => _table(open: open)),
    ('a table in a page', (open) => _table(open: open, sliver: true)),
    (
      'a region',
      (open) => ContextMenuRegion(
        entries: (_) => [MenuItem('Archive', onSelect: () {})],
        child: Button('Ivy', onPressed: () => open('Ivy')),
      ),
    ),
  ]) {
    testWidgets('a click in $name leaves the next page its Copy', (
      tester,
    ) async {
      await _pump(tester, _App(list: list));
      expect(_copied, findsOneWidget);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      final row = tester.getCenter(find.text('Ivy'));
      await mouse.moveTo(row);
      await tester.pumpAndSettle();
      await mouse.down(row);
      await mouse.up();
      await tester.pumpAndSettle();
      await mouse.removePointer();

      final word = tester.getCenter(find.text('Parcel of Ivy'));
      expect(_copied, findsOneWidget);
      expect(await _rightClick(tester, word), isTrue);
      expect(_switched, isEmpty);
    }, variant: _desktop);
  }

  for (final (name, menu) in <(String, Widget Function())>[
    ('a row', _table),
    ('a row of a table in a page', () => _table(sliver: true)),
    (
      'a region',
      () => ContextMenuRegion(
        entries: (_) => [MenuItem('Archive', onSelect: () {})],
        child: const Center(child: Text('Ivy')),
      ),
    ),
    (
      'a tab',
      () => Tabs(
        tabs: [
          TabItem('Ivy', menu: [MenuItem('Archive', onSelect: () {})]),
        ],
        selected: 0,
        onChanged: (_) {},
      ),
    ),
  ]) {
    testWidgets('a right-click on $name opens its menu alone', (tester) async {
      await _pump(tester, AdminScope(child: Scaffold(body: menu())));
      final at = tester.getCenter(find.text('Ivy'));
      // Twice, as the first menu is still open.
      for (var i = 0; i < 2; i++) {
        expect(await _rightClick(tester, at), isFalse);
        expect(_menu, findsOneWidget);
        // A browser that is slow to ask still finds it open.
        expect(_browserOpens(at), isFalse);
      }
    }, variant: _desktop);
  }

  testWidgets('a click on a region reaches what holds it, and not what is '
      'behind', (tester) async {
    final clicked = <String>[];
    await _pump(
      tester,
      Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => clicked.add('behind'),
          ),
          GestureDetector(
            onTap: () => clicked.add('holder'),
            child: ContextMenuRegion(
              entries: (_) => [MenuItem('Archive', onSelect: () {})],
              child: const ColoredBox(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    await tester.tapAt(const Offset(200, 200), kind: PointerDeviceKind.mouse);
    expect(clicked, ['holder']);
  }, variant: _desktop);

  testWidgets('the menu key opens a row\'s menu alone', (tester) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: Column(
            children: [
              const Text('Loose words'),
              Expanded(child: _table()),
            ],
          ),
        ),
      ),
    );
    final loose = tester.getCenter(find.text('Loose words'));
    final row = tester.getCenter(find.text('Ivy'));

    // The engine hears a key as the page does, before the kit: a test does
    // not reach it either.
    var key = LogicalKeyboardKey.contextMenu;
    late Future<bool> heard;
    final engine = ((web.Event event) {
      heard = tester.sendKeyDownEvent(key);
    }).toJS;
    web.window.addEventListener('keydown', engine, true.toJS);
    addTearDown(
      () => web.window.removeEventListener('keydown', engine, true.toJS),
    );
    Future<void> press(LogicalKeyboardKey pressed) async {
      key = pressed;
      web.window.dispatchEvent(web.KeyboardEvent('keydown'));
      await heard;
      await tester.pumpAndSettle();
      await tester.sendKeyUpEvent(pressed);
    }

    // On Windows the browser asks as the key comes up, wherever the pointer
    // is. The second time follows a right-click, whose menu is the same.
    expect(await _rightClick(tester, row), isFalse);
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_menu, findsNothing);
      await press(LogicalKeyboardKey.contextMenu);
      expect(find.text('Archive Ivy'), findsOneWidget);
      expect(_browserOpens(loose, key: true), isFalse);
    }

    // The key after it is another's.
    await press(LogicalKeyboardKey.escape);
    expect(_menu, findsNothing);
    expect(_browserOpens(loose, key: true), isTrue);
  }, variant: _desktop);

  testWidgets('the browser\'s menu opens where the kit has none', (
    tester,
  ) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: Stack(
            children: [
              _table(),
              // Over the rows, to their right.
              const Positioned(
                top: 0,
                right: 0,
                bottom: 0,
                width: 100,
                child: ColoredBox(color: Colors.white, child: Text('Terms')),
              ),
            ],
          ),
        ),
      ),
    );
    for (final text in ['Note', 'Moss', 'Note on Moss']) {
      final at = tester.getCenter(find.text(text));
      expect(await _rightClick(tester, at), isTrue, reason: text);
      expect(_menu, findsNothing);
    }

    final over = Offset(780, tester.getCenter(find.text('Ivy')).dy);
    expect(await _rightClick(tester, over), isTrue);
    expect(_menu, findsNothing);
    expect(_switched, isEmpty);
  }, variant: _desktop);

  testWidgets('the browser\'s menu opens in a region with no entries, and over '
      'an HTML element in one', (tester) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: Column(
            children: [
              ContextMenuRegion(
                entries: (_) => const [],
                child: const Text('Nothing to do'),
              ),
              ContextMenuRegion(
                entries: (_) => [MenuItem('Archive', onSelect: () {})],
                child: Row(
                  children: [
                    const Text('Map of Ivy'),
                    SizedBox.square(
                      dimension: 100,
                      child: HtmlElementView.fromTagName(tagName: 'div'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final empty = tester.getCenter(find.text('Nothing to do'));
    expect(await _rightClick(tester, empty), isTrue);
    expect(_menu, findsNothing);

    final region = find.byType(ContextMenuRegion).last;
    final element = tester.getCenter(
      find.descendant(of: region, matching: find.byType(HtmlElementView)),
    );
    expect(await _rightClick(tester, element), isTrue);
    expect(_menu, findsNothing);
    final beside = tester.getCenter(find.text('Map of Ivy'));
    expect(await _rightClick(tester, beside), isFalse);
    expect(_menu, findsOneWidget);
  }, variant: _desktop);

  testWidgets('a right-click on an open menu opens the browser\'s over a link '
      'alone', (tester) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: Center(
            child: ContextMenuRegion(
              entries: (_) => [
                MenuItem('Archive', onSelect: () {}),
                MenuItem('Site', uri: Uri.parse('https://example.com')),
              ],
              child: const Text('Ivy'),
            ),
          ),
        ),
      ),
    );
    await _rightClick(tester, tester.getCenter(find.text('Ivy')));
    for (final (item, opens) in [('Archive', false), ('Site', true)]) {
      final at = tester.getCenter(find.text(item));
      expect(await _rightClick(tester, at), opens, reason: item);
      expect(_menu, findsOneWidget);
    }
  }, variant: _desktop);

  testWidgets('a row\'s menu leaves the browser\'s to another Flutter app on '
      'the page', (tester) async {
    await _pump(tester, AdminScope(child: Scaffold(body: _table())));
    final at = tester.getCenter(find.text('Ivy'));
    // The other app numbers its views from 0 as this one does.
    final other = web.document.createElement('flutter-view') as web.HTMLElement
      ..setAttribute('flt-view-id', '0');
    other.style
      ..position = 'fixed'
      ..inset = '0';
    final host = web.document.createElement('div')..append(other);
    web.document.body!.append(host);
    addTearDown(() => host.remove());
    expect(_browserOpens(at), isFalse);
    expect(_browserOpens(at, view: other), isTrue);
  }, variant: _desktop);

  testWidgets('a text field in a row has a menu of its own', (tester) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: _table(second: (name) => InputField(value: 'note on $name')),
        ),
      ),
    );
    final field = find.widgetWithText(InputField, 'note on Ivy');
    // Its text, and the room around it.
    for (final at in [
      tester.getCenter(find.text('note on Ivy')),
      tester.getRect(field).topLeft + const Offset(40, 3),
    ]) {
      // Flutter's before the field has the keyboard: the browser would ask
      // for the page's.
      expect(await _rightClick(tester, at), isFalse);
      expect(_fieldMenu, findsOneWidget);
      expect(_menu, findsNothing);

      // The browser's once it has.
      await tester.tap(find.text('Ivy'));
      await tester.pumpAndSettle();
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(await _rightClick(tester, at), isTrue);
      expect(_fieldMenu, findsNothing);
      expect(_menu, findsNothing);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
    }
    // And the row's beside it.
    expect(
      await _rightClick(tester, tester.getCenter(find.text('Ivy'))),
      isFalse,
    );
    expect(_menu, findsOneWidget);
  }, variant: _desktop);

  testWidgets('a text field in a row that loses or gains the keyboard under a '
      'mouse that stays has the other menu', (tester) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: _table(second: (name) => InputField(value: 'note on $name')),
        ),
      ),
    );
    final at = tester.getCenter(find.text('note on Ivy'));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    final mouse = await _mouseAt(tester, at);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(await _rightPress(tester, at), isFalse);
    expect(_fieldMenu, findsOneWidget);
    expect(_menu, findsNothing);
    ContextMenuController.removeAny();
    await tester.pumpAndSettle();

    await mouse.down(at);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(await _rightPress(tester, at), isTrue);
    expect(_fieldMenu, findsNothing);
    expect(_menu, findsNothing);
    await mouse.removePointer();
  }, variant: _desktop);

  testWidgets('Control and a click on a text field in a row opens the '
      'browser\'s menu', (tester) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: _table(second: (name) => InputField(value: 'note on $name')),
        ),
      ),
    );
    final at = tester.getCenter(find.text('note on Ivy'));
    // Before the field has the keyboard, and once it has.
    for (var i = 0; i < 2; i++) {
      expect(await _rightClick(tester, at, control: true), isTrue);
      expect(_fieldMenu, findsNothing);
      expect(_menu, findsNothing);
    }
  }, variant: const TargetPlatformVariant({.macOS}));

  testWidgets('a page built while a field has its menu gets its Copy back', (
    tester,
  ) async {
    await _pump(
      tester,
      _App(
        list: (open) => InputField(
          value: 'Ivy',
          contextMenuBuilder: (context, state) => const SizedBox(),
          onSubmitted: open,
        ),
      ),
    );
    final field = tester.getCenter(find.text('Ivy'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: field);
    await tester.pumpAndSettle();
    expect(_browserOpens(field), isFalse);
    await mouse.down(field);
    await mouse.up();
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('Parcel of Ivy'), findsOneWidget);
    expect(BrowserContextMenu.enabled, isTrue);
    expect(_copied, findsOneWidget);
    await mouse.removePointer();
  }, variant: _desktop);

  testWidgets('an app that has the browser\'s menu off keeps it off', (
    tester,
  ) async {
    await _pump(
      tester,
      AdminScope(
        child: Scaffold(
          body: Column(
            children: [
              InputField(
                value: 'Search',
                contextMenuBuilder: (context, state) => const SizedBox(),
              ),
              Expanded(child: _table()),
            ],
          ),
        ),
      ),
    );
    await BrowserContextMenu.disableContextMenu();
    _switched.clear();
    for (final text in ['Search', 'Ivy', 'Note']) {
      final at = tester.getCenter(find.text(text));
      expect(await _rightClick(tester, at), isFalse, reason: text);
      expect(BrowserContextMenu.enabled, isFalse);
    }
    expect(_switched, isEmpty);
    await BrowserContextMenu.enableContextMenu();
  }, variant: _desktop);
}
