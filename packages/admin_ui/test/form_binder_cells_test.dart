import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/ar.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _kitLanguages = AdminLanguages([adminEn, adminFr, adminAr]);

/// A cell kind the kit does not know: neither a ValueCell nor a
/// TranslatedCell, just a Cell with its own shape.
class _RatingCell(@override final String id, var int stars)
    implements Cell<int>;

/// Renders the rating cells and leaves every other cell to the kit.
class const _RatingBinder() extends FieldBinder {
  @override
  Widget? bind<V>(BuildContext context, Cell<V> cell, FieldBinding<V> binding) {
    if (cell is! _RatingCell) return null;
    final stars = (cell as _RatingCell).stars;
    return FieldShell(
      label: binding.label,
      fieldId: cell.id,
      required: binding.required,
      child: Text('${'★' * stars}${'☆' * (5 - stars)}'),
    );
  }
}

/// Keeps what each field words its values with, and renders none.
class _LabelReader extends FieldBinder {
  final labels = <String, String? Function(Object? value)?>{};

  @override
  Widget? bind<V>(BuildContext context, Cell<V> cell, FieldBinding<V> binding) {
    labels[cell.id] = binding.labelFor;
    return null;
  }
}

/// Puts a picture's French alternative text under it, and leaves one with no
/// picture to the kit; a gallery's the same.
class const _AltBinder() extends FieldBinder {
  @override
  Widget? bindAsset(
    BuildContext context,
    AssetRefCell cell, {
    required String label,
    required Widget field,
  }) => cell.assetId.value == null
      ? null
      : Column(children: [field, Text('$label: ${cell.alt.lane('fr').value}')]);

  @override
  Widget? bindAssetList(
    BuildContext context,
    List<AssetRefCell> cells, {
    required String label,
    required Widget field,
  }) => cells.isEmpty
      ? null
      : Column(
          children: [
            field,
            for (final cell in cells)
              Text('$label: ${cell.alt.lane('fr').value}'),
          ],
        );
}

enum _Size { small, large }

Widget _host(Widget child, {FieldBinder? binder}) => MaterialApp(
  theme: buildAppTheme(irisTheme.tokens),
  supportedLocales: _kitLanguages.locales,
  localizationsDelegates: _kitLanguages.delegates,
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: binder == null
          ? child
          : FieldBinderScope(binder: binder, child: child),
    ),
  ),
);

void main() {
  testWidgets('a cell kind of its own renders through its FieldBinder', (
    tester,
  ) async {
    final rating = _RatingCell('rating', 3);
    final scope = LocalScope();
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      _host(
        binder: const _RatingBinder(),
        Column(
          children: [
            NumberField(rating, label: 'Rating', required: true),
            // The kit still renders its own kinds under the same binder.
            NumberField(scope.number('count'), label: 'Count'),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('★★★☆☆'), findsOneWidget);
    final shell = tester.widget<FieldShell>(
      find.byWidgetPredicate((w) => w is FieldShell && w.label == 'Rating'),
    );
    expect(shell.fieldId, 'rating');
    expect(shell.required, isTrue);
    expect(find.byType(NumberBody), findsOneWidget);
  });

  testWidgets('a picture goes through the binder, which adds to the field or '
      'leaves it as it is', (tester) async {
    final scope = LocalScope();
    addTearDown(scope.dispose);
    final cover = scope.assetRef('cover')..assetId.set('7');
    cover.alt.lane('fr').set('Un banc');
    await tester.pumpWidget(
      _host(
        binder: const _AltBinder(),
        Column(
          children: [
            AssetRefField(cover, label: 'Cover'),
            AssetRefField(scope.assetRef('logo'), label: 'Logo'),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(AssetMediaCanvas), findsNWidgets(2));
    expect(find.text('Cover: Un banc'), findsOneWidget);
    expect(find.textContaining('Logo:'), findsNothing);
  });

  testWidgets('a gallery goes through the binder, again as its items change', (
    tester,
  ) async {
    final scope = LocalScope();
    addTearDown(scope.dispose);
    RecordListCell<AssetRefCell> gallery(String id) =>
        scope.recordList(id, build: (record) => record.assetRef('image'));
    final photos = gallery('photos');
    void add(String text) {
      photos.add();
      photos.elements.last
        ..assetId.set('7')
        ..alt.lane('fr').set(text);
    }

    add('Un banc');
    await tester.pumpWidget(
      _host(
        binder: const _AltBinder(),
        Column(
          children: [
            AssetListField(photos, label: 'Photos', image: (cell) => cell),
            AssetListField(
              gallery('logos'),
              label: 'Logos',
              image: (cell) => cell,
            ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(AssetMediaCanvas), findsNWidgets(2));
    expect(find.text('Photos: Un banc'), findsOneWidget);
    expect(find.textContaining('Logos:'), findsNothing);

    add('Une lampe');
    await tester.pump();
    expect(find.text('Photos: Une lampe'), findsOneWidget);
    photos.removeAt(0);
    await tester.pump();
    expect(find.text('Photos: Un banc'), findsNothing);
    expect(find.byType(AssetMediaCanvas), findsNWidgets(2));
  });

  testWidgets('a choice tells the binder the label of each value it offers', (
    tester,
  ) async {
    final scope = LocalScope();
    addTearDown(scope.dispose);
    final binder = _LabelReader();
    await tester.pumpWidget(
      _host(
        binder: binder,
        Column(
          children: [
            SelectField(
              scope.text('status'),
              label: 'Status',
              options: const [
                SelectOption(value: '', label: 'Draft'),
                SelectOption(value: 'live', label: 'Live'),
              ],
            ),
            EnumSelectField(
              scope.enumCell<_Size>(
                'size',
                encode: (size) => size.name,
                decode: _Size.values.byName,
                fallback: _Size.small,
              ),
              label: 'Size',
              values: const [_Size.small],
              labelOf: (size) => size == _Size.small ? 'Small' : 'Large',
            ),
            MultiSelectField(
              scope.list('teams'),
              label: 'Teams',
              options: const [SelectOption(value: 'ops', label: 'Operations')],
            ),
            NumberField(scope.number('count'), label: 'Count'),
          ],
        ),
      ),
    );

    String? label(String id, Object? value) => binder.labels[id]!(value);
    expect([label('status', ''), label('status', 'live')], ['Draft', 'Live']);
    expect(label('status', 'archived'), null);
    expect(label('size', _Size.small), 'Small');
    expect(label('size', _Size.large), null, reason: 'it is not offered');
    expect(label('size', 'small'), null);
    expect(label('teams', 'ops'), 'Operations');
    expect(binder.labels['count'], null);
  });

  testWidgets('a cell no binder renders fails naming its type and the fix', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(NumberField(_RatingCell('rating', 3), label: 'Rating')),
    );

    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    final message = error.toString();
    expect(message, contains('_RatingCell'));
    expect(message, contains('"rating"'));
    expect(message, contains('ValueCell'));
    expect(message, contains('TranslatedCell'));
    expect(message, contains('FieldBinder'));
  });

  testWidgets('a binder that passes on the cell still gets the error', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        binder: const _RatingBinder(),
        NumberField(_OtherCell('other'), label: 'Other'),
      ),
    );
    expect(tester.takeException(), isA<FlutterError>());
  });

  group('LocalScope record elements', () {
    test('hand out a string list, the same one on every read', () {
      final scope = LocalScope();
      addTearDown(scope.dispose);
      final list = scope.recordList('variants', build: (r) => r)
        ..add()
        ..add();

      final first = list.elements.first.list('tags');
      first.set(['linen', 'summer']);

      final again = list.elements.first.list('tags');
      expect(again, same(first));
      expect(again.value, ['linen', 'summer']);
      expect(again.id, 'variants/${list.elements.first.id}/tags');
      // Each element has its own.
      expect(list.elements.last.list('tags').value, isEmpty);
    });

    test('the list follows its element through a move and outlives a '
        'remove until the scope is disposed', () {
      final scope = LocalScope();
      final list = scope.recordList('variants', build: (r) => r)
        ..add()
        ..add();
      final tags = list.elements.last.list('tags')..set(['wool']);

      list.move(1, 0);
      expect(list.elements.first.list('tags'), same(tags));

      list.removeAt(0);
      expect(tags.value, ['wool']);
      scope.dispose();
    });

    testWidgets('a tags field inside a record list edits in a LocalScope', (
      tester,
    ) async {
      final scope = LocalScope();
      addTearDown(scope.dispose);
      final list = scope.recordList('variants', build: (r) => r)..add();
      await tester.pumpWidget(
        _host(
          RecordListField<RecordScope>(
            list,
            label: 'Variants',
            item: (r) => TagsField(r.list('tags'), label: 'Tags'),
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      await tester.enterText(
        find.descendant(
          of: find.byType(TagsBody),
          matching: find.byType(EditableText),
        ),
        'linen',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(list.elements.single.list('tags').value, ['linen']);
    });

    testWidgets('removing a row before others shows and edits the rows that '
        'remain', (tester) async {
      final scope = LocalScope();
      addTearDown(scope.dispose);
      final list = scope.recordList('lines', build: (r) => r)
        ..add()
        ..add()
        ..add();
      final labels = ['Hosting', 'Support', 'Training'];
      for (final (i, e) in list.elements.indexed) {
        e.text('label').set(labels[i]);
      }
      await tester.pumpWidget(
        _host(
          SingleChildScrollView(
            child: RecordListField<RecordScope>(
              list,
              label: 'Lines',
              item: (r) => Field(r.text('label'), label: 'Label'),
            ),
          ),
        ),
      );

      List<String> shown() => [
        for (final e in tester.widgetList<EditableText>(
          find.byType(EditableText),
        ))
          e.controller.text,
      ];
      expect(shown(), labels);

      list.removeAt(0);
      await tester.pump();
      expect(shown(), ['Support', 'Training']);

      await tester.enterText(find.byType(EditableText).first, 'Support+');
      expect(list.elements.first.text('label').value, 'Support+');
      expect(list.elements.last.text('label').value, 'Training');
    });
  });
}

class _OtherCell(@override final String id) implements Cell<int>;
