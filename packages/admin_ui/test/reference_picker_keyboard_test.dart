import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The picker that links a record, from its search box: up and down move the
// highlight, and Enter picks the row it is on.

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

const _names = ['Alpha', 'Beta', 'Bento', 'Gamma', 'Delta'];

/// How long a search takes.
const _answer = Duration(milliseconds: 100);

/// How long after the last key it starts.
const _typed = Duration(milliseconds: 250);

/// A picker of names over [_names], [single] or a list, open and with the
/// keyboard in its search box.
class _Picker {
  _Picker(
    this.tester, {
    this.linked = const [],
    this.maxItems,
    this.names = _names,
    this.pageSize = 100,
    this.onCreate,
    this.late = false,
    this.onPick,
    this.inSheet = false,
  }) {
    addTearDown(next.dispose);
  }

  final WidgetTester tester;
  final List<String> names;

  /// How many names a page of results holds.
  final int pageSize;
  final int? maxItems;
  final Future<String?> Function(String text)? onCreate;

  /// Whether the host has not taken what is picked yet: with no more to link,
  /// a field that has takes its picker away.
  final bool late;

  /// What the host does as it takes a pick, beside storing it.
  final void Function(_Picker picker, BuildContext context)? onPick;

  /// Whether the field is in a side sheet over the button before it.
  final bool inSheet;

  /// The field after the picker's, there with an [onPick].
  final next = FocusNode();
  List<String> linked;

  /// What was picked last, which a [late] host has yet to show.
  late List<String> asked;

  /// Whether the field is disabled as it is changed, while the host saves it.
  bool saves = false;
  bool enabled = true;
  late StateSetter update;

  /// How often the button before the field, used just before it, was pressed.
  int tops = 0;

  Future<ReferencePage<String>> _search(String query, {String? cursor}) async {
    await Future<void>.delayed(_answer);
    final found = [
      for (final name in names)
        if (name.toLowerCase().contains(query.toLowerCase())) name,
    ];
    final from = int.parse(cursor ?? '0');
    final to = from + pageSize;
    return ReferencePage(
      found.skip(from).take(pageSize).toList(),
      nextCursor: to < found.length ? '$to' : null,
    );
  }

  /// Opens it from the keyboard, or with the [mouse].
  Future<void> open({bool mouse = false}) async {
    final field = StatefulBuilder(
      builder: (context, setState) {
        update = setState;
        return ReferenceBody<String, String>(
          enabled: enabled,
          value: linked,
          maxItems: maxItems,
          idOf: (name) => name,
          resolve: (ids) async => [...ids],
          search: _search,
          tile: (context, name) => Text(name),
          onCreate: onCreate,
          onChanged: (v) {
            setState(() {
              asked = v;
              if (!late) linked = v;
              enabled = !saves;
            });
            onPick?.call(this, context);
          },
        );
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: ModalAnchor(
          child: Scaffold(
            body: Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(
                width: 480,
                child: Column(
                  children: [
                    Button('Top', onPressed: () => tops++),
                    if (inSheet)
                      Builder(
                        builder: (context) => Button(
                          'Open',
                          onPressed: () => ModalAnchor.of(context)
                              .showSheet<void>(
                                builder: (_) => Material(child: field),
                              ),
                        ),
                      )
                    else
                      field,
                    if (onPick != null) InputField(focusNode: next),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Focus.of(tester.element(find.text('Top'))).requestFocus();
    await tester.pump();
    if (inSheet) {
      await tester.tap(find.text('Open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    }
    // Its one row's button to replace it, or the button after the rows.
    final trigger = maxItems == 1 && linked.isNotEmpty
        // The first is the button, the other its tooltip.
        ? find.bySemanticsLabel('Replace').first
        : find.text('Link…');
    if (mouse) {
      await tester.tap(trigger, kind: PointerDeviceKind.mouse);
    } else {
      Focus.of(tester.element(trigger)).requestFocus();
      await tester.pump();
      await key(LogicalKeyboardKey.enter);
    }
    await tester.pumpAndSettle();
    expect(typing, isTrue);
  }

  bool get isOpen => find.byType(PopoverMenuSurface).evaluate().isNotEmpty;

  /// Whether the search box has the keyboard.
  bool get typing => tester
      .widget<EditableText>(
        find.descendant(
          of: find.byType(PopoverMenuSurface),
          matching: find.byType(EditableText),
        ),
      )
      .focusNode
      .hasPrimaryFocus;

  Finder row(String text) => find.descendant(
    of: find.byType(PopoverMenuSurface),
    matching: find.text(text, findRichText: true),
  );

  /// The rows drawn highlighted, by their text.
  List<String> get lit => [
    for (final text in [...names, 'Load more', 'Create “new”'])
      if (row(text).evaluate().isNotEmpty)
        if (_fill(text) case final fill
            when fill != Colors.transparent &&
                fill != defaultTokens.palette.primaryFaint)
          text,
  ];

  Color? _fill(String text) => tester
      .widget<Material>(
        find.ancestor(of: row(text), matching: find.byType(Material)).first,
      )
      .color;

  /// Types over what is in the box, and does not wait for the results.
  Future<void> type(String text) async {
    tester.testTextInput.enterText(text);
    await tester.pump();
  }

  Future<void> search(String text) async {
    await type(text);
    await tester.pump(_typed);
    await tester.pumpAndSettle();
  }

  Future<void> key(LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  /// Enter as an engine delivers it to a text field: the key, then, had
  /// nothing taken it, the field's action.
  Future<void> enter() async {
    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    if (!handled && isOpen) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    }
    await tester.pump();
  }
}

void main() {
  testWidgets('the first result is highlighted, down and up move it, and '
      'Enter links it and closes the picker', (tester) async {
    final picker = _Picker(tester, maxItems: 1);
    await picker.open();
    expect(picker.lit, ['Alpha']);
    await picker.search('be');
    expect(picker.lit, ['Beta']);
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Bento']);
    expect(picker.typing, isTrue);
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Beta'], reason: 'round the end');
    await picker.key(LogicalKeyboardKey.arrowUp);
    expect(picker.lit, ['Bento']);

    await picker.enter();
    await tester.pumpAndSettle();
    expect(picker.linked, ['Bento']);
    expect(picker.isOpen, isFalse);

    // Opened again, it is on the one that is linked.
    await picker.open();
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Gamma']);
  }, variant: _desktop);

  testWidgets('the keys do nothing until the results of what was typed are '
      'in', (tester) async {
    final picker = _Picker(tester, maxItems: 1);
    await picker.open();
    await picker.type('ga');
    expect(picker.row('Alpha'), findsOneWidget, reason: 'not searched yet');
    expect(picker.lit, isEmpty);
    await picker.enter();
    await picker.key(LogicalKeyboardKey.arrowDown);
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, isEmpty, reason: 'Alpha is no answer to "ga"');
    await picker.enter();
    await tester.pump(_typed);
    expect(picker.row('Alpha'), findsNothing, reason: 'searching');
    await picker.enter();
    expect(picker.linked, isEmpty);
    expect(picker.typing, isTrue);

    await tester.pumpAndSettle();
    expect(picker.lit, ['Gamma']);
    await picker.enter();
    await tester.pumpAndSettle();
    expect(picker.linked, ['Gamma']);
  }, variant: _desktop);

  testWidgets('the keys are an input method\'s while it composes a word', (
    tester,
  ) async {
    final picker = _Picker(tester, maxItems: 1);
    await picker.open();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'be',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pump(_typed);
    await tester.pumpAndSettle();
    expect(picker.lit, ['Beta']);
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Beta'], reason: 'down goes through its suggestions');
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
    await tester.pumpAndSettle();
    expect(picker.linked, isEmpty, reason: 'Enter takes the word');
    expect(picker.isOpen, isTrue);

    await picker.search('be');
    await picker.enter();
    await tester.pumpAndSettle();
    expect(picker.linked, ['Beta']);
  }, variant: _desktop);

  group('a pick that closes the picker leaves the keyboard on', () {
    /// Picks the first row with Enter, held down, and returns where the
    /// keyboard is then.
    Future<Rect> pick(WidgetTester tester, _Picker picker) async {
      await picker.open();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picker.isOpen, isFalse);
      final linked = picker.linked;
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      expect(picker.linked, linked, reason: 'Enter is only held');
      expect(picker.isOpen, isFalse);
      expect(picker.tops, 0);
      return FocusManager.instance.primaryFocus!.rect;
    }

    /// The button [label] of row [row]. Its tooltip, which is up while it has
    /// the keyboard, comes after them all.
    Rect button(WidgetTester tester, String label, {int row = 0}) =>
        tester.getRect(find.bySemanticsLabel(label).at(row));

    testWidgets('the Replace button of a single reference', (tester) async {
      final picker = _Picker(tester, maxItems: 1);
      final at = await pick(tester, picker);
      expect(picker.linked, ['Alpha']);
      expect(at, button(tester, 'Replace'));
      await picker.enter();
      await tester.pumpAndSettle();
      expect(picker.typing, isTrue, reason: 'it opens the picker again');
      expect(picker.tops, 0);
    }, variant: _desktop);

    testWidgets('the last row of a list that is full, where Enter does nothing '
        'and from which Tab goes to its button', (tester) async {
      final picker = _Picker(tester, linked: ['Delta'], maxItems: 2);
      final at = await pick(tester, picker);
      expect(picker.linked, ['Delta', 'Alpha']);
      expect(at.contains(tester.getCenter(find.text('Alpha'))), isTrue);
      await picker.enter();
      await picker.key(LogicalKeyboardKey.space);
      expect(picker.linked, ['Delta', 'Alpha']);
      await picker.key(LogicalKeyboardKey.tab);
      expect(
        FocusManager.instance.primaryFocus!.rect,
        button(tester, 'Remove', row: 1),
      );
      await picker.enter();
      expect(picker.linked, ['Delta']);
    }, variant: _desktop);
  });

  group('a pick that the host shows once it is saved leaves the keyboard on '
      'Replace:', () {
    for (final (how, mouse, saves) in [
      ('with the keys', false, false),
      ('with the mouse', true, false),
      ('in a field disabled until then', false, true),
      ('a record made of what was typed', false, false),
    ]) {
      testWidgets(how, (tester) async {
        final picker = _Picker(
          tester,
          maxItems: 1,
          late: true,
          onCreate: how.startsWith('a record') ? (text) async => text : null,
        )..saves = saves;
        await picker.open(mouse: mouse);
        if (picker.onCreate != null) await picker.search('new');
        if (mouse) {
          await tester.tap(picker.row('Alpha'), kind: PointerDeviceKind.mouse);
        } else {
          await picker.enter();
        }
        await tester.pumpAndSettle();
        expect(picker.linked, isEmpty);
        expect(find.text('Link…'), findsOneWidget);
        picker.update(() {
          picker.linked = picker.asked;
          picker.enabled = true;
        });
        await tester.pumpAndSettle();
        expect(
          FocusManager.instance.primaryFocus!.rect,
          tester.getRect(find.bySemanticsLabel('Replace').first),
        );
        expect(picker.tops, 0);
      }, variant: _desktop);
    }
  });

  group(
    'what the app opens or asks for as it takes a pick has the keyboard:',
    () {
      /// Picks the first record of a [picker] that was opened.
      final ways = <String, Future<void> Function(_Picker picker)>{
        'with the mouse': (picker) => picker.tester.tap(
          picker.row('Alpha'),
          kind: PointerDeviceKind.mouse,
        ),
        'with the keys': (picker) => picker.enter(),
        'with Tab': (picker) async {
          await picker.key(LogicalKeyboardKey.tab);
          await picker.key(LogicalKeyboardKey.enter);
        },
        'of a record it creates': (picker) async {
          await picker.search('new');
          await picker.enter();
        },
      };
      final overs = <String, void Function(BuildContext context)>{
        'a dialog': (context) => showDialog<void>(
          context: context,
          builder: (_) => const Dialog(child: Text('Over')),
        ),
        'a page': (context) => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const Text('Over')),
        ),
      };
      void expectOver(WidgetTester tester) => expect(
        FocusManager.instance.primaryFocus,
        FocusScope.of(tester.element(find.text('Over'))),
      );
      // A single reference, and a list that the pick fills.
      for (final maxItems in [1, 2]) {
        for (final MapEntry(key: way, value: pick) in ways.entries) {
          final how = '$way, ${maxItems == 1 ? 'single' : 'in a list'}';

          Future<_Picker> picked(
            WidgetTester tester,
            void Function(_Picker picker, BuildContext context) onPick, {
            bool inSheet = false,
          }) async {
            final picker = _Picker(
              tester,
              linked: [if (maxItems > 1) 'Delta'],
              maxItems: maxItems,
              onCreate: (text) async => text,
              onPick: onPick,
              inSheet: inSheet,
            );
            await picker.open(mouse: way.endsWith('mouse'));
            await pick(picker);
            await tester.pumpAndSettle();
            expect(picker.linked, hasLength(maxItems));
            return picker;
          }

          for (final MapEntry(key: over, value: open) in overs.entries) {
            for (final inSheet in [false, true]) {
              testWidgets('$over, $how${inSheet ? ', in a side sheet' : ''}', (
                tester,
              ) async {
                final picker = await picked(
                  tester,
                  (_, page) => open(page),
                  inSheet: inSheet,
                );
                expectOver(tester);
                await picker.key(LogicalKeyboardKey.enter);
                expect(picker.isOpen, isFalse);
                if (over == 'a dialog') {
                  await picker.key(LogicalKeyboardKey.escape);
                  await tester.pumpAndSettle();
                  expect(find.text('Over'), findsNothing);
                }
                expect(picker.tops, 0);
              }, variant: _desktop);
            }
          }

          testWidgets('the next field, $how', (tester) async {
            final picker = await picked(
              tester,
              (picker, _) => picker.next.requestFocus(),
            );
            expect(picker.next.hasPrimaryFocus, isTrue);
          }, variant: _desktop);

          testWidgets('the next field, after the frame, $how', (tester) async {
            final picker = await picked(
              tester,
              (picker, _) => WidgetsBinding.instance.addPostFrameCallback(
                (_) => picker.next.requestFocus(),
              ),
            );
            expect(picker.next.hasPrimaryFocus, isTrue);
          }, variant: _desktop);
        }
      }

      for (final after in ['the next field', 'a dialog']) {
        testWidgets('$after, with a pick shown once it is saved', (
          tester,
        ) async {
          final picker = _Picker(
            tester,
            maxItems: 1,
            late: true,
            onPick: (_, _) {},
          );
          await picker.open();
          await picker.enter();
          await tester.pumpAndSettle();
          expect(Focus.of(tester.element(find.text('Link…'))).hasFocus, isTrue);
          picker.update(() => picker.linked = picker.asked);
          if (after == 'a dialog') {
            overs[after]!(
              tester.element(find.byType(ReferenceBody<String, String>)),
            );
          } else {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => picker.next.requestFocus(),
            );
          }
          await tester.pumpAndSettle();
          expect(picker.linked, ['Alpha']);
          if (after == 'a dialog') {
            expectOver(tester);
          } else {
            expect(picker.next.hasPrimaryFocus, isTrue);
          }
        }, variant: _desktop);
      }
    },
  );

  testWidgets(
    'a pick shown in a field that is still disabled gives the keyboard to no '
    'other control',
    (tester) async {
      final picker = _Picker(tester, maxItems: 1, late: true)..saves = true;
      await picker.open();
      await picker.enter();
      await tester.pumpAndSettle();
      picker.update(() => picker.linked = picker.asked);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Replace'), findsNothing);
      await picker.enter();
      expect(picker.tops, 0);
    },
    variant: _desktop,
  );

  testWidgets('a field its pick disabled takes no keyboard as it comes back', (
    tester,
  ) async {
    final picker = _Picker(tester, maxItems: 1)..saves = true;
    await picker.open();
    await picker.enter();
    await tester.pumpAndSettle();
    expect(picker.linked, ['Alpha']);
    final top = Focus.of(tester.element(find.text('Top')))..requestFocus();
    await tester.pump();
    picker.update(() => picker.enabled = true);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Replace'), findsOneWidget);
    expect(top.hasPrimaryFocus, isTrue);
  }, variant: _desktop);

  testWidgets('a record made of what was typed leaves the keyboard on the '
      'button that adds another', (tester) async {
    final picker = _Picker(
      tester,
      linked: ['Delta'],
      onCreate: (text) async => text,
    );
    await picker.open(mouse: true);
    await picker.search('new');
    await picker.enter();
    await tester.pumpAndSettle();
    expect(picker.linked, ['Delta', 'new']);
    expect(picker.isOpen, isFalse);
    expect(Focus.of(tester.element(find.text('Link…'))).hasFocus, isTrue);
    expect(picker.tops, 0);
  }, variant: _desktop);

  for (final mouse in [false, true]) {
    testWidgets('a record that comes once the picker was closed with Escape, '
        'opened with the ${mouse ? 'mouse' : 'keys'}, leaves the keyboard on '
        'Replace', (tester) async {
      final made = Completer<String?>();
      final picker = _Picker(tester, maxItems: 1, onCreate: (_) => made.future);
      await picker.open(mouse: mouse);
      await picker.search('new');
      await picker.enter();
      await picker.key(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(picker.isOpen, isFalse);
      made.complete('new');
      await tester.pumpAndSettle();
      expect(picker.linked, ['new']);
      expect(
        FocusManager.instance.primaryFocus!.rect,
        tester.getRect(find.bySemanticsLabel('Replace').first),
      );
      await picker.enter();
      await tester.pumpAndSettle();
      expect(picker.typing, isTrue, reason: 'it opens the picker again');
      expect(picker.tops, 0);
    }, variant: _desktop);
  }

  testWidgets('Enter with nothing found stays in the box', (tester) async {
    final picker = _Picker(tester, maxItems: 1);
    await picker.open();
    await picker.search('zzz');
    expect(find.text('No results'), findsOneWidget);
    await picker.key(LogicalKeyboardKey.arrowDown);
    await picker.enter();
    expect(picker.linked, isEmpty);
    expect(picker.typing, isTrue);
  }, variant: _desktop);

  testWidgets('a list takes and drops several, open and with the keyboard in '
      'the box', (tester) async {
    final picker = _Picker(tester, linked: ['Delta']);
    await picker.open();
    await picker.enter();
    expect(picker.linked, ['Delta', 'Alpha']);
    await picker.key(LogicalKeyboardKey.arrowDown);
    await picker.enter();
    expect(picker.linked, ['Delta', 'Alpha', 'Beta']);
    await picker.enter();
    expect(picker.linked, ['Delta', 'Alpha']);
    expect(picker.lit, ['Beta'], reason: 'the highlight stays where it is');
    await picker.key(LogicalKeyboardKey.arrowUp);
    await picker.enter();
    expect(picker.linked, ['Delta']);
    expect(picker.isOpen, isTrue);
    expect(picker.typing, isTrue);
  }, variant: _desktop);

  for (final mouse in [false, true]) {
    final how = mouse ? 'with the mouse' : 'with the keys';

    testWidgets('a list that was empty stays open as it takes its first and '
        'drops its last, $how', (tester) async {
      final picker = _Picker(tester);
      await picker.open(mouse: mouse);
      Future<void> pick(String name) async {
        if (mouse) {
          await tester.tap(picker.row(name), kind: PointerDeviceKind.mouse);
        } else {
          while (!picker.lit.contains(name)) {
            await picker.key(LogicalKeyboardKey.arrowDown);
          }
          await picker.enter();
        }
        await tester.pumpAndSettle();
        expect(picker.isOpen, isTrue);
        expect(picker.typing, isTrue);
      }

      await pick('Alpha');
      expect(picker.linked, ['Alpha']);
      await pick('Beta');
      expect(picker.linked, ['Alpha', 'Beta']);
      await pick('Alpha');
      await pick('Beta');
      expect(picker.linked, isEmpty);
      await pick('Gamma');
      expect(picker.linked, ['Gamma']);

      // The button is under the row by now.
      await picker.key(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(picker.isOpen, isFalse);
      expect(picker.linked, ['Gamma']);
      expect(Focus.of(tester.element(find.text('Link…'))).hasFocus, isTrue);
      await picker.enter();
      await tester.pumpAndSettle();
      expect(picker.typing, isTrue, reason: 'it opens the picker again');
      expect(picker.tops, 0);
    }, variant: _desktop);

    testWidgets('a list that was empty closes once it is full, and leaves the '
        'keyboard on its last row, $how', (tester) async {
      final picker = _Picker(tester, maxItems: 2);
      await picker.open(mouse: mouse);
      for (final name in ['Alpha', 'Beta']) {
        expect(picker.typing, isTrue);
        if (mouse) {
          await tester.tap(picker.row(name), kind: PointerDeviceKind.mouse);
        } else {
          if (name == 'Beta') await picker.key(LogicalKeyboardKey.arrowDown);
          await picker.enter();
        }
        await tester.pumpAndSettle();
      }
      expect(picker.linked, ['Alpha', 'Beta']);
      expect(picker.isOpen, isFalse);
      final at = FocusManager.instance.primaryFocus!.rect;
      expect(at.contains(tester.getCenter(find.text('Beta'))), isTrue);
      expect(picker.tops, 0);
    }, variant: _desktop);
  }

  // In the middle of a page 800 wide.
  for (final (how, left, width, around)
      in <(String, double, double, Widget Function(Widget))>[
        // Which gives no width for the rows of records.
        ('its own width in a row', 0, 100, (field) => Row(children: [field])),
        (
          'its own width in the middle of a column',
          350,
          100,
          (field) => Column(children: [field]),
        ),
        (
          'all of a width it is given',
          100,
          600,
          (field) => SizedBox(width: 600, child: field),
        ),
      ]) {
    testWidgets('an empty list takes $how, and stays open from there', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(800, 600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var linked = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Scaffold(
            body: Center(
              child: around(
                StatefulBuilder(
                  builder: (context, setState) => ReferenceBody<String, String>(
                    value: linked,
                    idOf: (name) => name,
                    resolve: (ids) async => [...ids],
                    search: (_, {cursor}) async => const ReferencePage(_names),
                    tile: (_, name) => Text(name),
                    onChanged: (v) => setState(() => linked = v),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final field = tester.getRect(find.byType(ReferenceBody<String, String>));
      expect(tester.getRect(find.byType(AddRowButton)), field);
      expect(field.size, Size(width, 28));
      expect(field.left, left);
      if (left == 0) return;

      await tester.tap(find.text('Link…'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      for (final name in ['Alpha', 'Beta']) {
        await tester.tap(find.text(name).last, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(find.byType(PopoverMenuSurface), findsOneWidget);
      }
      expect(linked, ['Alpha', 'Beta']);
    }, variant: _desktop);
  }

  testWidgets('at the cap the highlight goes through what is picked', (
    tester,
  ) async {
    final picker = _Picker(tester, linked: ['Delta'], maxItems: 2, late: true);
    await picker.open();
    await picker.enter();
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Delta'], reason: 'Beta, Bento and Gamma are out');
    await picker.enter();
    await picker.key(LogicalKeyboardKey.arrowUp);
    expect(picker.lit, ['Gamma'], reason: 'there is room again');
  }, variant: _desktop);

  testWidgets('Enter on Load more goes on from the first it loads', (
    tester,
  ) async {
    final picker = _Picker(tester, maxItems: 1, pageSize: 2);
    await picker.open();
    final fill = picker._fill('Alpha');
    await picker.key(LogicalKeyboardKey.arrowUp);
    expect(picker.lit, ['Load more']);
    expect(picker._fill('Load more'), fill, reason: 'as clear as on a row');
    await picker.enter();
    await picker.enter();
    await tester.pumpAndSettle();
    expect(picker.lit, ['Bento']);
    expect(picker.row('Gamma'), findsOneWidget);
    expect(picker.row('Delta'), findsNothing, reason: 'one page a press');
    await picker.enter();
    await tester.pumpAndSettle();
    expect(picker.linked, ['Bento']);
  }, variant: _desktop);

  testWidgets('results that load above the highlight do not take it', (
    tester,
  ) async {
    final asked = <String>[];
    final picker = _Picker(
      tester,
      maxItems: 1,
      pageSize: 1,
      names: ['new 1', 'new 2', 'new 3'],
      onCreate: (text) async {
        asked.add(text);
        return 'new record';
      },
    );
    await picker.open();
    await picker.search('new');
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Load more']);
    await picker.enter();
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Create “new”']);
    await tester.pumpAndSettle();
    expect(picker.row('new 2'), findsOneWidget);
    expect(picker.lit, ['Create “new”']);
    await picker.enter();
    await tester.pumpAndSettle();
    expect(asked, ['new']);
    expect(picker.linked, ['new record']);
  }, variant: _desktop);

  testWidgets('a second Enter as a record is created picks nothing else', (
    tester,
  ) async {
    final made = Completer<String?>();
    var asked = 0;
    final picker = _Picker(
      tester,
      maxItems: 1,
      names: ['new 1'],
      onCreate: (text) {
        asked++;
        return made.future;
      },
    );
    await picker.open();
    await picker.search('new');
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Create “new”']);
    await picker.enter();
    await picker.enter();
    expect(picker.linked, isEmpty);
    expect(asked, 1);
    made.complete('new record');
    await tester.pumpAndSettle();
    expect(picker.linked, ['new record']);
  }, variant: _desktop);

  testWidgets('the highlight is scrolled into view', (tester) async {
    final picker = _Picker(
      tester,
      maxItems: 1,
      names: [for (var i = 10; i < 60; i++) 'Row $i'],
    );
    await picker.open();
    await picker.key(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    final surface = tester.getRect(find.byType(PopoverMenuSurface));
    final last = tester.getRect(picker.row('Row 59'));
    expect(surface.top <= last.top && last.bottom <= surface.bottom, isTrue);
    expect(picker.lit, ['Row 59']);
  }, variant: _desktop);

  testWidgets('the pointer moves the same highlight and picks as before', (
    tester,
  ) async {
    final picker = _Picker(tester, linked: ['Delta']);
    await picker.open();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(picker.row('Bento')));
    await tester.pump();
    expect(picker.lit, ['Bento']);
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Gamma'], reason: 'one row is lit, not two');
    await mouse.moveBy(const Offset(2, 0));
    await tester.pump();
    expect(picker.lit, ['Bento']);

    await mouse.down(tester.getCenter(picker.row('Bento')));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(picker.linked, ['Delta', 'Bento']);
    expect(picker.isOpen, isTrue);
    expect(picker.typing, isTrue, reason: 'a click leaves it the keyboard');
    await picker.key(LogicalKeyboardKey.arrowDown);
    expect(picker.lit, ['Gamma']);
    await picker.enter();
    expect(picker.linked, ['Delta', 'Bento', 'Gamma']);
  }, variant: _desktop);

  testWidgets('Tab still goes from the box to a row, which Enter picks', (
    tester,
  ) async {
    final picker = _Picker(tester, linked: ['Delta']);
    await picker.open();
    await picker.key(LogicalKeyboardKey.tab);
    await picker.key(LogicalKeyboardKey.tab);
    expect(picker.typing, isFalse);
    expect(picker.lit, ['Beta']);
    await picker.key(LogicalKeyboardKey.enter);
    expect(picker.linked, ['Delta', 'Beta']);
  }, variant: _desktop);

  testWidgets('a pick in a list on a phone, its keyboard closed, leaves the '
      'picker open and the focus where it is', (tester) async {
    final picker = _Picker(tester, linked: ['Delta']);
    await picker.open();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final page = FocusManager.instance.primaryFocus;
    expect(page, isA<FocusScopeNode>());
    await tester.tap(picker.row('Beta'));
    await tester.pumpAndSettle();
    expect(picker.linked, ['Delta', 'Beta']);
    expect(picker.isOpen, isTrue);
    expect(FocusManager.instance.primaryFocus, page);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('done on a phone closes the keyboard over the results', (
    tester,
  ) async {
    final picker = _Picker(tester, maxItems: 1);
    await picker.open();
    await picker.search('be');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(picker.linked, isEmpty);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(picker.row('Beta'), findsOneWidget);
    await tester.tap(picker.row('Bento'));
    await tester.pumpAndSettle();
    expect(picker.linked, ['Bento']);
  }, variant: TargetPlatformVariant.mobile());
}
