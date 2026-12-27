@TestOn('browser')
library;

import 'dart:ui' show SemanticsFlag;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

// On the web a hidden HTML element lies under selectable text, for the
// browser's own menu, and under what opens over the page, to take the presses
// on it. Neither may have the keyboard. Run with
// `fvm flutter test --platform chrome test/browser`.

/// What has the keyboard: a button, by its text, or what it is.
String _keyboard() {
  final node = FocusManager.instance.primaryFocus;
  final context = node?.context;
  if (context == null || node is FocusScopeNode) return 'nothing';
  final html = context.findAncestorWidgetOfExactType<HtmlElementView>();
  if (html != null) return 'an HTML element';
  String? text;
  void read(Element element) {
    if (element.widget case Text(:final data?)) text ??= data;
    if (text == null) element.visitChildren(read);
  }

  read(context as Element);
  return text ?? 'something else';
}

/// What `pointer_interceptor` lays under a widget on the web: a test loads no
/// plugin.
class _WebInterceptor extends PointerInterceptorPlatform {
  @override
  Widget buildWidget({required Widget child, bool debug = false, Key? key}) =>
      Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: HtmlElementView.fromTagName(
              tagName: 'div',
              isVisible: false,
            ),
          ),
          child,
        ],
      );
}

/// Presses Tab [times] times, and says where each one went.
Future<List<String>> _tab(WidgetTester tester, int times) async => [
  for (var i = 0; i < times; i++)
    await tester.sendKeyEvent(LogicalKeyboardKey.tab).then((_) async {
      await tester.pump();
      return _keyboard();
    }),
];

/// Pumps [page] with the browser making the HTML elements it asks for.
Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform_views,
    (_) async => null,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(body: page),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _page(
  Widget Function(Widget page) area, {
  List<Widget> more = const [],
}) => area(
  Column(
    children: [
      const Text('Some words'),
      Button('First', onPressed: () {}),
      Button('Second', onPressed: () {}),
      ...more,
    ],
  ),
);

void main() {
  final desktop = TargetPlatformVariant.desktop();
  setUpAll(() => PointerInterceptorPlatform.instance = _WebInterceptor());

  testWidgets('Tab goes to the first control of a page', (tester) async {
    await _pump(tester, _page((page) => TextSelectionArea(child: page)));
    expect(find.byType(PlatformViewSurface), findsOneWidget);
    expect(await _tab(tester, 2), ['First', 'Second']);
  }, variant: desktop);

  testWidgets('under Flutter\'s SelectionArea it stops on the hidden element', (
    tester,
  ) async {
    await _pump(tester, _page((page) => SelectionArea(child: page)));
    expect(find.byType(PlatformViewSurface), findsOneWidget);
    expect(await _tab(tester, 4), contains('an HTML element'));
  }, variant: desktop);

  testWidgets('an HTML element of the page\'s own keeps its place', (
    tester,
  ) async {
    await _pump(
      tester,
      _page(
        (page) => TextSelectionArea(child: page),
        more: [
          SizedBox(
            height: 40,
            child: HtmlElementView.fromTagName(tagName: 'button'),
          ),
        ],
      ),
    );
    expect(find.byType(PlatformViewSurface), findsNWidgets(2));
    expect(await _tab(tester, 3), ['First', 'Second', 'an HTML element']);
  }, variant: desktop);

  testWidgets('the browser is told of no focus but the controls\'', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _page((page) => TextSelectionArea(child: page)));
    final focusable = find.semantics.byFlag(SemanticsFlag.isFocusable);
    expect(
      [for (final node in focusable.evaluate()) node.label],
      ['First', 'Second'],
    );
    semantics.dispose();
  }, variant: desktop);

  Widget opens(VoidCallback open) => Button('Open', onPressed: open);
  Widget content(BuildContext _) =>
      SizedBox(width: 300, height: 200, child: _page((page) => page));
  for (final (name, elements, page) in [
    (
      'a dialog',
      3,
      Builder(
        builder: (context) =>
            opens(() => showModal<void>(context, builder: content)),
      ),
    ),
    (
      'a side sheet',
      2,
      Builder(
        builder: (context) =>
            opens(() => showSideSheet<void>(context, builder: content)),
      ),
    ),
    (
      'a modal on its anchor',
      3,
      ModalAnchor(
        child: Builder(
          builder: (context) =>
              opens(() => ModalAnchor.of(context).show<void>(builder: content)),
        ),
      ),
    ),
    (
      'a popover',
      2,
      Popover(
        anchor: (context, popover) => opens(popover.open),
        content: (context, popover) => content(context),
      ),
    ),
  ]) {
    testWidgets('Tab goes from control to control in $name', (tester) async {
      await _pump(tester, AdminScope(child: page));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(PlatformViewSurface), findsNWidgets(elements));
      final stops = await _tab(tester, 8);
      expect(stops, containsAll(['First', 'Second']));
      expect(stops, isNot(contains('an HTML element')));
    }, variant: desktop);
  }
}
