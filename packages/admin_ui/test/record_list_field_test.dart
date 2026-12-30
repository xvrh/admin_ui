import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A list of records in a form whose rows can be put in another order: what
// goes with a row that is dragged, and what stays as rows come and go.

extension type _Product(FormScope _s) {
  RecordListCell<_Size> get sizes => _s.recordList('sizes', build: _Size.new);
}

extension type _Size(RecordScope _e) {
  String get id => _e.id;
  ValueCell<String> get name => _e.text('name');
  TranslatedCell<String> get note => _e.translated('note');
  ValueCell<List<String>> get makers => _e.list('makers');
}

/// A form of the sizes' names. With [refills], writing a value empties the
/// list and fills it again, with new records.
ValueFormController<List<String>> _form(
  List<String> names, {
  Future<void> Function(List<String>)? onSubmit,
  bool refills = false,
}) => ValueFormController<List<String>>(
  read: (s) => [for (final size in _Product(s).sizes.elements) size.name.value],
  write: (s, names) {
    final sizes = _Product(s).sizes;
    while (sizes.elements.length > (refills ? 0 : names.length)) {
      sizes.removeAt(sizes.elements.length - 1);
    }
    while (sizes.elements.length < names.length) {
      sizes.add();
    }
    for (final (i, name) in names.indexed) {
      sizes.elements[i].name.set(name);
    }
  },
  initial: names,
  rules: (s) => [
    for (final size in _Product(s).sizes.elements)
      FieldRules(size.name, validators: [Validators.required()]),
  ],
  mode: ValidationMode.always,
  onSubmit: onSubmit ?? (_) async {},
);

/// A keyboard and a mouse.
const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// The sizes of [form] in a page that scrolls, rebuilt as the form changes, as
/// an editor that shows whether it is saved does. The record
/// [changed] differs from what was saved.
Future<void> _pump(
  WidgetTester tester,
  ValueFormController<List<String>> form, {
  RecordListCell<_Size>? cell,
  bool reorderable = true,
  bool enabled = true,
  bool readOnly = false,
  bool translated = false,
  bool selectable = false,
  String? changed,
  Widget Function(_Size)? item,
  double above = 0,
  double below = 0,
  Widget? foot,
}) async {
  tester.view
    ..physicalSize = const Size(900, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final sizes = cell ?? _Product(form.scope).sizes;
  final page = Scaffold(
    body: LangScope(
      locales: const [
        LocaleInfo(code: 'en', status: LocaleStatus.source),
        LocaleInfo(code: 'fr', status: LocaleStatus.missing),
      ],
      visibleLocales: const {'en'},
      sourceLocale: 'en',
      activeLocale: 'en',
      onVisibleLocalesChanged: (_) {},
      child: ChangeScope(
        index: FieldChangeIndex([
          if (changed != null)
            FieldDiff.text('sizes/$changed/name', 'Size', 'a', 'b'),
        ]),
        child: SingleChildScrollView(
          child: ValueForm(
            controller: form,
            child: ListenableBuilder(
              listenable: form,
              builder: (context, _) => Column(
                children: [
                  SizedBox(height: above),
                  RecordListField<_Size>(
                    sizes,
                    label: 'Sizes',
                    reorderable: reorderable,
                    enabled: enabled,
                    readOnly: readOnly,
                    itemLabel: (size, i) => size.name.value,
                    item: (size) =>
                        item?.call(size) ??
                        (translated
                            ? Field(size.note, label: 'Note')
                            : Field(size.name, label: 'Size')),
                  ),
                  SizedBox(height: below),
                  ?foot,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: selectable ? AdminScope(child: page) : page,
    ),
  );
  await tester.pumpAndSettle();
}

final _handles = find.byType(ReorderableDragStartListener);

/// The rows' texts as they are on screen, from the top.
List<String> _texts(WidgetTester tester) {
  final fields = find.byType(EditableText).evaluate().toList()
    ..sort(
      (a, b) => tester
          .getTopLeft(find.byElementPredicate((e) => e == a))
          .dy
          .compareTo(
            tester.getTopLeft(find.byElementPredicate((e) => e == b)).dy,
          ),
    );
  return [for (final e in fields) (e.widget as EditableText).controller.text];
}

/// Takes the handle of row [from] with the mouse to over row [to], and
/// returns the drag, still held.
Future<TestGesture> _drag(WidgetTester tester, int from, int to) async {
  final start = tester.getCenter(_handles.at(from));
  final way = tester.getCenter(_handles.at(to)) - start;
  final drag = await tester.startGesture(start, kind: PointerDeviceKind.mouse);
  for (var i = 0; i < 20; i++) {
    await drag.moveBy(way / 20);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 300));
  return drag;
}

Future<void> _drop(WidgetTester tester, TestGesture drag) async {
  await drag.up();
  await tester.pumpAndSettle();
}

Finder _field(String text) => find.byWidgetPredicate(
  (w) => w is EditableText && w.controller.text == text,
);

/// The text of the field the keyboard is in, if it is in one.
String? _keyboardIn(WidgetTester tester) => tester
    .widgetList<EditableText>(find.byType(EditableText))
    .where((field) => field.focusNode.hasPrimaryFocus)
    .map((field) => field.controller.text)
    .singleOrNull;

/// The shell of the field that shows [text].
Finder _shellOf(String text) => find.ancestor(
  of: _field(text),
  matching: find.byWidgetPredicate((w) => w is FieldShell && w.label == 'Size'),
);

void main() {
  testWidgets('a row is dragged into another place, and the new order is what '
      'is saved', (tester) async {
    final saved = <List<String>>[];
    final form = _form([
      'Small',
      'Large',
      'Medium',
    ], onSubmit: (names) async => saved.add(names));
    addTearDown(form.dispose);
    await _pump(tester, form);
    expect(_handles, findsNWidgets(3));

    await _drop(tester, await _drag(tester, 2, 1));
    expect(form.value, ['Small', 'Medium', 'Large']);
    expect(_texts(tester), ['Small', 'Medium', 'Large']);
    expect(form.isDirty, isTrue);
    await form.submit();
    await tester.pumpAndSettle();
    expect(saved, [
      ['Small', 'Medium', 'Large'],
    ]);
    expect(form.isDirty, isFalse);

    // What is discarded is what was moved since.
    await _drop(tester, await _drag(tester, 0, 2));
    expect(form.value, ['Medium', 'Large', 'Small']);
    form.reset();
    await tester.pumpAndSettle();
    expect(form.value, ['Small', 'Medium', 'Large']);
    expect(_texts(tester), ['Small', 'Medium', 'Large']);
    expect(form.isDirty, isFalse);
  }, variant: _desktop);

  testWidgets('a dragged row takes its message, its change mark and its field '
      'with it, and shows them on the way', (tester) async {
    final form = _form(['Small', '', 'Large']);
    addTearDown(form.dispose);
    final large = _Product(form.scope).sizes.elements[2].id;
    await _pump(tester, form, changed: large);
    Finder inShell(String text, String what) =>
        find.descendant(of: _shellOf(text), matching: find.text(what));
    final states = {
      for (final name in ['', 'Large']) name: tester.state(_field(name)),
    };
    double heightOf(String name) => tester.getSize(_shellOf(name)).height;
    final heights = {for (final name in states.keys) name: heightOf(name)};
    void expectTheirs() {
      expect(inShell('', 'Required'), findsOneWidget);
      expect(inShell('Large', 'Edited'), findsOneWidget);
      expect(find.text('Required'), findsOneWidget);
      expect(find.text('Edited'), findsOneWidget);
      for (final MapEntry(key: name, value: state) in states.entries) {
        expect(tester.state(_field(name)), same(state));
        expect(heightOf(name), heights[name]);
      }
    }

    expectTheirs();
    var drag = await _drag(tester, 1, 0);
    expectTheirs();
    await _drop(tester, drag);
    expect(form.value, ['', 'Small', 'Large']);
    expectTheirs();

    drag = await _drag(tester, 2, 0);
    expectTheirs();
    await _drop(tester, drag);
    expect(form.value, ['Large', '', 'Small']);
    expectTheirs();

    // Where it was dropped, a refused save still finds it.
    await form.submit();
    await tester.pumpAndSettle();
    expect(_keyboardIn(tester), '');
  }, variant: _desktop);

  for (final reorderable in [false, true]) {
    final how = reorderable ? 'that reorders' : 'that does not reorder';

    testWidgets('a dialog opened from a row of a list $how is not in the '
        "page's form", (tester) async {
      final form = _form(['Small', 'Large']);
      addTearDown(form.dispose);
      late BuildContext dialog;
      await _pump(
        tester,
        form,
        reorderable: reorderable,
        item: (size) => Builder(
          builder: (context) => TextButton(
            onPressed: () => showModal<void>(
              context,
              builder: (context) {
                dialog = context;
                return const Text('Notes');
              },
            ),
            child: Text('Open ${size.name.value}'),
          ),
        ),
      );
      await tester.tap(find.text('Open Small'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsOneWidget);
      X? scope<X extends InheritedWidget>() =>
          dialog.getInheritedWidgetOfExactType<X>();
      expect(scope<ValueFormScope>(), isNull);
      expect(scope<FormFieldScope>(), isNull);
      expect(scope<FieldErrorsScope>(), isNull);
      expect(scope<FieldFeedbackScope>(), isNull);
      expect(scope<ChangeScope>(), isNull);
      expect(scope<LangScope>(), isNull);
    }, variant: _desktop);

    testWidgets('a form that fills the list again keeps the caret in its row, '
        'in a list $how', (tester) async {
      final form = _form(['Small', 'Large'], refills: true);
      addTearDown(form.dispose);
      await _pump(tester, form, reorderable: reorderable);
      final ids = [for (final s in _Product(form.scope).sizes.elements) s.id];
      final text = find.byType(EditableText).last;
      await tester.enterText(text, 'Larger');
      tester.widget<EditableText>(text).controller.selection =
          const TextSelection.collapsed(offset: 3);
      await tester.pumpAndSettle();
      void expectCaretIn(String value) {
        expect(_texts(tester), ['Small', value]);
        expect(_keyboardIn(tester), value);
        final caret = tester.widget<EditableText>(text).controller.selection;
        expect(caret, const TextSelection.collapsed(offset: 3));
      }

      expectCaretIn('Larger');
      form.seed(form.value);
      await tester.pumpAndSettle();
      expect(
        [for (final s in _Product(form.scope).sizes.elements) s.id],
        isNot(anyElement(isIn(ids))),
        reason: 'they are other records',
      );
      expectCaretIn('Larger');

      await tester.enterText(text, 'Largest');
      tester.widget<EditableText>(text).controller.selection =
          const TextSelection.collapsed(offset: 3);
      form.reset();
      await tester.pumpAndSettle();
      expectCaretIn('Larger');
    }, variant: _desktop);

    testWidgets('a removed row hands the keyboard to the next one, then to the '
        'last one, in a list $how', (tester) async {
      final form = _form(['Small', 'Medium', 'Large']);
      addTearDown(form.dispose);
      await _pump(tester, form, reorderable: reorderable);
      String? focused() => FocusManager.instance.primaryFocus!.context!
          .findAncestorWidgetOfExactType<IconAction>()
          ?.label;
      while (focused() != 'Remove Medium') {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(form.value, ['Small', 'Large']);
      expect(focused(), 'Remove Large');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(form.value, ['Small']);
      expect(focused(), 'Remove Small');
    }, variant: _desktop);
  }

  testWidgets('a record that goes while one is typing in it takes no other '
      'with it', (tester) async {
    final form = _form(['one', 'two', 'three', 'four']);
    addTearDown(form.dispose);
    await _pump(tester, form);
    await tester.tap(_field('two'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    _Product(form.scope).sizes.removeAt(1);
    await tester.pumpAndSettle();
    expect(_keyboardIn(tester), isNull);
    for (final key in [
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.keyB,
      LogicalKeyboardKey.enter,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(form.value, ['one', 'three', 'four']);
  }, variant: _desktop);

  testWidgets('a list that does not reorder knows its rows by their place', (
    tester,
  ) async {
    final form = _form(['one', 'two', 'three']);
    addTearDown(form.dispose);
    await _pump(tester, form, reorderable: false);
    await tester.tap(_field('two'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    _Product(form.scope).sizes.removeAt(1);
    await tester.pumpAndSettle();
    expect(_keyboardIn(tester), 'three');
  }, variant: _desktop);

  testWidgets('the save key saves the form of the row being dragged', (
    tester,
  ) async {
    final saved = <List<String>>[];
    final form = _form([
      'Small',
      'Large',
    ], onSubmit: (names) async => saved.add(names));
    addTearDown(form.dispose);
    final other = _form(['Other'], onSubmit: (names) async => saved.add(names));
    addTearDown(other.dispose);
    await _pump(
      tester,
      form,
      foot: Column(
        children: [
          FormActions(controller: form),
          FormActions(controller: other),
        ],
      ),
    );
    for (final one in [form, other]) {
      _Product(one.scope).sizes.elements.first.name.set('Tiny');
    }
    await tester.pumpAndSettle();
    final remove = find.byWidgetPredicate(
      (w) => w is IconAction && w.icon != null && w.danger,
    );
    Focus.of(
      tester.element(
        find.descendant(of: remove.first, matching: find.byType(Icon)),
      ),
    ).requestFocus();
    await tester.pump();

    final drag = await _drag(tester, 0, 1);
    final modifier = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(modifier);
    await tester.pump();
    expect(saved, [
      ['Tiny', 'Large'],
    ]);
    await _drop(tester, drag);
    expect(form.value, ['Large', 'Tiny']);
  }, variant: _desktop);

  testWidgets('a list disabled while a row is dragged keeps its order', (
    tester,
  ) async {
    final form = _form(['Small', 'Large']);
    addTearDown(form.dispose);
    await _pump(tester, form);
    final drag = await _drag(tester, 1, 0);
    await _pump(tester, form, enabled: false);
    expect(tester.takeException(), isNull);
    await _drop(tester, drag);
    expect(form.value, ['Small', 'Large']);
    expect(_texts(tester), ['Small', 'Large']);
  }, variant: _desktop);

  testWidgets('a dragged row shows its translated field', (tester) async {
    final form = _form(['Small', 'Large']);
    addTearDown(form.dispose);
    for (final size in _Product(form.scope).sizes.elements) {
      size.note.lane('en').set('About ${size.name.value}');
    }
    await _pump(tester, form, translated: true);
    final drag = await _drag(tester, 1, 0);
    expect(tester.takeException(), isNull);
    expect(find.text('About Large'), findsOneWidget);
    await _drop(tester, drag);
    expect(_texts(tester), ['About Large', 'About Small']);
    expect(form.value, ['Large', 'Small']);
  }, variant: _desktop);

  testWidgets('typing in a row keeps the keyboard there', (tester) async {
    final form = _form(['Small', 'Large']);
    addTearDown(form.dispose);
    await _pump(tester, form);
    final field = find.byType(EditableText).last;
    await tester.tap(field, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    final focus = tester.widget<EditableText>(field).focusNode;
    for (final text in ['LargeX', 'LargeXL']) {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      );
      await tester.pumpAndSettle();
      expect(form.value, ['Small', text]);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
    }
    expect(form.isDirty, isTrue);
  }, variant: _desktop);

  testWidgets('a row moved from elsewhere keeps the keyboard that is in it', (
    tester,
  ) async {
    final form = _form(['Small', 'Medium', 'Large']);
    addTearDown(form.dispose);
    await _pump(tester, form);
    await tester.tap(_field('Large'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    final sizes = _Product(form.scope).sizes..move(2, 0);
    await tester.pumpAndSettle();
    void expectKeyboardIn(String text) => expect(
      tester.widget<EditableText>(_field(text)).focusNode.hasPrimaryFocus,
      isTrue,
    );
    expect(_texts(tester), ['Large', 'Small', 'Medium']);
    expectKeyboardIn('Large');

    sizes.removeAt(1);
    await tester.pumpAndSettle();
    expectKeyboardIn('Large');
  }, variant: _desktop);

  testWidgets('a row is dragged in a page that was scrolled', (tester) async {
    final form = _form(['Small', 'Large', 'Medium']);
    addTearDown(form.dispose);
    await _pump(tester, form, above: 700, below: 900);
    final wheel = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(400, 100));
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 500)));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(find.byType(RecordListField<_Size>)).dy;
    expect(top, 200);

    await _drop(tester, await _drag(tester, 2, 1));
    expect(form.value, ['Small', 'Medium', 'Large']);
    expect(_texts(tester), ['Small', 'Medium', 'Large']);
    expect(tester.getTopLeft(find.byType(RecordListField<_Size>)).dy, top);
  }, variant: _desktop);

  testWidgets('a row that holds linked records and a list of its own is '
      'dragged in a page whose text can be selected', (tester) async {
    final form = _form(['Small', 'Large', 'Medium']);
    addTearDown(form.dispose);
    await _pump(
      tester,
      form,
      selectable: true,
      item: (size) => Column(
        children: [
          Field(size.name, label: 'Size'),
          ReferenceField<String, String>(
            size.makers,
            label: 'Makers',
            idOf: (maker) => maker,
            resolve: (ids) async => [...ids],
            search: (_, {cursor}) async => const ReferencePage([]),
            tile: (_, maker) => ReferenceTileCard(title: maker),
          ),
          for (final count in [1, 2])
            Repeater(
              itemCount: count,
              onReorder: (_, _) {},
              itemBuilder: (_, i) => Text('Note $i'),
            ),
        ],
      ),
    );
    for (final size in _Product(form.scope).sizes.elements) {
      size.makers.set(['Maker of ${size.name.value}']);
    }
    await tester.pumpAndSettle();
    expect(find.text('Maker of Small'), findsOneWidget);

    // The handles of the three rows, among those of the lists in them.
    final row = _handles.evaluate().length ~/ 3;
    expect(row, greaterThan(1));
    final drag = await _drag(tester, 0, row);
    expect(tester.takeException(), isNull);
    expect(find.text('Maker of Small'), findsOneWidget);
    await _drop(tester, drag);
    expect(form.value, ['Large', 'Small', 'Medium']);
    expect(find.text('Maker of Small'), findsOneWidget);
  }, variant: _desktop);

  testWidgets('there are handles only where rows can be moved', (tester) async {
    final form = _form(['Small', 'Large']);
    addTearDown(form.dispose);
    await _pump(tester, form);
    expect(_handles, findsNWidgets(2));
    await _pump(tester, form, reorderable: false);
    expect(_handles, findsNothing);
    await _pump(tester, form, readOnly: true);
    expect(_handles, findsNothing);
    await _pump(tester, form, enabled: false);
    expect(_handles, findsNothing);
    await _pump(tester, form);
    _Product(form.scope).sizes.removeAt(0);
    await tester.pumpAndSettle();
    expect(_handles, findsNothing);
  }, variant: _desktop);

  testWidgets(
    'a list that does not tell its records apart moves their values',
    (tester) async {
      final form = _form(['Small', 'Large']);
      addTearDown(form.dispose);
      final sizes = _OwnList(_Product(form.scope).sizes);
      addTearDown(sizes.dispose);
      await _pump(tester, form, cell: sizes);
      await _drop(tester, await _drag(tester, 0, 1));
      expect(form.value, ['Large', 'Small']);
      expect(_texts(tester), ['Large', 'Small']);
    },
    variant: _desktop,
  );
}

/// An app's own list, which says nothing of its records' ids.
class _OwnList(final RecordListCell<_Size> _list)
    extends RecordListCell<_Size> {
  @override
  String get id => _list.id;
  @override
  List<_Size> get elements => _list.elements;
  @override
  void add() => _change(_list.add);
  @override
  void removeAt(int index) => _change(() => _list.removeAt(index));
  @override
  void move(int from, int to) => _change(() => _list.move(from, to));

  void _change(VoidCallback change) {
    change();
    notifyListeners();
  }
}
