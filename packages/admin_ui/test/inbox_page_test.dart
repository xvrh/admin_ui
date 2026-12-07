import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget body) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(body: body),
);

/// A page of its own: the page's title and its own "Mark all" action, over
/// the inbox in a panel.
Widget _page(NotificationInbox inbox, {VoidCallback? onMarkAll}) => _app(
  PageScaffold(
    title: 'Notifications',
    actions: [Button('Mark all as read', onPressed: onMarkAll ?? () {})],
    body: Panel(child: inbox),
  ),
);

List<NotificationItem> _rows(int count) => [
  for (var i = 0; i < count; i++)
    NotificationItem(
      title: 'Order #${1000 + i} shipped',
      body: 'Two items, by courier',
      unread: i.isEven,
    ),
];

Finder _inInbox(Finder matching) =>
    find.descendant(of: find.byType(NotificationInbox), matching: matching);

final _close = find.widgetWithIcon(IconAction, Icons.close_rounded);

void main() {
  testWidgets('without its header, it draws no title, no Mark all read, no '
      'close button and no filter', (tester) async {
    var marked = 0;
    await tester.pumpWidget(
      _page(
        NotificationInbox(
          items: const [
            NotificationItem(title: 'Mentioned you', unread: true),
            NotificationItem(title: 'Build passed'),
          ],
          onMarkAllRead: () => marked++,
          onDismiss: () {},
          showHeader: false,
          shrinkWrap: true,
        ),
        onMarkAll: () => marked++,
      ),
    );
    expect(tester.takeException(), isNull);
    // The page's title and the page's action, once each.
    expect(find.text('Notifications'), findsOneWidget);
    expect(_inInbox(find.text('Notifications')), findsNothing);
    expect(find.text('Mark all read'), findsNothing);
    expect(_close, findsNothing);
    expect(_inInbox(find.byType(Segmented<bool>)), findsNothing);
    // Nothing above the first row, not even the hairline under a header.
    expect(_inInbox(find.byType(Divider)), findsNothing);
    final inbox = tester.getRect(find.byType(NotificationInbox));
    final first = tester.getRect(
      find.ancestor(
        of: find.text('Mentioned you'),
        matching: find.byType(Tappable),
      ),
    );
    expect(first.top, inbox.top);

    await tester.tap(find.text('Mark all as read'));
    expect(marked, 1);
  });

  testWidgets('without its header, the unread filter still shows when asked '
      'for, on top', (tester) async {
    await tester.pumpWidget(
      _page(
        const NotificationInbox(
          items: [
            NotificationItem(title: 'Mentioned you', unread: true),
            NotificationItem(title: 'Build passed'),
          ],
          showHeader: false,
          shrinkWrap: true,
          showUnreadFilter: true,
        ),
      ),
    );
    final filter = tester.getRect(_inInbox(find.byType(Segmented<bool>)));
    final inbox = tester.getRect(find.byType(NotificationInbox));
    expect(filter.top - inbox.top, AdminSpacing.md);
    await tester.tap(find.text('Unread'));
    await tester.pumpAndSettle();
    expect(find.text('Build passed'), findsNothing);
    expect(find.text('Mentioned you'), findsOneWidget);
  });

  testWidgets('shrink-wrapped, it lays out in a scroll view with no height, '
      'and scrolls with it to its Load more', (tester) async {
    var loads = 0;
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: NotificationInbox(
            items: _rows(30),
            showHeader: false,
            shrinkWrap: true,
            hasMore: true,
            onLoadMore: () => loads++,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // As tall as its 30 rows, past the 600px window.
    expect(
      tester.getSize(find.byType(NotificationInbox)).height,
      greaterThan(600),
    );
    // Its rows have no scroll view of their own to catch the drag.
    expect(_inInbox(find.byType(Scrollable)), findsNothing);
    expect(find.text('Order #1000 shipped'), findsOneWidget);
    expect(find.text('Order #1029 shipped'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Load more'),
      find.byType(SingleChildScrollView),
      const Offset(0, -300),
    );
    await tester.tap(find.text('Load more'));
    expect(loads, 1);
  });

  testWidgets('shrink-wrapped, it lays out in a ListView, sections and all', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            NotificationInbox(
              sections: [
                NotificationSection(title: 'Today', items: _rows(2)),
                NotificationSection(title: 'Earlier', items: _rows(3)),
              ],
              showHeader: false,
              shrinkWrap: true,
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('EARLIER'), findsOneWidget);
    expect(_inInbox(find.byType(Tappable)), findsNWidgets(5));
  });

  testWidgets('shrink-wrapped with no height, the empty, loading and failed '
      'inbox take their own height', (tester) async {
    for (final inbox in [
      const NotificationInbox(shrinkWrap: true, emptyText: 'Nothing new'),
      const NotificationInbox(shrinkWrap: true, loading: true),
      NotificationInbox(shrinkWrap: true, errorText: 'Offline', onRetry: () {}),
    ]) {
      await tester.pumpWidget(_app(SingleChildScrollView(child: inbox)));
      expect(tester.takeException(), isNull);
      expect(_inInbox(find.byType(Scrollable)), findsNothing);
      expect(
        tester.getSize(find.byType(NotificationInbox)).height,
        lessThan(600),
      );
    }
    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets('shrink-wrapped in a bounded height, it is as tall as its rows '
      'up to that height, then scrolls them under the header', (tester) async {
    Widget boxed(int rows) => _app(
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 360,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: NotificationInbox(
              items: _rows(rows),
              shrinkWrap: true,
              onViewAll: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(boxed(1));
    final short = tester.getSize(find.byType(NotificationInbox)).height;
    expect(short, lessThan(300));
    // The footer follows the last row.
    expect(
      tester.getRect(find.widgetWithText(Button, 'View all')).bottom,
      short - AdminSpacing.xs,
    );

    await tester.pumpWidget(boxed(30));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(NotificationInbox)).height, 300);
    expect(find.text('Notifications'), findsOneWidget);
    expect(_inInbox(find.byType(Scrollable)), findsOneWidget);
  });

  testWidgets('its rows tap, open their menu and announce as in the panel', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final calls = <String>[];
    List<NotificationItem> items() => [
      NotificationItem(
        title: 'Mentioned you',
        body: 'Can you check the copy?',
        unread: true,
        onTap: () => calls.add('row'),
        actionLabel: 'Reply',
        onAction: () => calls.add('reply'),
        onReadChanged: (read) => calls.add('read $read'),
      ),
      NotificationItem(title: 'Build passed', onTap: () => calls.add('build')),
    ];

    // The panel's rows, as they announce.
    await tester.pumpWidget(
      _app(SizedBox(height: 600, child: NotificationInbox(items: items()))),
    );
    final unread = tester.getSemantics(find.text('Mentioned you'));
    final read = tester.getSemantics(find.text('Build passed'));
    expect(unread.label, allOf(contains('Mentioned you'), contains('Unread')));
    expect(read.label, isNot(contains('Unread')));

    await tester.pumpWidget(
      _page(
        NotificationInbox(items: items(), showHeader: false, shrinkWrap: true),
      ),
    );
    for (final (title, panel) in [
      ('Mentioned you', unread),
      ('Build passed', read),
    ]) {
      final node = tester.getSemantics(find.text(title));
      expect(node.label, panel.label);
      expect(node, isSemantics(isButton: true, hasTapAction: true));
    }

    await tester.tap(find.text('Mentioned you'));
    await tester.tap(find.text('Reply'));
    await tester.tap(find.text('Build passed'));
    await tester.tap(
      find
          .descendant(
            of: find.byType(MenuButton),
            matching: find.byIcon(Icons.more_horiz_rounded),
          )
          .first,
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    // A hidden menu button leaves a click to its row.
    expect(calls, ['row', 'reply', 'build', 'row']);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.text('Mentioned you')),
    );
    await tester.pump();
    await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();
    expect(calls.last, 'read true');
    await mouse.removePointer();
    semantics.dispose();
  });

  group('markAllReadLabel', () {
    testWidgets('words the header\'s Mark all read', (tester) async {
      var marked = 0;
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 600,
            child: NotificationInbox(
              items: const [
                NotificationItem(title: 'Mentioned you', unread: true),
              ],
              onMarkAllRead: () => marked++,
              markAllReadLabel: 'Mark all as read',
            ),
          ),
        ),
      );
      expect(find.text('Mark all read'), findsNothing);
      await tester.tap(find.text('Mark all as read'));
      expect(marked, 1);
    });

    testWidgets('reaches a NotificationCenter\'s dropdown', (tester) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: NotificationCenter(
              items: const [
                NotificationItem(title: 'Mentioned you', unread: true),
              ],
              onMarkAllRead: () {},
              markAllReadLabel: 'Mark all as read',
            ),
          ),
        ),
      );
      await tester.tap(find.byType(NotificationBell));
      await tester.pumpAndSettle();
      expect(find.text('Mark all as read'), findsOneWidget);
      expect(find.text('Mark all read'), findsNothing);
    });
  });
}
