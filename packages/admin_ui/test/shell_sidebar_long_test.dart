import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A sidebar longer than the window: where its list stands, and what a key
// reaches.

void main() {
  const desktops = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });

  // One theme: another one, animated to, would lay the list out anew.
  final theme = buildAppTheme(irisTheme.tokens);

  late List<Object> opened;
  setUp(() => opened = []);

  NavItem item(Object id) => NavItem(
    'Item $id',
    key: ValueKey<Object>(id),
    icon: Icons.circle_outlined,
    value: id,
    onTap: () => opened.add(id),
  );

  /// A row that goes by its label alone, [current] by itself.
  NavItem plain(String label, {bool current = false, Object? value}) => NavItem(
    label,
    icon: Icons.circle_outlined,
    selected: current,
    value: value,
    onTap: () {},
  );

  List<NavEntry> items(int count, {int from = 0}) => [
    for (var i = from; i < from + count; i++) item(i),
  ];

  NavGroup folder(String name, int count, {bool? expanded}) => NavGroup(
    name,
    key: ValueKey<Object>(name),
    icon: Icons.folder_outlined,
    expanded: expanded,
    items: [for (var i = 0; i < count; i++) item('$name$i')],
  );

  /// The frame, its sidebar between a header and the account. Pumped again,
  /// it is the page building itself anew.
  Widget app({
    required List<NavEntry> entries,
    Object? selected,
    bool collapsed = false,
    TextDirection direction = TextDirection.ltr,
    double textScale = 1,
    bool still = false,
    Widget Function(Widget shell)? around,
  }) {
    final shell = Shell(
      topBar: const TopBar(leading: Text('Acme')),
      sidebar: Sidebar(
        collapsed: collapsed,
        selected: selected,
        header: Button('Switch', onPressed: () {}),
        footer: SidebarAccount(
          name: 'Jane Doe',
          entries: [MenuItem('Sign out', onSelect: () {})],
        ),
        entries: entries,
      ),
      child: Center(child: Button('Save', onPressed: () {})),
    );
    return MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: still,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: AdminScope(child: around?.call(shell) ?? shell),
    );
  }

  void window(WidgetTester tester, [Size size = const Size(1280, 720)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Finder list() => find.descendant(
    of: find.byType(Sidebar),
    matching: find.byType(Scrollable),
  );

  double offset(WidgetTester tester) =>
      tester.state<ScrollableState>(list()).position.pixels;

  /// The row of the item valued [id], or of the group named so.
  Rect tile(WidgetTester tester, Object id) =>
      tester.getRect(find.byKey(ValueKey<Object>(id)));

  void expectShown(WidgetTester tester, Object id, {double room = 0}) {
    final sight = tester.getRect(list());
    final at = tile(tester, id);
    expect(at.top, greaterThanOrEqualTo(sight.top + room), reason: '$id');
    expect(at.bottom, lessThanOrEqualTo(sight.bottom - room), reason: '$id');
  }

  void expectHidden(WidgetTester tester, Object id) {
    final sight = tester.getRect(list());
    final at = tile(tester, id);
    expect(at.top < sight.top || at.bottom > sight.bottom, isTrue);
  }

  /// Turns the wheel over the sidebar.
  Future<void> wheel(WidgetTester tester, double by) async {
    final mouse = TestPointer(7, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(tester.getCenter(list())));
    await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
    await tester.pumpAndSettle();
  }

  group('the current item, as the sidebar first shows', () {
    for (final (name, direction, scale) in [
      ('', TextDirection.ltr, 1.0),
      (', from right to left', TextDirection.rtl, 1.0),
      (', at twice the text size', TextDirection.ltr, 2.0),
    ]) {
      testWidgets('is in sight at once, with room around it$name', (
        tester,
      ) async {
        window(tester);
        await tester.pumpWidget(
          app(
            entries: items(60),
            selected: 40,
            direction: direction,
            textScale: scale,
          ),
        );
        await tester.pump();
        expectShown(tester, 40, room: 30);
        final at = offset(tester);
        await tester.pumpAndSettle();
        expect(offset(tester), at, reason: 'no animation');
      }, variant: desktops);
    }

    testWidgets('is in sight at either end, and in a group it opened', (
      tester,
    ) async {
      window(tester);
      for (final (entries, selected) in <(List<NavEntry>, Object)>[
        (items(60), 59),
        ([...items(12), folder('Logs', 5)], 'Logs4'),
        ([...items(12), folder('Logs', 30)], 'Logs3'),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app(entries: entries, selected: selected));
        await tester.pump();
        expectShown(tester, selected);
      }
    }, variant: desktops);

    testWidgets('is in sight when nothing opens it', (tester) async {
      window(tester);
      await tester.pumpWidget(
        app(
          entries: [
            ...items(40),
            const NavItem(
              'Here',
              key: ValueKey<Object>('Here'),
              icon: Icons.circle,
              selected: true,
            ),
            ...items(10, from: 40),
          ],
        ),
      );
      await tester.pump();
      expectShown(tester, 'Here', room: 30);
    }, variant: desktops);

    testWidgets('leaves the list at its top when it is in sight there, or is '
        'none', (tester) async {
      window(tester);
      for (final selected in [3, 'elsewhere', null]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app(entries: items(60), selected: selected));
        await tester.pumpAndSettle();
        expect(offset(tester), 0);
      }
    }, variant: desktops);

    testWidgets('scrolls the sidebar alone, not what the frame is in', (
      tester,
    ) async {
      window(tester);
      final outer = ScrollController();
      addTearDown(outer.dispose);
      await tester.pumpWidget(
        app(
          entries: items(60),
          selected: 50,
          around: (shell) => SingleChildScrollView(
            controller: outer,
            child: SizedBox(height: 1400, child: shell),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expectShown(tester, 50, room: 30);
      expect(outer.offset, 0);
    }, variant: desktops);

    testWidgets('is in sight in the navigation drawer', (tester) async {
      window(tester, const Size(400, 700));
      await tester.pumpWidget(
        app(entries: [...items(20), folder('Logs', 8)], selected: 'Logs6'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ShellMenuButton));
      await tester.pumpAndSettle();
      expectShown(tester, 'Logs6', room: 30);
    }, variant: desktops);
  });

  group('another item becoming the current one', () {
    testWidgets('comes into sight, up or down the list', (tester) async {
      window(tester);
      await tester.pumpWidget(app(entries: items(60), selected: 0));
      for (final selected in [45, 59, 20, 0]) {
        await tester.pumpWidget(app(entries: items(60), selected: selected));
        await tester.pump();
        expectShown(tester, selected);
      }
      expect(offset(tester), 0);
    }, variant: desktops);

    testWidgets('leaves the list where it is when in sight, as after a click '
        'or a key', (tester) async {
      window(tester);
      Object selected = 0;
      Future<void> follow() async {
        if (opened.isNotEmpty) selected = opened.last;
        await tester.pumpWidget(app(entries: items(60), selected: selected));
        await tester.pumpAndSettle();
      }

      await follow();
      await wheel(tester, 510);
      expect(offset(tester), 510);
      final sight = tester.getRect(list());
      for (var i = 0; i < 60; i++) {
        final at = tile(tester, i);
        if (at.top < sight.top || at.bottom > sight.bottom) continue;
        await tester.tapAt(at.center, kind: PointerDeviceKind.mouse);
        await follow();
        expect(selected, i);
        expect(offset(tester), 510);
      }

      // To the first row, then past the bottom, a row with its focus ring
      // flush with it.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      for (var i = 0; i < 20; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pumpAndSettle();
      final ring = FocusRing.reachOf(tester.element(list()));
      expect(tile(tester, 20).bottom, closeTo(sight.bottom - ring, 1));
      final at = offset(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await follow();
      expect(selected, 20);
      expect(offset(tester), at);
    }, variant: desktops);

    testWidgets('comes in whole when clicked where the edge cuts it, and stays '
        'under the pointer for a second click', (tester) async {
      window(tester);
      Object selected = 0;
      Widget page() => StatefulBuilder(
        builder: (context, setState) => app(
          entries: [
            for (var i = 0; i < 60; i++)
              NavItem(
                'Item $i',
                key: ValueKey<Object>(i),
                icon: Icons.circle_outlined,
                value: i,
                onTap: () => setState(() {
                  opened.add(i);
                  selected = i;
                }),
              ),
          ],
          selected: selected,
        ),
      );
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      final sight = tester.getRect(list());

      /// Clicks twice, 3 px inside the edge at [y], on the row it cuts.
      Future<void> doubleClick(double y) async {
        final cut = [
          for (var i = 0; i < 60; i++)
            if (tile(tester, i) case final at when at.top < y && at.bottom > y)
              i,
        ].single;
        expectHidden(tester, cut);
        opened.clear();
        for (var i = 0; i < 2; i++) {
          await tester.tapAt(
            Offset(sight.center.dx, y),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump(const Duration(milliseconds: 80));
        }
        await tester.pumpAndSettle();
        expect(opened, [cut, cut]);
        expectShown(tester, cut);
      }

      await doubleClick(sight.bottom - 3);
      await wheel(tester, 510);
      await doubleClick(sight.top + 3);

      // Nor does it get the room the last row had none for.
      selected = 59;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      expectShown(tester, 59);
      await wheel(tester, -20);
      await doubleClick(sight.top + 3);
    }, variant: desktops);

    testWidgets('leaves the list where it is when a page listed twice is '
        'clicked', (tester) async {
      window(tester);
      NavItem row(String list, int page) => NavItem(
        'Page $page',
        key: ValueKey<Object>('$list$page'),
        icon: Icons.circle_outlined,
        value: page,
        onTap: () => opened.add(page),
      );
      Widget at(int selected) => app(
        entries: [
          const NavSection('Pinned'),
          row('pin', 45),
          row('pin', 46),
          const NavSection('All'),
          for (var i = 0; i < 60; i++) row('all', i),
          NavGroup(
            'Favourites',
            icon: Icons.star,
            initiallyExpanded: true,
            items: [row('fav', 3)],
          ),
        ],
        selected: selected,
      );
      await tester.pumpWidget(at(0));
      await tester.pumpAndSettle();
      for (final (by, clicked) in [(1500.0, 'all45'), (3000.0, 'fav3')]) {
        await wheel(tester, by);
        final from = offset(tester);
        expectShown(tester, clicked);
        await tester.tapAt(
          tile(tester, clicked).center,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpWidget(at(opened.last as int));
        await tester.pumpAndSettle();
        expect(offset(tester), from);
        // Nor does what comes next: a build, or a lower window.
        await tester.pumpWidget(at(opened.last as int));
        window(tester, const Size(1280, 718));
        await tester.pumpAndSettle();
        window(tester);
        await tester.pumpAndSettle();
        expect(offset(tester), closeTo(from, 2));
      }

      // With neither in sight, the list goes to the nearest.
      await wheel(tester, -900);
      expectHidden(tester, 'all46');
      await tester.pumpWidget(at(46));
      await tester.pumpAndSettle();
      expectShown(tester, 'all46', room: 30);
    }, variant: desktops);

    testWidgets('leaves the list where it is as rows come under the last '
        'one', (tester) async {
      window(tester);
      await tester.pumpWidget(app(entries: items(40), selected: 39));
      await tester.pumpAndSettle();
      expectShown(tester, 39);
      final from = offset(tester);
      await tester.pumpWidget(app(entries: items(45), selected: 39));
      await tester.pumpAndSettle();
      expect(offset(tester), from);
    }, variant: desktops);

    testWidgets('comes into sight beside one that marks itself, and leaves the '
        'list there as it goes', (tester) async {
      window(tester);
      Widget at({required bool panel}) => app(
        entries: [
          plain('Chat', current: panel),
          ...items(60),
        ],
        selected: 50,
      );
      Finder chat() => find.text('Chat').hitTestable();
      await tester.pumpWidget(at(panel: false));
      await tester.pumpAndSettle();
      expectShown(tester, 50);
      await tester.pumpWidget(at(panel: true));
      await tester.pumpAndSettle();
      expect(chat(), findsOneWidget);
      final from = offset(tester);
      await tester.pumpWidget(at(panel: false));
      await tester.pumpAndSettle();
      expect(offset(tester), from);
      expect(chat(), findsOneWidget);
    }, variant: desktops);

    for (final (name, from, to) in <(String, List<NavEntry>, List<NavEntry>)>[
      (
        'under another section',
        [
          const NavSection('Sales'),
          plain('Overview', current: true),
          ...items(40),
          const NavSection('Stock'),
          plain('Overview'),
        ],
        [
          const NavSection('Sales'),
          plain('Overview'),
          ...items(41),
          const NavSection('Stock'),
          plain('Overview', current: true),
        ],
      ),
      (
        'under none',
        [plain('Overview', current: true), ...items(40), plain('Overview')],
        [plain('Overview'), ...items(40), plain('Overview', current: true)],
      ),
    ]) {
      testWidgets('comes into sight when labelled as the last one was, $name', (
        tester,
      ) async {
        window(tester);
        await tester.pumpWidget(app(entries: from));
        await tester.pumpAndSettle();
        await wheel(tester, 300);
        await tester.pumpWidget(app(entries: to));
        await tester.pumpAndSettle();
        expect(find.text('Overview').last.hitTestable(), findsOneWidget);
      }, variant: desktops);
    }

    testWidgets('comes into sight at the place the last one had', (
      tester,
    ) async {
      window(tester);
      // The pages opened last, the newest first.
      Widget at(List<String> recent) => app(
        entries: [
          for (final page in recent) plain(page, current: page == recent.first),
          ...items(60),
        ],
      );
      await tester.pumpWidget(at(['Jane', 'John', 'Ann']));
      await tester.pumpAndSettle();
      await wheel(tester, 600);
      await tester.pumpWidget(at(['Paul', 'Jane', 'John']));
      await tester.pumpAndSettle();
      expect(offset(tester), 0);
    }, variant: desktops);

    for (final still in [false, true]) {
      testWidgets('comes into sight as its group opens for it'
          '${still ? ', with reduced motion' : ''}', (tester) async {
        window(tester);
        List<NavEntry> entries() => [...items(12), folder('Logs', 12)];
        await tester.pumpWidget(
          app(entries: entries(), selected: 0, still: still),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          app(entries: entries(), selected: 'Logs11', still: still),
        );
        await tester.pumpAndSettle(const Duration(milliseconds: 16));
        expectShown(tester, 'Logs11');

        // With as much room as where the list is long enough from the start.
        Widget at(Object selected) => app(
          entries: [...items(12), folder('Logs', 20), ...items(10, from: 12)],
          selected: selected,
          still: still,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(at(0));
        await tester.pumpAndSettle();
        await tester.pumpWidget(at('Logs18'));
        await tester.pumpAndSettle(const Duration(milliseconds: 16));
        expectShown(tester, 'Logs18', room: 30);
      }, variant: desktops);
    }

    testWidgets('comes into sight as another group closes above its own', (
      tester,
    ) async {
      window(tester);
      Widget at(String name, Object selected) => app(
        entries: [
          folder('Shop', 20, expanded: name == 'Shop'),
          folder('Logs', 20, expanded: name == 'Logs'),
          ...items(20),
        ],
        selected: selected,
      );
      await tester.pumpWidget(at('Shop', 'Shop19'));
      await tester.pumpAndSettle();
      expectShown(tester, 'Shop19');
      await wheel(tester, 200);
      await tester.pumpWidget(at('Logs', 'Logs2'));
      expectShown(tester, 'Logs2');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expectShown(tester, 'Logs2');
    }, variant: desktops);
  });

  group('the list the user moved', () {
    testWidgets('stays there as the page builds, and as rows come', (
      tester,
    ) async {
      window(tester);
      await tester.pumpWidget(app(entries: items(60), selected: 2));
      await tester.pumpAndSettle();
      await wheel(tester, 600);
      expectHidden(tester, 2);
      await tester.pumpWidget(app(entries: items(60), selected: 2));
      await tester.pumpAndSettle();
      expect(offset(tester), 600);
      await tester.pumpWidget(app(entries: items(80), selected: 2));
      await tester.pumpAndSettle();
      expect(offset(tester), 600);

      // Until another page opens.
      await tester.pumpWidget(app(entries: items(80), selected: 1));
      await tester.pumpAndSettle();
      expectShown(tester, 1);
    }, variant: desktops);

    for (final (name, first) in <(String, NavItem Function(int build))>[
      ('counts in its label', (i) => plain('Inbox ($i)', current: true)),
      (
        'has a value without equality',
        (_) => plain('Inbox', current: true, value: Object()),
      ),
    ]) {
      testWidgets(
        'stays there as the page builds, when the current item $name',
        (tester) async {
          window(tester);
          var build = 0;
          Widget at() => app(entries: [first(build++), ...items(60)]);
          await tester.pumpWidget(at());
          await tester.pumpAndSettle();
          // It is still the one the list follows.
          await tester.pumpWidget(at());
          await tester.pumpAndSettle();
          await wheel(tester, 600);
          for (var i = 0; i < 2; i++) {
            await tester.pumpWidget(at());
            await tester.pumpAndSettle();
            expect(offset(tester), 600);
          }
        },
        variant: desktops,
      );
    }

    testWidgets('stays there as the user opens a group above the current '
        'item', (tester) async {
      window(tester);
      Widget at() =>
          app(entries: [folder('Logs', 20), ...items(20)], selected: 8);
      await tester.pumpWidget(at());
      await tester.pumpAndSettle();
      expect(offset(tester), 0);
      await tester.tapAt(
        tile(tester, 'Logs').center,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expectHidden(tester, 8);
      await tester.pumpWidget(at());
      await tester.pumpAndSettle();
      expect(offset(tester), 0);
    }, variant: desktops);
  });

  testWidgets('the current item stays in sight as rows come later, before the '
      'user moves the list', (tester) async {
    window(tester);
    await tester.pumpWidget(app(entries: const [], selected: 4));
    await tester.pumpAndSettle();
    await tester.pumpWidget(app(entries: items(10), selected: 4));
    await tester.pumpAndSettle();
    expect(offset(tester), 0);
    await tester.pumpWidget(
      app(entries: [...items(30, from: 100), ...items(10)], selected: 4),
    );
    await tester.pumpAndSettle();
    expectShown(tester, 4, room: 30);

    // Nor does a lower window hide it.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(entries: items(60), selected: 12));
    await tester.pumpAndSettle();
    expectShown(tester, 12);
    window(tester, const Size(1280, 500));
    await tester.pumpAndSettle();
    expectShown(tester, 12, room: 30);
  }, variant: desktops);

  group('the rail', () {
    testWidgets('shows the icon of the group that holds the current item, and '
        'opens with its rows in place', (tester) async {
      window(tester, const Size(900, 600));
      await tester.pumpWidget(
        app(
          entries: [...items(20), folder('Logs', 10), ...items(10, from: 20)],
          selected: 'Logs8',
          collapsed: true,
        ),
      );
      await tester.pumpAndSettle();
      expectShown(tester, 'Logs', room: 30);
      final at = offset(tester);
      final icon = tile(tester, 'Logs');

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(800, 500));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(icon.center);
      await tester.pump(Sidebar.railOpenDelay);
      await tester.pumpAndSettle();
      expect(find.text('Item Logs8'), findsOneWidget, reason: 'open');
      expect(tile(tester, 'Logs').top, icon.top);
      expect(offset(tester), at);
    }, variant: desktops);

    for (final scrolled in [false, true]) {
      testWidgets('opened under the pointer, then expanded for good, '
          '${scrolled ? 'stays where the user scrolled it' : 'shows the '
                    'current item'}', (tester) async {
        window(tester, const Size(1280, 600));
        Widget at({required bool collapsed}) => app(
          entries: [...items(8), folder('Logs', 20), ...items(10, from: 20)],
          selected: 'Logs18',
          collapsed: collapsed,
        );
        await tester.pumpWidget(at(collapsed: true));
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(800, 500));
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.byType(SidebarAccount)));
        await tester.pump(Sidebar.railOpenDelay);
        await tester.pumpAndSettle();
        expect(find.text('Item Logs8'), findsOneWidget, reason: 'open');
        expect(offset(tester), 0);
        if (scrolled) await wheel(tester, 100);
        await tester.pumpWidget(at(collapsed: false));
        await tester.pumpAndSettle();
        if (scrolled) {
          expect(offset(tester), 100);
        } else {
          expectShown(tester, 'Logs18', room: 30);
        }
      }, variant: desktops);
    }

    testWidgets('open under the pointer keeps its rows there as another item '
        'becomes the current one, which it shows once shut', (tester) async {
      window(tester, const Size(900, 600));
      Widget at(Object selected) =>
          app(entries: items(40), selected: selected, collapsed: true);
      await tester.pumpWidget(at(0));
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(800, 500));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tile(tester, 5).center);
      await tester.pump(Sidebar.railOpenDelay);
      await tester.pumpAndSettle();
      await tester.pumpWidget(at(35));
      await tester.pumpAndSettle();
      expect(offset(tester), 0);
      await mouse.moveTo(const Offset(800, 500));
      await tester.pumpAndSettle();
      expectShown(tester, 35, room: 30);
    }, variant: desktops);

    for (final pointer in [false, true]) {
      testWidgets('with the keyboard on a row, opened again by '
          '${pointer ? 'the pointer, keeps the row under it' : 'a key, keeps '
                    'the row the key goes to in sight'}', (tester) async {
        window(tester, const Size(1280, 600));
        await tester.pumpWidget(
          app(
            entries: [...items(8), folder('Logs', 20), ...items(10, from: 20)],
            selected: 'Logs18',
            collapsed: true,
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 2; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await tester.pumpAndSettle();
        // Past the 8 items, the group and its 20, onto the third after it.
        for (var i = 0; i < 31; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pump();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Item Logs8'), findsNothing, reason: 'shut');
        expectShown(tester, 22);
        if (pointer) {
          final icon = tile(tester, 21);
          final from = offset(tester);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: const Offset(800, 500));
          addTearDown(mouse.removePointer);
          await mouse.moveTo(icon.center);
          await tester.pump(Sidebar.railOpenDelay);
          await tester.pumpAndSettle();
          expect(offset(tester), from);
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          expectShown(tester, 23);
        }
        expect(find.text('Item Logs8'), findsOneWidget, reason: 'open');
      }, variant: desktops);
    }

    testWidgets('folds back on the group whose item was opened', (
      tester,
    ) async {
      window(tester, const Size(900, 600));
      Widget at(Object selected) => app(
        entries: [folder('Logs', 40), ...items(30)],
        selected: selected,
        collapsed: true,
      );
      await tester.pumpWidget(at('Logs0'));
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(800, 500));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tile(tester, 'Logs').center);
      await tester.pump(Sidebar.railOpenDelay);
      await tester.pumpAndSettle();
      await wheel(tester, 1200);
      final far = tile(tester, 'Logs32').center;
      await mouse.moveTo(far);
      await mouse.down(far);
      await mouse.up();
      await tester.pump();
      expect(opened, ['Logs32']);
      await tester.pumpWidget(at('Logs32'));
      await tester.pumpAndSettle();
      expect(find.text('Item Logs32'), findsNothing, reason: 'shut');
      expectShown(tester, 'Logs');
    }, variant: desktops);
  });

  testWidgets('a row the keyboard goes to is in sight, wherever the list was, '
      'and one in sight does not move it', (tester) async {
    window(tester);
    await tester.pumpWidget(app(entries: items(60), selected: 40));
    await tester.pumpAndSettle();
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.tab);
    expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem 0');
    expectShown(tester, 0);
    await press(LogicalKeyboardKey.end);
    expectShown(tester, 59);
    final at = offset(tester);
    for (var i = 58; i > 50; i--) {
      await press(LogicalKeyboardKey.arrowUp);
      expectShown(tester, i);
      expect(offset(tester), at);
    }
    await wheel(tester, -2000);
    expectHidden(tester, 51);
    await press(LogicalKeyboardKey.arrowDown);
    expectShown(tester, 52);
    await press(LogicalKeyboardKey.home);
    expectShown(tester, 0);
  }, variant: desktops);

  testWidgets('a row the keyboard goes to shows its whole focus ring, and the '
      'first and the last one what is above and under them', (tester) async {
    window(tester);
    await tester.pumpWidget(
      app(
        entries: [
          const NavSection('Content'),
          ...items(60),
          const NavSection('End'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final sight = tester.getRect(list());
    final end = tester.state<ScrollableState>(list()).position.maxScrollExtent;
    final ring = FocusRing.reachOf(tester.element(list()));
    expect(ring, greaterThan(0));
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.tab);
    for (final (key, last) in [
      (LogicalKeyboardKey.arrowDown, true),
      (LogicalKeyboardKey.arrowUp, false),
      (LogicalKeyboardKey.tab, true),
    ]) {
      for (var i = 1; i < 60; i++) {
        await press(key);
        expectShown(tester, last ? i : 59 - i, room: ring);
      }
      expect(offset(tester), last ? end : 0);
    }
    await press(LogicalKeyboardKey.home);
    expect(offset(tester), 0);
    expect(tester.getRect(find.text('CONTENT')).top, greaterThan(sight.top));
    await press(LogicalKeyboardKey.end);
    expect(offset(tester), end);

    // Again from the same row, once the wheel has moved the list.
    await wheel(tester, -900);
    await press(LogicalKeyboardKey.end);
    expect(offset(tester), end);
  }, variant: desktops);

  testWidgets('the first item a key goes to stays in sight under a list of '
      'inert ones', (tester) async {
    window(tester);
    await tester.pumpWidget(
      app(
        entries: [
          for (var i = 100; i < 130; i++)
            NavItem('Inert $i', icon: Icons.circle_outlined),
          ...items(3),
          for (var i = 200; i < 230; i++)
            NavItem('Inert $i', icon: Icons.circle_outlined),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expectShown(tester, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expectShown(tester, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expectShown(tester, 0);
  }, variant: desktops);

  testWidgets('the row the keyboard is on gives way to another item becoming '
      'the current one, and to a click', (tester) async {
    window(tester);
    Widget at(Object selected) =>
        app(entries: [folder('Logs', 20), ...items(60)], selected: selected);
    await tester.pumpWidget(at(0));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pumpAndSettle();
    final group = tile(tester, 'Logs');
    await tester.tapAt(group.center, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expectHidden(tester, 4);
    expect(tile(tester, 'Logs'), group);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expectShown(tester, 5);
    await tester.pumpWidget(at(40));
    await tester.pumpAndSettle();
    expectShown(tester, 40, room: 30);
  }, variant: desktops);

  testWidgets('the row the keyboard is on stays in sight in a lower window, '
      'until the user scrolls or clicks', (tester) async {
    window(tester);
    await tester.pumpWidget(app(entries: items(60), selected: 0));
    await tester.pumpAndSettle();
    Future<void> resize(double height) async {
      window(tester, Size(1280, height));
      await tester.pumpAndSettle();
    }

    Future<void> toRow12() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem 12');
      expectShown(tester, 12);
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await toRow12();
    await resize(400);
    expectShown(tester, 12, room: 4);

    await wheel(tester, 700);
    final from = offset(tester);
    await resize(380);
    expect(offset(tester), from);
    await tester.pumpWidget(app(entries: items(61), selected: 0));
    await tester.pumpAndSettle();
    expect(offset(tester), from);

    await resize(720);
    await toRow12();
    await tester.tapAt(const Offset(900, 100), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await resize(400);
    expectHidden(tester, 12);
  }, variant: desktops);

  testWidgets('a window that comes back leaves the list where it was', (
    tester,
  ) async {
    window(tester);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await tester.pumpWidget(app(entries: items(60)));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await wheel(tester, 600);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus!.debugLabel, isNot('NavItem 0'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem 0');
    expect(offset(tester), 600);
  }, variant: desktops);

  testWidgets('a dialog that closes gives the keyboard back to a row and '
      'leaves the list where it is', (tester) async {
    window(tester);
    Widget at(Object selected) => app(entries: items(60), selected: selected);
    await tester.pumpWidget(at(0));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();

    /// Opens the palette and leaves it by Escape, once [selected] is the
    /// current page.
    Future<void> palette(Object selected) async {
      unawaited(showCommandPalette(tester.element(find.text('Save'))));
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus!.debugLabel,
        isNot('NavItem 1'),
      );
      await tester.pumpWidget(at(selected));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem 1');
    }

    await palette(50);
    expectShown(tester, 50);
    await wheel(tester, -300);
    final from = offset(tester);
    await palette(50);
    expect(offset(tester), from);

    // A key goes on from that row, and brings it back.
    expectHidden(tester, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expectShown(tester, 2);
  }, variant: desktops);

  testWidgets('a key brings back the row it stays on, or comes back to, once '
      'scrolled away', (tester) async {
    window(tester);
    await tester.pumpWidget(app(entries: items(60), selected: 0));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (final (toEnd, back, row, by) in [
      (LogicalKeyboardKey.end, LogicalKeyboardKey.arrowDown, 59, -900.0),
      (LogicalKeyboardKey.home, LogicalKeyboardKey.arrowUp, 0, 900.0),
    ]) {
      await tester.sendKeyEvent(toEnd);
      await tester.pumpAndSettle();
      await wheel(tester, by);
      expectHidden(tester, row);
      await tester.sendKeyEvent(back);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem $row');
      expectShown(tester, row);
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await wheel(tester, -900);
    expectHidden(tester, 59);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem 59');
    expectShown(tester, 59);
  }, variant: desktops);

  testWidgets('a row the keyboard goes back to as a dialog closes stays in '
      'sight in a lower window', (tester) async {
    window(tester);
    await tester.pumpWidget(app(entries: items(60), selected: 0));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (var i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pumpAndSettle();
    unawaited(showCommandPalette(tester.element(find.text('Save'))));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    window(tester, const Size(1280, 400));
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem 12');
    expectShown(tester, 12);
  }, variant: desktops);

  testWidgets('a key brings its row into sight in a page that scrolls around '
      'the sidebar too', (tester) async {
    window(tester, const Size(1280, 480));
    final page = ScrollController();
    addTearDown(page.dispose);
    for (final (count, height) in [(14, 720.0), (60, 1400.0)]) {
      await tester.pumpWidget(
        app(
          entries: items(count),
          around: (shell) => SingleChildScrollView(
            controller: page,
            child: SizedBox(height: height, child: shell),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(LogicalKeyboardKey key, int row) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        final at = tile(tester, row);
        expect(at.top, greaterThanOrEqualTo(0), reason: '$row');
        expect(at.bottom, lessThanOrEqualTo(480), reason: '$row');
      }

      while (FocusManager.instance.primaryFocus?.debugLabel != 'NavItem 0') {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      for (var i = 1; i < count; i++) {
        await press(LogicalKeyboardKey.arrowDown, i);
      }
      await press(LogicalKeyboardKey.home, 0);
      await press(LogicalKeyboardKey.end, count - 1);
      await press(LogicalKeyboardKey.arrowUp, count - 2);
    }
  }, variant: desktops);

  testWidgets('a key pressed as the list still scrolls keeps its row in '
      'sight', (tester) async {
    window(tester);
    await tester.pumpWidget(app(entries: items(60)));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.debugLabel, 'NavItem 9');
    expectShown(tester, 9);
  }, variant: desktops);

  testWidgets('Page Down scrolls the list as the page builds', (tester) async {
    window(tester);
    Widget page() => app(entries: items(60), selected: 0);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(offset(tester), greaterThan(400));
  }, variant: desktops);

  testWidgets('Tab goes through the header, every row and the footer in '
      'order, wherever the rows are scrolled to', (tester) async {
    window(tester);
    await tester.pumpWidget(app(entries: items(30)));
    await tester.pumpAndSettle();
    await wheel(tester, 2000);
    final names = <String>[];
    for (var i = 0; i < 34; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = tester
          .getSemantics(
            find.byWidgetPredicate((w) => w is FocusRing && w.focused),
          )
          .label;
      names.add(focused);
    }
    expect(names, [
      'Switch',
      for (var i = 0; i < 30; i++) 'Item $i',
      'Jane Doe',
      'Save',
      'Switch',
    ]);
  }, variant: desktops);
}
