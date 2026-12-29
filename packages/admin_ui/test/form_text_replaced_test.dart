import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Product = ({String name, List<String> sizes});

extension type _ProductFields(FormScope _s) {
  ValueCell<String> get name => _s.text('name');
  RecordListCell<_SizeFields> get sizes =>
      _s.recordList('sizes', build: _SizeFields.new);
}

extension type _SizeFields(RecordScope _e) {
  ValueCell<String> get label => _e.text('label');
}

ValueFormController<_Product> _form(_Product initial) =>
    ValueFormController<_Product>(
      read: (s) {
        final f = _ProductFields(s);
        return (
          name: f.name.value,
          sizes: [for (final e in f.sizes.elements) e.label.value],
        );
      },
      write: (s, v) {
        final f = _ProductFields(s);
        f.name.set(v.name);
        while (f.sizes.elements.length > v.sizes.length) {
          f.sizes.removeAt(f.sizes.elements.length - 1);
        }
        for (final (i, size) in v.sizes.indexed) {
          if (i == f.sizes.elements.length) f.sizes.add();
          f.sizes.elements[i].label.set(size);
        }
      },
      initial: initial,
      rules: (s) => const [],
      onSubmit: (_) async {},
    );

Future<void> _pump(WidgetTester tester, ValueFormController<_Product> form) {
  tester.view
    ..physicalSize = const Size(1280, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final f = _ProductFields(form.scope);
  return tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: ValueForm(
          controller: form,
          child: Column(
            children: [
              Field(f.name, label: 'Name'),
              RecordListField<_SizeFields>(
                f.sizes,
                label: 'Sizes',
                itemLabel: (e, i) => e.label.value,
                item: (e) => Field(e.label, label: 'Size'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

TextEditingController _controllerOf(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller;

void _select(WidgetTester tester, Finder field, int from, int to) =>
    _controllerOf(tester, field).selection = TextSelection(
      baseOffset: from,
      extentOffset: to,
    );

/// A keyboard and a mouse: a field selects all of its text there as Tab or a
/// double click enters it, which is how the whole text comes to be selected.
const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

void main() {
  final name = find.byType(EditableText).first;

  testWidgets(
    'a text discarded while it is all selected is shown, and typing saves',
    (tester) async {
      final form = _form((name: 'Mug', sizes: const []));
      addTearDown(form.dispose);
      await _pump(tester, form);
      await tester.enterText(name, 'Mug with a lid');
      _select(tester, name, 0, 'Mug with a lid'.length);
      await tester.pump();
      expect(form.isDirty, isTrue);

      form.reset();
      await tester.pump();
      expect(_controllerOf(tester, name).text, 'Mug');
      expect(form.isDirty, isFalse);

      await tester.enterText(name, 'Cup');
      expect(form.value.name, 'Cup');
      expect(form.isDirty, isTrue);
    },
    variant: _desktop,
  );

  testWidgets(
    'removing a row whose text is selected shows the next one in its place',
    (tester) async {
      final form = _form((name: 'Mug', sizes: const ['Large', 'S']));
      addTearDown(form.dispose);
      await _pump(tester, form);
      final size = find.byType(EditableText).at(1);
      // A double click selects the word.
      final at = tester.getRect(size).centerLeft + const Offset(8, 0);
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(
        _controllerOf(tester, size).selection,
        const TextSelection(baseOffset: 0, extentOffset: 5),
      );

      _ProductFields(form.scope).sizes.removeAt(0);
      await tester.pumpAndSettle();
      expect(find.byType(ErrorWidget), findsNothing);
      expect(_controllerOf(tester, size).text, 'S');

      await tester.enterText(size, 'Small');
      expect(form.value.sizes, ['Small']);
    },
    variant: _desktop,
  );

  testWidgets('a text replaced from outside keeps the caret and the selection, '
      'cut to its length', (tester) async {
    final cell = LocalScope().text('name')..set('Porcelain');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(body: TextCellBody(cell)),
      ),
    );
    final controller = _controllerOf(tester, name);
    TextSelection after(int from, int to, String text) {
      cell.set('Porcelain');
      _select(tester, name, from, to);
      cell.set(text);
      expect(controller.text, text);
      return controller.selection;
    }

    expect(
      after(2, 4, 'Ceramic'),
      const TextSelection(baseOffset: 2, extentOffset: 4),
    );
    expect(
      after(2, 9, 'Clay'),
      const TextSelection(baseOffset: 2, extentOffset: 4),
    );
    // Selected from its end to its start, as Shift+Home does.
    expect(
      after(9, 0, 'Clay'),
      const TextSelection(baseOffset: 4, extentOffset: 0),
    );
    expect(after(9, 9, 'Clay'), const TextSelection.collapsed(offset: 4));
    expect(after(9, 9, ''), const TextSelection.collapsed(offset: 0));
  });
}
