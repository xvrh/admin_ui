import 'dart:async';

import 'package:admin_ui/src/common/ui/popover.dart';
import 'package:admin_ui/src/common/ui/popover_menu.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _above = 400.0;

/// A text field that opens a list below it on a tap or ArrowDown, as an
/// app's own autocomplete would on a [Popover]: the field reveals itself as
/// it takes focus, which moves the page under the open list.
class _FieldWithList extends StatelessWidget {
  const _FieldWithList();

  @override
  Widget build(BuildContext context) {
    return Popover(
      autofocus: false,
      anchor: (context, controller) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): controller.open,
        },
        child: TextField(onTap: controller.open),
      ),
      content: (context, controller) => const TextFieldTapRegion(
        child: PopoverMenuSurface(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Text('Apple'), Text('Banana'), Text('Cherry')],
          ),
        ),
      ),
    );
  }
}

/// A page of 600px that scrolls, with a [_FieldWithList] [_above] from its
/// top.
Widget _page(ScrollController scroll) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      height: 600,
      child: SingleChildScrollView(
        controller: scroll,
        child: const Column(
          crossAxisAlignment: .start,
          children: [
            SizedBox(height: _above),
            SizedBox(width: 300, child: _FieldWithList()),
            SizedBox(height: 2000),
          ],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('a text field at the edge of a scroll view opens on the first '
      'click, the page scrolling to reveal it', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(_page(scroll));
    // The field's top edge on the viewport's: in view, but inside the
    // padding a text field keeps around its caret when it takes focus.
    scroll.jumpTo(_above);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();

    expect(scroll.offset, lessThan(_above), reason: 'the field revealed');
    expect(find.text('Banana'), findsOneWidget);
  });

  testWidgets('a text field tabbed into at the edge of a scroll view stays '
      'open when its list is opened while the page still moves', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(_page(scroll));
    scroll.jumpTo(_above);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    // The frame after focus starts the field's reveal, which moves the page
    // for a moment: the list opens while it does.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(scroll.position.isScrollingNotifier.value, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();

    expect(scroll.offset, lessThan(_above), reason: 'the field revealed');
    expect(find.text('Banana'), findsOneWidget);
  });

  testWidgets('while the field reveals itself, Escape or a wheel still '
      'closes the list', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(_page(scroll));

    Future<void> openAtTheEdge() async {
      scroll.jumpTo(_above);
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(scroll.position.isScrollingNotifier.value, isTrue);
      expect(find.text('Banana'), findsOneWidget);
    }

    await openAtTheEdge();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(scroll.position.isScrollingNotifier.value, isTrue);
    expect(find.text('Banana'), findsNothing, reason: 'Escape, at once');
    await tester.pumpAndSettle();

    await openAtTheEdge();
    final wheel = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      wheel.hover(tester.getTopLeft(find.byType(SingleChildScrollView))),
    );
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 40)));
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsNothing, reason: 'a wheel');
  });

  testWidgets('Escape closes a list opened once the reveal is over', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(_page(scroll));
    scroll.jumpTo(_above);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(scroll.offset, lessThan(_above), reason: 'the field revealed');
    expect(find.text('Banana'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsNothing);
  });

  // A drag starts with a press outside the list, which closes it whatever
  // the scroll does: these scroll the page without one.
  testWidgets('any other scroll of the page still closes the list', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(_page(scroll));
    scroll.jumpTo(_above - 200);
    await tester.pumpAndSettle();

    Future<void> open() async {
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsOneWidget);
    }

    await open();
    expect(scroll.offset, _above - 200, reason: 'no reveal mid-page');
    final wheel = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      wheel.hover(tester.getTopLeft(find.byType(SingleChildScrollView))),
    );
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 40)));
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsNothing, reason: 'a wheel');

    await open();
    unawaited(
      scroll.animateTo(
        scroll.offset + 40,
        duration: const Duration(milliseconds: 200),
        curve: Curves.linear,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsNothing, reason: 'the page animating');
  });
}
