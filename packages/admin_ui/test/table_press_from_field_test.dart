import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A click from a text field onto a table's cell: the field gives the
/// keyboard up on a press outside it, and the table takes it.

class _Item(final int id, var String name) {
  num price = 5;
}

class const _Page({required final bool sliver}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final _items = [
    _Item(1, 'Wool coat'),
    _Item(2, 'Trail boots'),
    _Item(3, 'Leather watch'),
  ];

  @override
  Widget build(BuildContext context) {
    final columns = [
      TableColumn<_Item>(
        label: 'Name',
        flex: 1,
        cell: (r) => Text(r.name),
        editBuilder: (r, session) => TableTextEditor(
          session: session,
          value: r.name,
          onCommit: (name) => setState(() => r.name = name),
        ),
      ),
      TableColumn<_Item>(
        label: 'Price',
        flex: 1,
        cell: (r) => Text('Price ${r.price}'),
        editBuilder: (r, session) => TableTextEditor.number(
          session: session,
          value: r.price,
          onCommit: (price) => setState(() => r.price = price),
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        const InputField(label: 'Note'),
        const TextField(),
        Expanded(
          child: widget.sliver
              ? CustomScrollView(
                  slivers: [
                    SliverCollectionTable<_Item>(
                      rows: _items,
                      rowKey: (r) => r.id,
                      columns: columns,
                    ),
                  ],
                )
              : CollectionTable<_Item>(
                  rows: _items,
                  rowKey: (r) => r.id,
                  columns: columns,
                ),
        ),
      ],
    );
  }
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

String? _focus() => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  for (final sliver in [false, true]) {
    for (final scope in [false, true]) {
      group('${sliver ? 'SliverCollectionTable' : 'CollectionTable'}, '
          '${scope ? 'under' : 'without'} an AdminScope', () {
        Future<void> pump(WidgetTester tester) async {
          tester.view.physicalSize = const Size(1000, 600);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final page = Material(child: _Page(sliver: sliver));
          await tester.pumpWidget(
            MaterialApp(
              theme: buildAppTheme(defaultTokens),
              home: scope ? AdminScope(child: page) : page,
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> click(
          WidgetTester tester,
          Finder finder, {
          Duration hold = Duration.zero,
        }) async {
          final press = await tester.startGesture(
            tester.getCenter(finder),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump(hold);
          await press.up();
          // Past what could have been a double click.
          await tester.pump(kDoubleTapTimeout);
          await tester.pumpAndSettle();
        }

        for (final field in [0, 1]) {
          for (final hold in [0, 250]) {
            testWidgets(
              "from the ${field == 0 ? "kit's" : "app's"} field, held $hold "
              'ms',
              (tester) async {
                await pump(tester);
                await click(tester, find.byType(EditableText).at(field));
                expect(tester.testTextInput.hasAnyClients, isTrue);
                await click(
                  tester,
                  find.text('Leather watch'),
                  hold: Duration(milliseconds: hold),
                );
                expect(tester.testTextInput.hasAnyClients, isFalse);
                expect(_focus(), 'CollectionTable');
                await _press(tester, LogicalKeyboardKey.arrowUp);
                await _press(tester, LogicalKeyboardKey.f2);
                expect(
                  find.widgetWithText(TableTextEditor, 'Trail boots'),
                  findsOneWidget,
                );
              },
              variant: TargetPlatformVariant.desktop(),
            );
          }
        }

        testWidgets("from another cell's editor, which commits", (
          tester,
        ) async {
          await pump(tester);
          await click(tester, find.text('Wool coat'));
          await _press(tester, LogicalKeyboardKey.f2);
          tester.testTextInput.enterText('Rain coat');
          await click(tester, find.text('Leather watch'));
          expect(find.byType(TableTextEditor), findsNothing);
          expect(find.text('Rain coat'), findsOneWidget);
          expect(_focus(), 'CollectionTable');
          await _press(tester, LogicalKeyboardKey.f2);
          expect(
            find.widgetWithText(TableTextEditor, 'Leather watch'),
            findsOneWidget,
          );
        }, variant: TargetPlatformVariant.desktop());

        testWidgets('from an editor that refuses its value', (tester) async {
          await pump(tester);
          await click(tester, find.text('Price 5').first);
          await _press(tester, LogicalKeyboardKey.f2);
          tester.testTextInput.enterText('-');
          await click(tester, find.text('Leather watch'));
          expect(find.byType(TableTextEditor), findsOneWidget);
          // Escape drops the edit, wherever the keyboard is in the table.
          await _press(tester, LogicalKeyboardKey.escape);
          expect(find.byType(TableTextEditor), findsNothing);
          expect(find.text('Price 5'), findsNWidgets(3));
        }, variant: TargetPlatformVariant.desktop());
      });
    }
  }
}
