import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _english = WordListSpelling(
  {'your', 'cart', 'is', 'empty', 'the'},
  suggestions: {
    'emty': ['empty', 'entry'],
  },
);
const _french = WordListSpelling({'votre', 'panier', 'est', 'vide'});

Future<Spelling?> _spelling(String language) async => switch (language) {
  'en' => _english,
  'fr' => _french,
  _ => null,
};

const _moment = Duration(milliseconds: 200);

Widget _app(Widget child, {SpellingFor? spelling = _spelling}) => MaterialApp(
  theme: buildAppTheme(irisTheme.tokens),
  home: SpellingScope(
    spelling: spelling,
    child: Scaffold(body: SizedBox(width: 480, child: child)),
  ),
);

/// A form of two languages, English the source.
Widget _form(Widget child) => LangScope(
  locales: const [
    LocaleInfo(code: 'en', native: 'English', status: LocaleStatus.source),
    LocaleInfo(code: 'fr', native: 'Français', status: LocaleStatus.translated),
  ],
  visibleLocales: const {'en', 'fr'},
  sourceLocale: 'en',
  activeLocale: 'en',
  onVisibleLocalesChanged: (_) {},
  child: child,
);

/// The words drawn with a wavy underline in the [at]th field.
List<String> _marked(WidgetTester tester, [int at = 0]) {
  final field = find.byType(EditableText).at(at);
  final span = tester
      .widget<EditableText>(field)
      .controller
      .buildTextSpan(context: tester.element(field), withComposing: false);
  return [
    for (final child in span.children ?? const <InlineSpan>[])
      if (child is TextSpan &&
          child.style?.decorationStyle == TextDecorationStyle.wavy)
        child.text!,
  ];
}

Future<void> _rightClick(WidgetTester tester, int offset) async {
  final render = tester
      .state<EditableTextState>(find.byType(EditableText).first)
      .renderEditable;
  final caret = render.getLocalRectForCaret(TextPosition(offset: offset));
  final gesture = await tester.startGesture(
    render.localToGlobal(caret.center),
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await gesture.up();
  await tester.pumpAndSettle();
}

Widget _lane(Widget child, {String code = 'en'}) =>
    LaneLanguage(code: code, child: child);

void main() {
  testWidgets('each lane of a translated field is checked in its language', (
    tester,
  ) async {
    final scope = LocalScope();
    addTearDown(scope.dispose);
    final title = scope.translated('title');
    title.lane('en').set('Your Lumora cart is emty');
    title.lane('fr').set('Votre panier Lumora est vid');
    await tester.pumpWidget(_app(_form(Field(title, label: 'Title'))));
    await tester.pump();

    expect(_marked(tester), ['Lumora', 'emty']);
    // The source's own name is right in its translation.
    expect(_marked(tester, 1), ['vid']);
  });

  testWidgets('a word added to the source is taken in its translation', (
    tester,
  ) async {
    final scope = LocalScope();
    addTearDown(scope.dispose);
    final title = scope.translated('title');
    title.lane('en').set('Your cart');
    title.lane('fr').set('Votre panier Lumora');
    await tester.pumpWidget(_app(_form(Field(title, label: 'Title'))));
    await tester.pump();
    expect(_marked(tester, 1), ['Lumora']);

    await tester.enterText(find.byType(EditableText).first, 'Your Lumora cart');
    await tester.pump();
    await tester.pump(_moment);

    expect(_marked(tester, 1), isEmpty);
  });

  testWidgets('the target of a pair is checked, its source\'s words taken', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SourceTargetPair(
          sourceLocale: 'en',
          targetLocale: 'fr',
          sourceText: 'Your Lumora cart',
          target: TextBody(value: 'Votre panierr Lumora', onChanged: (_) {}),
        ),
      ),
    );
    await tester.pump();
    expect(_marked(tester), ['panierr']);
  });

  testWidgets('the built-in lanes of a TranslatableField are checked, and '
      'a mark is no change of the text', (tester) async {
    final changes = <String>[];
    await tester.pumpWidget(
      _app(
        TranslatableField(
          label: 'Title',
          locales: const [
            LocaleInfo(
              code: 'en',
              native: 'English',
              status: LocaleStatus.source,
            ),
          ],
          visibleLocales: const {'en'},
          sourceLocale: 'en',
          activeLocale: 'en',
          values: const {'en': 'Your emty cart'},
          onVisibleLocalesChanged: (_) {},
          onChanged: (code, value) => changes.add(value),
        ),
      ),
    );
    await tester.pump();
    expect(_marked(tester), ['emty']);
    expect(changes, isEmpty);
  });

  testWidgets('a word is marked a moment after the typing, the one being '
      'typed later', (tester) async {
    await tester.pumpWidget(
      _app(_lane(TextBody(value: '', onChanged: (_) {}))),
    );
    await tester.enterText(find.byType(EditableText), 'Your emty car');
    await tester.pump(const Duration(milliseconds: 50));
    expect(_marked(tester), isEmpty);

    await tester.pump(_moment);
    expect(_marked(tester), ['emty']);

    await tester.pump(const Duration(seconds: 1));
    expect(_marked(tester), ['emty', 'car']);
  });

  testWidgets('a mark keeps to its word as text is typed before it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_lane(TextBody(value: 'cart is emty', onChanged: (_) {}))),
    );
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'The cart is emty');
    expect(_marked(tester), ['emty']);
    await tester.pumpAndSettle(_moment);
  });

  testWidgets('a right-click on a misspelt word offers its spellings, and '
      'one replaces it', (tester) async {
    final typed = <String>[];
    await tester.pumpWidget(
      _app(_lane(TextBody(value: 'Your cart is emty', onChanged: typed.add))),
    );
    await tester.pump();

    await _rightClick(tester, 15);
    expect(find.text('entry'), findsOneWidget);
    expect(find.text('Select all'), findsOneWidget);
    await tester.tap(find.text('empty'));
    await tester.pumpAndSettle();

    expect(typed, ['Your cart is empty']);
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(
      field.controller.selection,
      const TextSelection.collapsed(offset: 18),
    );
    await tester.pump(_moment);
    expect(_marked(tester), isEmpty);
  });

  testWidgets('a right-click elsewhere opens the menu without them', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_lane(TextBody(value: 'Your cart is emty', onChanged: (_) {}))),
    );
    await tester.pump();
    await _rightClick(tester, 2);
    expect(find.text('empty'), findsNothing);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);
  });

  testWidgets('an InputField with a menu of its own keeps it, and is marked', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _lane(
          InputField(
            value: 'Your emty cart',
            contextMenuBuilder: (context, state) => const Text('Own menu'),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_marked(tester), ['emty']);
    await _rightClick(tester, 7);
    expect(find.text('Own menu'), findsOneWidget);
  });

  group('is not checked:', () {
    Future<void> check(WidgetTester tester, Widget field) async {
      await tester.pumpWidget(_app(field));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(_marked(tester), isEmpty);
    }

    testWidgets('a field outside any lane', (tester) async {
      await check(tester, TextBody(value: 'emty', onChanged: (_) {}));
    });

    testWidgets('a lane in a language with no dictionary', (tester) async {
      await check(
        tester,
        _lane(
          code: 'nl',
          TextBody(value: 'emty', onChanged: (_) {}),
        ),
      );
    });

    testWidgets('a read-only field', (tester) async {
      await check(tester, _lane(const TextBody(value: 'emty')));
    });

    testWidgets('a disabled field', (tester) async {
      await check(
        tester,
        _lane(TextBody(value: 'emty', onChanged: (_) {}, enabled: false)),
      );
    });

    testWidgets('an address', (tester) async {
      await check(
        tester,
        _lane(
          TextBody(
            value: 'emty',
            onChanged: (_) {},
            keyboardType: TextInputType.url,
          ),
        ),
      );
    });

    testWidgets('a field that says so', (tester) async {
      await check(
        tester,
        _lane(TextBody(value: 'emty', onChanged: (_) {}, spellCheck: false)),
      );
    });

    testWidgets('a password, a code, a search', (tester) async {
      await check(
        tester,
        _lane(const InputField(value: 'emty', obscureText: true)),
      );
      await check(
        tester,
        _lane(const InputField(value: 'emty', monospace: true)),
      );
      await check(tester, _lane(SearchField(value: 'emty', onChanged: (_) {})));
    });

    testWidgets('a controller that shows no marks', (tester) async {
      final controller = TextEditingController(text: 'emty');
      addTearDown(controller.dispose);
      await check(tester, _lane(TextBody(controller: controller)));
    });
  });

  testWidgets('a field made read-only loses its marks, and gets them back', (
    tester,
  ) async {
    Widget field({required bool readOnly}) => _app(
      _lane(
        FieldStateScope(
          readOnly: readOnly,
          child: TextBody(value: 'emty', onChanged: (_) {}),
        ),
      ),
    );
    await tester.pumpWidget(field(readOnly: false));
    await tester.pump();
    expect(_marked(tester), ['emty']);
    await tester.pumpWidget(field(readOnly: true));
    await tester.pump();
    expect(_marked(tester), isEmpty);
    await tester.pumpWidget(field(readOnly: false));
    await tester.pump();
    expect(_marked(tester), ['emty']);
  });

  testWidgets('a controller another field marked shows none where it is not '
      'checked', (tester) async {
    final controller = SpellingTextController(text: 'emty');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_lane(TextBody(controller: controller))));
    await tester.pump();
    expect(_marked(tester), ['emty']);

    await tester.pumpWidget(
      _app(TextBody(key: UniqueKey(), controller: controller)),
    );
    await tester.pump();
    expect(_marked(tester), isEmpty);
  });

  testWidgets('a language is asked for once, and one that fails to load '
      'leaves the field unchecked', (tester) async {
    final asked = <String>[];
    Future<Spelling?> failing(String language) async {
      asked.add(language);
      throw StateError('no network');
    }

    await tester.pumpWidget(
      _app(
        Column(
          children: [
            for (var i = 0; i < 2; i++)
              _lane(TextBody(value: 'emty', onChanged: (_) {})),
          ],
        ),
        spelling: failing,
      ),
    );
    await tester.pump();
    expect(asked, ['en']);
    expect(_marked(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a field closed while its language loads is left alone', (
    tester,
  ) async {
    final loading = Completer<Spelling?>();
    Future<Spelling?> slow(String language) => loading.future;
    await tester.pumpWidget(
      _app(
        _lane(TextBody(value: 'emty', onChanged: (_) {})),
        spelling: slow,
      ),
    );
    await tester.pumpWidget(const SizedBox());
    loading.complete(_english);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a SpellCheck checks an app\'s own field, and skips the words '
      'its controller does', (tester) async {
    final controller = _Template(text: 'Your emty {{crt}}');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        _lane(
          SpellCheck(
            controller: controller,
            builder: (context, menu) =>
                TextField(controller: controller, contextMenuBuilder: menu),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_marked(tester), ['emty']);
  });

  testWidgets('a text replaced in one change, the first, is checked', (
    tester,
  ) async {
    final controller = SpellingTextController(text: 'your cart');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        _lane(
          SpellCheck(
            controller: controller,
            builder: (context, menu) =>
                TextField(controller: controller, contextMenuBuilder: menu),
          ),
        ),
      ),
    );
    await tester.pump();
    controller.text = 'your emty cart';
    await tester.pump(_moment);
    await tester.pump();
    expect(_marked(tester), ['emty']);
  });

  testWidgets('a text that is no field is checked, and gives the spellings '
      'of a word', (tester) async {
    final controller = SpellingTextController(text: 'your emty cart');
    addTearDown(controller.dispose);
    late BuildContext inside;
    await tester.pumpWidget(
      _app(
        _lane(
          SpellCheck(
            controller: controller,
            builder: (context, _) => Builder(
              builder: (context) {
                inside = context;
                return const Text('your emty cart');
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(controller.misspelt, const [TextRange(start: 5, end: 9)]);
    expect(SpellCheck.spellingsOf(inside, 'emty'), ['empty', 'entry']);
    expect(
      SpellCheck.spellingsOf(tester.element(find.byType(Scaffold)), 'emty'),
      isEmpty,
    );
  });

  testWidgets('a press on a field is inside what is around it', (tester) async {
    final controller = TextEditingController(text: 'Your cart');
    addTearDown(controller.dispose);
    var outside = 0, pressed = 0;
    await tester.pumpWidget(
      _app(
        TapRegion(
          onTapOutside: (_) => outside++,
          child: Listener(
            onPointerDown: (_) => pressed++,
            child: InputField(controller: controller),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    expect((outside, pressed), (0, 1));
  });
}

class _Template({super.text}) extends TextEditingController with SpellingMarks {
  @override
  Iterable<SpellingWord> wordsOf(String text) => spellingWords(
    text.replaceAllMapped(
      RegExp(r'\{\{.*?\}\}'),
      (match) => ' ' * match[0]!.length,
    ),
  );
}
