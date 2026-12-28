import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Pumps [page] at the top of a selectable page.
Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Directionality(
        textDirection: direction,
        child: AdminScope(
          child: Material(
            child: Align(alignment: AlignmentDirectional.topStart, child: page),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Reads what was last put on the clipboard.
String? Function() _clipboard(WidgetTester tester) {
  String? copied;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  return () => copied;
}

Future<void> _withControl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
}

/// What a mouse dragged from [from] to [to] and Ctrl+C put on the clipboard.
Future<String?> _copy(WidgetTester tester, Offset from, Offset to) async {
  final copied = _clipboard(tester);
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  for (var i = 1; i <= 20; i++) {
    await mouse.moveTo(Offset.lerp(from, to, i / 20)!);
    await tester.pump(const Duration(milliseconds: 10));
  }
  await mouse.up();
  await tester.pumpAndSettle();
  await _withControl(tester, LogicalKeyboardKey.keyC);
  return copied();
}

/// The point just before [part] in the line that reads [text].
Offset _before(WidgetTester tester, String text, String part) {
  final line = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(text), matching: find.byType(RichText)),
  );
  final at = TextPosition(offset: text.indexOf(part));
  return line.localToGlobal(line.getOffsetForCaret(at, Rect.zero)) +
      Offset(1, line.size.height / 2);
}

/// The whole of the page.
Future<String?> _copyAll(WidgetTester tester) =>
    _copy(tester, const Offset(1, 1), const Offset(799, 599));

Widget _lines(List<Widget> children) =>
    Column(crossAxisAlignment: .start, mainAxisSize: .min, children: children);

typedef _Customer = (String name, String street, String city);

const _customers = <_Customer>[
  ('Ada', '12 High Street', 'London'),
  ('Ben', '7 Mill Lane', 'York'),
];

Widget _table(List<_Customer> rows, {Widget Function(_Customer row)? name}) =>
    SizedBox(
      width: 700,
      height: 300,
      child: CollectionTable<_Customer>(
        rows: rows,
        rowKey: (row) => row.$1,
        columns: [
          TableColumn(
            id: 'name',
            label: 'Name',
            cell: name ?? (row) => Text(row.$1),
          ),
          TableColumn(
            id: 'street',
            label: 'Street',
            cell: (row) => Text(row.$2),
          ),
          TableColumn(
            id: 'city',
            label: 'City',
            align: AlignmentDirectional.centerEnd,
            cell: (row) => Text(row.$3),
          ),
        ],
      ),
    );

void main() {
  testWidgets('lines are copied as lines', (tester) async {
    await _pump(
      tester,
      _lines(const [Text('Ada Lovelace'), Text('12 High Street')]),
    );
    expect(await _copyAll(tester), 'Ada Lovelace\n12 High Street');
  });

  testWidgets('a part of a line starts and ends the copy', (tester) async {
    await _pump(
      tester,
      _lines(const [Text('Ada Lovelace'), Text('12 High Street')]),
    );
    final copied = await _copy(
      tester,
      _before(tester, 'Ada Lovelace', 'Lovelace'),
      _before(tester, '12 High Street', ' Street'),
    );
    expect(copied, 'Lovelace\n12 High');
  });

  testWidgets('rows of a table are copied as rows, a tab between two cells', (
    tester,
  ) async {
    await _pump(tester, _table(_customers));
    final copied = await _copy(
      tester,
      tester.getRect(find.text('Ada')).centerLeft,
      tester.getRect(find.text('York')).centerRight + const Offset(2, 0),
    );
    expect(copied, 'Ada\t12 High Street\tLondon\nBen\t7 Mill Lane\tYork');
  });

  testWidgets('a double-click selects a word of a table\'s cell', (
    tester,
  ) async {
    await _pump(tester, _table(_customers));
    final copied = _clipboard(tester);
    final street = _before(tester, '12 High Street', 'High');
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(street, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();
    await _withControl(tester, LogicalKeyboardKey.keyC);
    expect(copied(), 'High');
  });

  testWidgets('a cell of two lines keeps its row in one', (tester) async {
    await _pump(
      tester,
      _table(
        _customers,
        name: (row) => _lines([Text(row.$1), const Text('Customer')]),
      ),
    );
    final copied = await _copy(
      tester,
      tester.getRect(find.text('Ada')).topLeft + const Offset(0, 1),
      tester.getRect(find.text('Customer').last).bottomRight +
          const Offset(500, 0),
    );
    expect(
      copied,
      'Ada Customer\t12 High Street\tLondon\n'
      'Ben Customer\t7 Mill Lane\tYork',
    );
  });

  testWidgets('a cell of two lines is copied alone, as two lines', (
    tester,
  ) async {
    await _pump(
      tester,
      _table(
        _customers,
        name: (row) => _lines([Text(row.$1), const Text('Customer')]),
      ),
    );
    final copied = await _copy(
      tester,
      tester.getRect(find.text('Ada')).topLeft + const Offset(0, 1),
      tester.getRect(find.text('Customer').first).bottomRight -
          const Offset(1, 1),
    );
    expect(copied, 'Ada\nCustomer');
  });

  testWidgets('a drag that ends low in a cell selects nothing beside it', (
    tester,
  ) async {
    await _pump(tester, _table(_customers));
    final copied = await _copy(
      tester,
      tester.getRect(find.text('Ada')).topLeft + const Offset(0, 1),
      tester.getRect(find.text('Ada')).bottomRight + const Offset(20, 8),
    );
    expect(copied, 'Ada');
  });

  testWidgets('a drag back up a table selects the same', (tester) async {
    await _pump(
      tester,
      _table(
        _customers,
        name: (row) => _lines([Text(row.$1), const Text('Customer')]),
      ),
    );
    final copied = await _copy(
      tester,
      tester.getRect(find.text('York')).bottomRight - const Offset(1, 1),
      tester.getRect(find.text('Ada')).topLeft + const Offset(0, 1),
    );
    expect(
      copied,
      'Ada Customer\t12 High Street\tLondon\n'
      'Ben Customer\t7 Mill Lane\tYork',
    );
  });

  testWidgets('a drag goes through a table to the text after it', (
    tester,
  ) async {
    await _pump(
      tester,
      _lines([
        const Text('Before'),
        SizedBox(width: 700, height: 150, child: _table(_customers)),
        const Text('After'),
      ]),
    );
    final copied = await _copy(
      tester,
      tester.getRect(find.text('Before')).topLeft + const Offset(0, 1),
      tester.getRect(find.text('After')).bottomRight - const Offset(1, 1),
    );
    expect(
      copied,
      'Before\nAda\t12 High Street\tLondon\nBen\t7 Mill Lane\tYork\nAfter',
    );
  });

  testWidgets('and so does one back from the text after it', (tester) async {
    await _pump(
      tester,
      _lines([
        const Text('Before'),
        SizedBox(width: 700, height: 150, child: _table(_customers)),
        const Text('After'),
      ]),
    );
    final copied = await _copy(
      tester,
      tester.getRect(find.text('After')).bottomRight - const Offset(1, 1),
      tester.getRect(find.text('Before')).topLeft + const Offset(0, 1),
    );
    expect(
      copied,
      'Before\nAda\t12 High Street\tLondon\nBen\t7 Mill Lane\tYork\nAfter',
    );
  });

  testWidgets('an empty cell keeps its column', (tester) async {
    await _pump(
      tester,
      _table(const [('Ada', '', 'London'), ('Ben', '7 Mill Lane', 'York')]),
    );
    final copied = await _copy(
      tester,
      tester.getRect(find.text('Ada')).topLeft + const Offset(0, 1),
      tester.getRect(find.text('York')).bottomRight - const Offset(0, 1),
    );
    expect(copied, 'Ada\t\tLondon\nBen\t7 Mill Lane\tYork');
  });

  testWidgets('rows that a table scrolled away as they were selected are '
      'copied as rows', (tester) async {
    await _pump(
      tester,
      _table([
        for (var i = 0; i < 60; i++) ('Name $i', 'Street $i', 'City $i'),
      ]),
    );
    final copied = _clipboard(tester);
    final box = tester.getRect(find.byType(CollectionTable<_Customer>));
    final drag = await tester.startGesture(
      tester.getRect(find.text('Name 0')).topLeft + const Offset(0, 1),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(tester.getCenter(find.text('City 1')));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await drag.moveTo(Offset(box.right - 2, box.bottom + 20 + i % 2));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('Name 0').hitTestable(), findsNothing);
    await _withControl(tester, LogicalKeyboardKey.keyC);
    final rows = copied()!.split('\n');
    expect(rows.length, greaterThan(12));
    for (final (i, row) in rows.take(rows.length - 1).indexed) {
      expect(row, 'Name $i\tStreet $i\tCity $i');
    }

    // Lets the rows out of sight go: Flutter's table asserts when it is taken
    // away with some.
    await tester.tapAt(const Offset(790, 590), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  });

  testWidgets('an avatar\'s initials are left out', (tester) async {
    await _pump(
      tester,
      const Row(
        children: [
          Avatar(name: 'Ada Lovelace'),
          Text('Ada Lovelace'),
        ],
      ),
    );
    expect(await _copyAll(tester), 'Ada Lovelace');
  });

  testWidgets('a line that reads from the right is copied from the right', (
    tester,
  ) async {
    // By the keyboard: Flutter's own area selects nothing by a drag over
    // several texts to a line there.
    await _pump(tester, _table(_customers), direction: TextDirection.rtl);
    await tester.tapAt(
      tester.getCenter(find.text('Ada')),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    final copied = _clipboard(tester);
    await _withControl(tester, LogicalKeyboardKey.keyA);
    await _withControl(tester, LogicalKeyboardKey.keyC);
    expect(
      copied(),
      endsWith('Ada\t12 High Street\tLondon\nBen\t7 Mill Lane\tYork'),
    );
  });

  group('two texts on one line', () {
    for (final (name, gap, between) in [
      ('that touch are copied as one', 0.0, ''),
      ('side by side have a space between', 6.0, ' '),
      ('in two columns have a tab between', 40.0, '\t'),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(
          tester,
          Row(
            children: [
              const Text('12'),
              SizedBox(width: gap),
              const Text('kg'),
            ],
          ),
        );
        expect(await _copyAll(tester), '12${between}kg');
      });
    }

    testWidgets('get no second space', (tester) async {
      await _pump(
        tester,
        const Row(children: [Text('Total: '), SizedBox(width: 6), Text('12')]),
      );
      expect(await _copyAll(tester), 'Total: 12');
    });

    testWidgets('are told apart by their words, not by their slots', (
      tester,
    ) async {
      await _pump(
        tester,
        const Row(
          children: [
            Expanded(child: Text('Status')),
            Expanded(child: Text('Paid')),
          ],
        ),
      );
      expect(await _copyAll(tester), 'Status\tPaid');
    });

    testWidgets('are on one whatever their size', (tester) async {
      await _pump(
        tester,
        const Row(
          crossAxisAlignment: .baseline,
          textBaseline: .alphabetic,
          children: [
            Text('42', style: TextStyle(fontSize: 40)),
            SizedBox(width: 6),
            Text('orders', style: TextStyle(fontSize: 12)),
          ],
        ),
      );
      expect(await _copyAll(tester), '42 orders');
    });
  });

  testWidgets('a value on several lines stays beside its label', (
    tester,
  ) async {
    await _pump(
      tester,
      _lines(const [
        Row(
          crossAxisAlignment: .start,
          children: [
            SizedBox(width: 120, child: Text('Address')),
            Text('12 High Street\nLondon'),
          ],
        ),
        Row(
          children: [
            SizedBox(width: 120, child: Text('Phone')),
            Text('555 0100'),
          ],
        ),
      ]),
    );
    expect(
      await _copyAll(tester),
      'Address\t12 High Street\nLondon\nPhone\t555 0100',
    );
  });

  testWidgets('a paragraph stays whole, where it wraps and around a widget '
      'among its words', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        width: 160,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'The order that '),
              WidgetSpan(child: Text('Ada')),
              TextSpan(text: ' placed on Monday has been shipped'),
            ],
          ),
        ),
      ),
    );
    expect(
      await _copyAll(tester),
      'The order that Ada placed on Monday has been shipped',
    );
  });

  testWidgets('text that is not drawn is left out', (tester) async {
    await _pump(
      tester,
      _lines(const [
        Text('Shown'),
        Opacity(opacity: 0, child: Text('At no opacity')),
        Offstage(child: Text('Offstage')),
        Visibility.maintain(visible: false, child: Text('Hidden')),
        Text('Shown too'),
      ]),
    );
    expect(await _copyAll(tester), 'Shown\nShown too');
  });

  testWidgets('rows that a list scrolled away as they were selected are '
      'copied as lines', (tester) async {
    await _pump(
      tester,
      SizedBox(
        height: 200,
        child: ListView.builder(
          itemCount: 60,
          itemExtent: 40,
          itemBuilder: (context, i) => Row(
            children: [
              SizedBox(width: 120, child: Text('Order $i')),
              Text('Shipped $i'),
            ],
          ),
        ),
      ),
    );
    final copied = _clipboard(tester);
    final mouse = await tester.startGesture(
      const Offset(1, 5),
      kind: PointerDeviceKind.mouse,
    );
    final list = tester.state<ScrollableState>(find.byType(Scrollable));
    // Past the bottom edge, where the list scrolls for the drag.
    for (var i = 0; i < 400 && list.position.pixels < 1500; i++) {
      await mouse.moveTo(Offset(300, i.isEven ? 215 : 216));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('Order 0'), findsNothing, reason: 'nothing scrolled');
    await _withControl(tester, LogicalKeyboardKey.keyC);
    final lines = copied()!.split('\n');
    expect(lines.length, greaterThan(35));
    expect(lines, [
      for (var i = 0; i < lines.length; i++) 'Order $i\tShipped $i',
    ]);
  });

  group('a form is copied without what its fields show:', () {
    for (final (name, field) in <(String, Widget)>[
      (
        'the hint of a filled field',
        const InputField(value: 'Ada', hint: 'Customer name'),
      ),
      ('the hint of an empty field', const InputField(hint: 'Customer name')),
      (
        'the hint of a code editor, and its line numbers',
        const CodeBody(value: '', hint: 'Customer name', showFooter: false),
      ),
      (
        'the template of a masked field',
        MaskedDateField(value: null, onChanged: (_) {}),
      ),
    ]) {
      testWidgets(name, (tester) async {
        await _pump(
          tester,
          SizedBox(
            width: 400,
            child: _lines([
              const Text('Order 1042'),
              field,
              const Text('Shipped on Monday'),
            ]),
          ),
        );
        final last = tester.getRect(find.text('Shipped on Monday'));
        expect(
          await _copy(tester, const Offset(1, 1), last.centerRight),
          'Order 1042\nShipped on Monday',
        );
      });
    }
  });
}
