import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An app with the scope mounted where the docs say: in MaterialApp.builder,
/// above the Navigator. [onTap] runs from a page button.
Widget _app(void Function(BuildContext) onTap, {int maxVisible = 3}) =>
    MaterialApp(
      builder: (context, navigator) =>
          ToastScope(maxVisible: maxVisible, child: navigator!),
      home: Scaffold(
        body: Builder(
          builder: (context) => Align(
            alignment: Alignment.bottomLeft,
            child: TextButton(
              onPressed: () => onTap(context),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// Where the card of the toast that says [message] is.
Rect _card(WidgetTester tester, String message) => tester.getRect(
  find.ancestor(of: find.text(message), matching: find.byType(Material)).first,
);

void _viewSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('layering', () {
    testWidgets('of() resolves from a dialog when mounted in the builder', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          (context) => showModal<void>(
            context,
            builder: (dialog) => Modal(
              title: 'Delete?',
              actions: [
                Button.danger(
                  'Delete',
                  onPressed: () =>
                      ToastScope.of(dialog).show(const Toast('Deleted.')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pump();
      expect(find.text('Deleted.'), findsOneWidget);
    });

    testWidgets('a toast raised under an open dialog stays clickable', (
      tester,
    ) async {
      var undone = false;
      late BuildContext page;
      await tester.pumpWidget(
        _app((context) {
          page = context;
          showModal<void>(
            context,
            builder: (_) => const Modal(title: 'Busy', message: 'Working…'),
          );
        }),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      ToastScope.of(page).show(
        Toast('Deleted.', actionLabel: 'Undo', onAction: () => undone = true),
      );
      await tester.pumpAndSettle();

      // The hit test lands on the toast's button, not the dialog's barrier.
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(undone, isTrue);
      expect(find.text('Busy'), findsOneWidget);
    });

    testWidgets('taps beside the cards reach the page', (tester) async {
      _viewSize(tester, const Size(800, 600));
      var tapped = 0;
      late BuildContext page;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, navigator) => ToastScope(child: navigator!),
          home: Builder(
            builder: (context) {
              page = context;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => tapped++,
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
      );
      ToastScope.of(page).show(const Toast('Saved.', duration: null));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsOneWidget);

      // In the stack's column, below its only card.
      await tester.tapAt(const Offset(800 - 100, 400));
      expect(tapped, 1);
    });

    for (final (where, spot) in <(String, Offset Function(Rect, Rect))>[
      ('beside a card', (newer, _) => newer.centerLeft - const Offset(8, 0)),
      ('under the last', (_, older) => older.bottomCenter + const Offset(0, 8)),
      (
        'between two',
        (newer, older) => (newer.bottomCenter + older.topCenter) / 2,
      ),
    ]) {
      testWidgets('a mouse $where is on the page: it clicks there and holds no '
          'toast', (tester) async {
        var clicked = 0;
        late BuildContext page;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, navigator) => ToastScope(child: navigator!),
            home: Builder(
              builder: (context) {
                page = context;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => clicked++,
                  child: const SizedBox.expand(),
                );
              },
            ),
          ),
        );
        ToastScope.of(page)
          ..show(const Toast('Older.'))
          ..show(const Toast('Newer.'));
        await tester.pumpAndSettle();
        final at = spot(_card(tester, 'Newer.'), _card(tester, 'Older.'));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: at);
        addTearDown(mouse.removePointer);
        await mouse.down(at);
        await mouse.up();
        expect(clicked, 1);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.byType(IconAction), findsNothing);
      }, variant: _desktop);
    }

    testWidgets('the wheel scrolls a stack taller than the window', (
      tester,
    ) async {
      _viewSize(tester, const Size(800, 200));
      await tester.pumpWidget(
        _app((context) {
          for (var i = 0; i < 6; i++) {
            ToastScope.of(context).show(Toast('Toast $i.', duration: null));
          }
        }, maxVisible: 6),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Toast 0.').hitTestable(), findsNothing);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.text('Toast 5.')),
          scrollDelta: const Offset(0, 1000),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Toast 0.').hitTestable(), findsOneWidget);
    }, variant: _desktop);
  });

  group('keyboard', () {
    Future<FocusNode> openWithFocusedTrigger(WidgetTester tester) async {
      await tester.pumpWidget(
        _app(
          (c) => ToastScope.of(c)
              .show(Toast('Deleted.', actionLabel: 'Undo', onAction: () {})),
        ),
      );
      final trigger = Focus.of(tester.element(find.text('go')));
      trigger.requestFocus();
      await tester.pump();
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(trigger.hasPrimaryFocus, isTrue);
      return trigger;
    }

    testWidgets('F8 reaches the toasts; Escape closes the focused one and '
        'goes back', (tester) async {
      final trigger = await openWithFocusedTrigger(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.f8);
      await tester.pump();
      final undo = Focus.of(tester.element(find.text('Undo')));
      expect(undo.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(trigger.hasPrimaryFocus, isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Deleted.'), findsNothing);
      expect(trigger.hasPrimaryFocus, isTrue);
    });

    testWidgets('Escape closes only the toast holding focus', (tester) async {
      late BuildContext page;
      await tester.pumpWidget(
        _app((context) {
          page = context;
          ToastScope.of(context)
            ..show(const Toast('Saved.', duration: null))
            ..show(Toast('Deleted.', actionLabel: 'Undo', onAction: () {}));
        }),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      Focus.of(tester.element(find.text('Undo'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Deleted.'), findsNothing);
      expect(find.text('Saved.'), findsOneWidget);
      ToastScope.of(page).dismissAll();
      await tester.pumpAndSettle();
    });

    testWidgets('closing the focused toast hands focus back', (tester) async {
      final trigger = await openWithFocusedTrigger(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.f8);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Deleted.'), findsNothing);
      expect(trigger.hasPrimaryFocus, isTrue);
    });
  });

  group('semantics', () {
    testWidgets('each toast is a live region; close reads "Dismiss"', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app((c) => ToastScope.of(c).show(const Toast('Draft saved.'))),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.text('Draft saved.')),
        isSemantics(isLiveRegion: true),
      );
      expect(find.bySemanticsLabel('Dismiss'), findsOneWidget);
      final close = tester.getRect(find.byType(IconAction));
      expect(close.width, greaterThanOrEqualTo(24));
      expect(close.height, greaterThanOrEqualTo(24));
      handle.dispose();
    });
  });

  group('timing', () {
    testWidgets('an info toast leaves after 4s', (tester) async {
      await tester.pumpWidget(
        _app((c) => ToastScope.of(c).show(const Toast('Saved.'))),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 3800));
      expect(find.text('Saved.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsNothing);
    });

    testWidgets('action and danger toasts default to 10s', (tester) async {
      expect(const Toast('x').duration, const Duration(seconds: 4));
      expect(
        Toast('x', actionLabel: 'Undo', onAction: () {}).duration,
        const Duration(seconds: 10),
      );
      expect(
        const Toast('x', severity: Severity.danger).duration,
        const Duration(seconds: 10),
      );
      expect(
        const Toast('x', duration: Duration(seconds: 2)).duration,
        const Duration(seconds: 2),
      );
      expect(const Toast('x', duration: null).duration, isNull);
    });

    testWidgets('a null duration is sticky', (tester) async {
      await tester.pumpWidget(
        _app(
          (c) => ToastScope.of(c).show(const Toast('Stays.', duration: null)),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 5));
      expect(find.text('Stays.'), findsOneWidget);
    });

    testWidgets('focus pauses the timer; blur resumes with what was left', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          (c) => ToastScope.of(c).show(
            Toast(
              'Deleted.',
              actionLabel: 'Undo',
              onAction: () {},
              duration: const Duration(seconds: 4),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));

      final undo = Focus.of(tester.element(find.text('Undo')));
      undo.requestFocus();
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Deleted.'), findsOneWidget);

      undo.unfocus();
      await tester.pump();
      // About a second was left: still there at 0.8s, gone after 1.2s.
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('Deleted.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Deleted.'), findsNothing);
    });

    testWidgets('hover pauses the timer too', (tester) async {
      await tester.pumpWidget(
        _app((c) => ToastScope.of(c).show(const Toast('Saved.'))),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Saved.')));
      addTearDown(mouse.removePointer);
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Saved.'), findsOneWidget);

      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Saved.'), findsNothing);
    });

    /// Two toasts at the top end: 'Shipped.' with its Undo and 10 s, and the
    /// newer 'Noted.' above it, whose 4 s run out first.
    Future<ToastHandle> showTwo(
      WidgetTester tester, {
      VoidCallback? onUndo,
    }) async {
      late ToastHandle older;
      await tester.pumpWidget(
        _app((c) {
          older = ToastScope.of(c).show(
            Toast('Shipped.', actionLabel: 'Undo', onAction: onUndo ?? () {}),
          );
          ToastScope.of(c).show(const Toast('Noted.'));
        }),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      return older;
    }

    Future<TestGesture> pointAt(WidgetTester tester, Finder target) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(target));
      await tester.pump();
      return mouse;
    }

    testWidgets('a pointer at rest where the toasts come in holds none, and an '
        'error shows at once', (tester) async {
      late ToastScopeState scope;
      await tester.pumpWidget(_app((c) => scope = ToastScope.of(c)));
      await tester.tap(find.text('go'));
      scope.show(const Toast('Saved.'));
      await tester.pumpAndSettle();
      final at = tester.getCenter(find.text('Saved.'));
      scope.dismissAll();
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: at);
      addTearDown(mouse.removePointer);
      for (var i = 0; i < 3; i++) {
        scope.show(const Toast('Saved.'));
        await tester.pumpAndSettle();
        expect(find.text('Saved.'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('Saved.'), findsNothing);
      }

      // Pressed, it stays for the click to come.
      var undone = 0;
      scope.show(
        Toast(
          'Moved.',
          duration: const Duration(seconds: 4),
          actionLabel: 'Undo',
          onAction: () => undone++,
          onDismiss: (_) => expect(undone, 1),
        ),
      );
      await tester.pumpAndSettle();
      await mouse.removePointer();
      await mouse.addPointer(location: tester.getCenter(find.text('Undo')));
      await tester.pump(const Duration(milliseconds: 3000));
      await mouse.down(tester.getCenter(find.text('Undo')));
      await tester.pump(const Duration(seconds: 2));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(undone, 1);

      // Three that stay fill the stack, under the same pointer.
      for (var i = 0; i < 3; i++) {
        scope.show(const Toast('Note.', duration: null));
      }
      await tester.pumpAndSettle();
      scope.show(const Toast('Could not save.', severity: Severity.danger));
      await tester.pumpAndSettle();
      expect(find.text('Could not save.'), findsOneWidget);
      scope.dismissAll();
      await tester.pumpAndSettle();
    }, variant: _desktop);

    testWidgets(
      'a toast stays under the pointer: no other leaves by its time',
      (tester) async {
        var undone = 0;
        await showTwo(tester, onUndo: () => undone++);
        final undo = tester.getCenter(find.text('Undo'));
        final mouse = await pointAt(tester, find.text('Undo'));
        addTearDown(mouse.removePointer);

        await tester.pump(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        expect(find.text('Noted.'), findsOneWidget);
        expect(tester.getCenter(find.text('Undo')), undo);
        await mouse.down(undo);
        await mouse.up();
        expect(undone, 1);
      },
      variant: _desktop,
    );

    testWidgets('each toast goes on with the time it had left', (tester) async {
      await showTwo(tester);
      await tester.pump(const Duration(seconds: 3));
      final mouse = await pointAt(tester, find.text('Shipped.'));
      addTearDown(mouse.removePointer);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Noted.'), findsOneWidget);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      // Less than a second was left to the one, less than seven to the other.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Noted.'), findsNothing);
      expect(find.text('Shipped.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Shipped.'), findsNothing);
    }, variant: _desktop);

    testWidgets('the keyboard on a toast keeps the others too', (tester) async {
      await showTwo(tester);
      Focus.of(tester.element(find.text('Undo'))).requestFocus();
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Noted.'), findsOneWidget);

      // Escape closes the one with the focus, and the other's time goes on.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Shipped.'), findsNothing);
      expect(find.text('Noted.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Noted.'), findsNothing);
    }, variant: _desktop);

    for (final (how, leave)
        in <(String, Future<void> Function(WidgetTester, ToastHandle))>[
          ('taken down by the app', (tester, older) async => older.dismiss()),
          (
            'closed',
            (tester, _) => tester.tap(
              find.byType(IconAction).last,
              kind: PointerDeviceKind.mouse,
            ),
          ),
          (
            'left by its action',
            (tester, _) =>
                tester.tap(find.text('Undo'), kind: PointerDeviceKind.mouse),
          ),
        ]) {
      testWidgets("a toast $how under the pointer and with the focus lets the "
          "others' time go on", (tester) async {
        final older = await showTwo(tester);
        final mouse = await pointAt(tester, find.text('Shipped.'));
        addTearDown(mouse.removePointer);
        Focus.of(tester.element(find.text('Undo'))).requestFocus();
        await tester.pump();
        await tester.pump(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        expect(find.text('Noted.'), findsOneWidget);

        await leave(tester, older);
        await tester.pumpAndSettle();
        expect(find.text('Shipped.'), findsNothing);
        expect(find.text('Noted.'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('Noted.'), findsNothing);
      }, variant: _desktop);
    }

    testWidgets("a pointer that leaves the window, and a finger's tap, stop no "
        'clock', (tester) async {
      await showTwo(tester);
      final mouse = await pointAt(tester, find.text('Shipped.'));
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Noted.'), findsOneWidget);

      await mouse.removePointer();
      await tester.pump();
      await tester.tap(find.text('Shipped.'));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Noted.'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Shipped.'), findsNothing);
    }, variant: _desktop);

    for (final keyboard in [false, true]) {
      final what = keyboard ? 'keyboard' : 'pointer';
      testWidgets('with the $what on a toast of a full stack, a newer one '
          'waits', (tester) async {
        final undone = <String>[];
        late ToastScopeState scope;
        await tester.pumpWidget(_app((c) => scope = ToastScope.of(c)));
        await tester.tap(find.text('go'));
        void show(String name) => scope.show(
          Toast(
            '$name.',
            actionLabel: 'Undo $name',
            onAction: () {
              undone.add(name);
              scope.show(Toast('$name is back.', duration: null));
            },
          ),
        );
        List<String> showing() => [
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: find.byType(ToastScope),
              matching: find.textContaining('.'),
            ),
          ))
            text.data!,
        ];
        ['A', 'B', 'C'].forEach(show);
        await tester.pumpAndSettle();
        expect(showing(), ['C.', 'B.', 'A.']);

        final undo = tester.getCenter(find.text('Undo A'));
        TestGesture? mouse;
        if (keyboard) {
          Focus.of(tester.element(find.text('Undo A'))).requestFocus();
          await tester.pump();
        } else {
          mouse = await pointAt(tester, find.text('Undo A'));
        }
        show('D');
        await tester.pumpAndSettle();
        expect(showing(), ['C.', 'B.', 'A.']);
        expect(tester.getCenter(find.text('Undo A')), undo);

        // What the action raises takes the place it frees.
        if (keyboard) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        } else {
          await mouse!.down(undo);
          await mouse.up();
        }
        await tester.pump();
        expect(undone, ['A']);
        expect(find.text('A is back.'), findsOneWidget);
        expect(find.text('D.'), findsNothing);

        await mouse?.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect(showing(), ['A is back.', 'D.', 'C.']);
        await mouse?.removePointer();
        scope.dismissAll();
        await tester.pumpAndSettle();
      }, variant: _desktop);
    }

    testWidgets('a newer toast finds a free place beside the one the pointer '
        'is on', (tester) async {
      await showTwo(tester);
      final mouse = await pointAt(tester, find.text('Shipped.'));
      ToastScope.of(tester.element(find.text('go')))
          .show(const Toast('Third.'));
      await tester.pumpAndSettle();
      expect(find.byType(IconAction), findsNWidgets(3));
      await mouse.removePointer();
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
    }, variant: _desktop);

    testWidgets('actions and dangers stay while assistive tech drives', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        _app((c) {
          ToastScope.of(c)
            ..show(const Toast('Failed.', severity: Severity.danger))
            ..show(Toast('Deleted.', actionLabel: 'Undo', onAction: () {}))
            ..show(const Toast('Saved.'));
        }),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(find.text('Failed.'), findsOneWidget);
      expect(find.text('Deleted.'), findsOneWidget);
      expect(find.text('Saved.'), findsNothing);
    });
  });

  group('stack', () {
    testWidgets('fits a 320px screen', (tester) async {
      _viewSize(tester, const Size(320, 640));
      await tester.pumpWidget(
        _app(
          (c) => ToastScope.of(c).show(
            Toast(
              'Item deleted from the collection.',
              actionLabel: 'Undo',
              onAction: () {},
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final card = tester.getRect(
        find
            .ancestor(
              of: find.text('Item deleted from the collection.'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(card.left, 16);
      expect(card.right, 320 - 16);
    });

    testWidgets('is 356 wide on a wide screen, docked to the end', (
      tester,
    ) async {
      _viewSize(tester, const Size(1200, 800));
      for (final direction in TextDirection.values) {
        late BuildContext page;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(direction),
            builder: (context, navigator) => Directionality(
              textDirection: direction,
              child: ToastScope(child: navigator!),
            ),
            home: Builder(
              builder: (context) {
                page = context;
                return const SizedBox.expand();
              },
            ),
          ),
        );
        ToastScope.of(page).show(const Toast('Saved.'));
        await tester.pumpAndSettle();
        final card = tester.getRect(
          find
              .ancestor(
                of: find.text('Saved.'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(card.width, 356, reason: '$direction');
        expect(card.top, 16, reason: '$direction');
        if (direction == TextDirection.ltr) {
          expect(card.right, 1200 - 16);
        } else {
          expect(card.left, 16);
        }
      }
    });

    testWidgets('shows the newest maxVisible; older ones wait', (tester) async {
      await tester.pumpWidget(
        _app((c) {
          for (var i = 1; i <= 5; i++) {
            ToastScope.of(c).show(Toast('Toast $i.', duration: null));
          }
        }),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Toast '), findsNWidgets(3));
      for (final i in [3, 4, 5]) {
        expect(find.text('Toast $i.'), findsOneWidget);
      }

      await tester.tap(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Toast 5.'),
                matching: find.byType(Material),
              )
              .first,
          matching: find.byType(IconAction),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Toast '), findsNWidgets(3));
      expect(find.text('Toast 2.'), findsOneWidget);
      expect(find.text('Toast 5.'), findsNothing);
    });
  });

  testWidgets('a scope mounted inside a page still works', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ToastScope(
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    ToastScope.of(context).show(const Toast('Saved.')),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Saved.'), findsOneWidget);
  });
}
