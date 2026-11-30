import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// `SavedViewsBar.labelOf` names a view as the bar shows it: the views an app
// ships are stored under one name and read in every language.

const _shipped = SavedView(
  id: 'to-ship',
  name: 'To ship',
  scope: SavedViewScope.shared,
);
const _typed = SavedView(id: 'mine', name: 'Mine', position: 1);
const _views = [_shipped, _typed];

/// The shipped view in the page's language; any other as it was typed.
String _french(SavedView view) => switch (view.id) {
  'to-ship' => 'À expédier',
  _ => view.name,
};

/// What the bar was asked to do, in order, with each view's stored name.
final _asked = <String>[];

SavedViewsBar _bar({
  String Function(SavedView view)? labelOf = _french,
  String? activeId = 'to-ship',
  SavedViewsLayout layout = SavedViewsLayout.strip,
}) => SavedViewsBar(
  views: _views,
  activeId: activeId,
  dirty: false,
  layout: layout,
  labelOf: labelOf,
  onSelect: (view) => _asked.add('select ${view.name}'),
  onRenamed: (view, name) => _asked.add('rename ${view.name} to $name'),
  onDuplicate: (view, name) => _asked.add('duplicate ${view.name} as $name'),
  onDelete: (view) => _asked.add('delete ${view.name}'),
  onSetDefault: (view) => _asked.add('default ${view.name}'),
);

Future<void> _pump(
  WidgetTester tester,
  SavedViewsBar bar, {
  double width = 900,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(irisTheme.tokens),
      home: Scaffold(
        body: Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(width: width, child: bar),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The tab named [name].
Finder _tab(String name) =>
    find.descendant(of: find.byType(Tabs), matching: find.text(name));

/// Opens the menu of the tab named [name], with a secondary click.
Future<void> _open(WidgetTester tester, String name) async {
  await tester.tap(_tab(name), buttons: kSecondaryButton);
  await tester.pumpAndSettle();
}

Future<void> _pick(WidgetTester tester, String entry) async {
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

/// The rename dialog's field.
final _field = find.byType(EditableText);

/// The compact form's trigger: the button with the chevron.
final _trigger = find.byWidgetPredicate(
  (w) => w is Button && w.trailingIcon != null,
);

void main() {
  setUp(_asked.clear);

  testWidgets('with no labelOf, a view is shown under its stored name', (
    tester,
  ) async {
    await _pump(tester, _bar(labelOf: null));
    expect(_tab('To ship'), findsOneWidget);
    expect(_tab('Mine'), findsOneWidget);
  });

  group('the strip', () {
    testWidgets('shows a view under its label, not its stored name', (
      tester,
    ) async {
      await _pump(tester, _bar());
      expect(_tab('À expédier'), findsOneWidget);
      expect(_tab('To ship'), findsNothing);
    });

    testWidgets('keeps the stored name of a view labelOf answers it for', (
      tester,
    ) async {
      await _pump(tester, _bar());
      expect(_tab('Mine'), findsOneWidget);
    });

    testWidgets('names a view\'s options by its label', (tester) async {
      await _pump(tester, _bar());
      // The active tab shows its caret without a pointer.
      expect(
        find.byWidgetPredicate(
          (w) => w is IconAction && w.label == 'À expédier options',
        ),
        findsOneWidget,
      );
    });

    testWidgets('hands a picked view back under its stored name', (
      tester,
    ) async {
      await _pump(tester, _bar(activeId: 'mine'));
      await tester.tap(_tab('À expédier'));
      await tester.pumpAndSettle();
      expect(_asked, ['select To ship']);
    });
  });

  group('a view\'s menu', () {
    testWidgets('proposes a copy named after the label', (tester) async {
      await _pump(tester, _bar());
      await _open(tester, 'À expédier');
      await _pick(tester, 'Duplicate');
      expect(_asked, ['duplicate To ship as À expédier copy']);
    });

    testWidgets('hands Delete and the default the view as stored', (
      tester,
    ) async {
      await _pump(tester, _bar());
      await _open(tester, 'À expédier');
      await _pick(tester, 'Set as default');
      await _open(tester, 'À expédier');
      await _pick(tester, 'Delete');
      expect(_asked, ['default To ship', 'delete To ship']);
    });
  });

  group('Rename', () {
    Future<void> rename(WidgetTester tester) async {
      await _pump(tester, _bar());
      await _open(tester, 'À expédier');
      await _pick(tester, 'Rename');
    }

    testWidgets('opens on the label', (tester) async {
      await rename(tester);
      expect(tester.widget<EditableText>(_field).controller.text, 'À expédier');
    });

    testWidgets('reports nothing for a name left as shown', (tester) async {
      await rename(tester);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_asked, isEmpty);
    });

    testWidgets('reports a new name, for the view as stored', (tester) async {
      await rename(tester);
      await tester.enterText(_field, 'Urgent');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_asked, ['rename To ship to Urgent']);
    });

    testWidgets('reports the stored name typed over a label that differs', (
      tester,
    ) async {
      await rename(tester);
      await tester.enterText(_field, 'To ship');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_asked, ['rename To ship to To ship']);
    });

    testWidgets('with no labelOf, reports nothing for the stored name', (
      tester,
    ) async {
      await _pump(tester, _bar(labelOf: null));
      await _open(tester, 'To ship');
      await _pick(tester, 'Rename');
      expect(tester.widget<EditableText>(_field).controller.text, 'To ship');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_asked, isEmpty);
    });
  });

  group('the compact form', () {
    Future<void> pump(WidgetTester tester, {String? activeId = 'to-ship'}) =>
        _pump(
          tester,
          _bar(layout: SavedViewsLayout.menu, activeId: activeId),
          width: 360,
        );

    testWidgets('names the active view by its label', (tester) async {
      await pump(tester);
      final trigger = tester.widget<Button>(_trigger);
      expect(trigger.label, 'À expédier');
      expect(trigger.semanticLabel, 'View: À expédier');
    });

    testWidgets('lists every view under its label', (tester) async {
      await pump(tester, activeId: 'mine');
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      expect(find.text('À expédier'), findsOneWidget);
      expect(find.text('To ship'), findsNothing);

      await _pick(tester, 'À expédier');
      expect(_asked, ['select To ship']);
    });

    testWidgets('proposes a copy named after the label', (tester) async {
      await pump(tester);
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      await _pick(tester, 'Duplicate');
      expect(_asked, ['duplicate To ship as À expédier copy']);
    });
  });

  testWidgets('labelOf is asked about each view, with the view as stored', (
    tester,
  ) async {
    final seen = <String>{};
    await _pump(
      tester,
      _bar(
        labelOf: (view) {
          seen.add('${view.id}: ${view.name}');
          return view.name.toUpperCase();
        },
      ),
    );
    expect(seen, {'to-ship: To ship', 'mine: Mine'});
    expect(_tab('TO SHIP'), findsOneWidget);
    expect(_tab('MINE'), findsOneWidget);
  });

  testWidgets('a label is read again when the page\'s language changes', (
    tester,
  ) async {
    await _pump(tester, _bar());
    expect(_tab('À expédier'), findsOneWidget);

    await _pump(
      tester,
      _bar(labelOf: (view) => view.id == 'to-ship' ? 'Zu versenden' : 'x'),
    );
    expect(_tab('Zu versenden'), findsOneWidget);
    expect(_tab('À expédier'), findsNothing);
  });
}
