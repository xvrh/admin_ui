import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'painted_ring.dart';

// When a `ValidationSummary` shows, by the form's `ValidationMode`: it lists
// what a refused submit found. A message an edit already shows holds the
// submit back, so there is none to refuse and the save bar says it.

const _kitLanguages = AdminLanguages([adminEn]);

extension type Contact(FormScope _s) {
  ValueCell<String> get name => _s.text('name');
  ValueCell<String> get email => _s.text('email');
}

extension type Terms(FormScope _s) {
  ValueCell<bool> get agreed => _s.boolean('agreed');
  ValueCell<bool> get adult => _s.boolean('adult');
}

typedef Values = ({String name, String email});

const _saved = (name: 'Ada', email: 'ada@example.org');
const _blank = (name: '', email: '');

const _save = ValueKey('save');

void main() {
  late List<Values> submitted;

  setUp(() => submitted = []);

  ValueFormController<Values> contactForm({
    Values initial = _saved,
    ValidationMode mode = ValidationMode.onEdit,
    Future<void> Function(Values)? onSubmit,
  }) {
    final controller = ValueFormController<Values>(
      read: (s) => (name: Contact(s).name.value, email: Contact(s).email.value),
      write: (s, v) => Contact(s)
        ..name.set(v.name)
        ..email.set(v.email),
      initial: initial,
      mode: mode,
      rules: (s) => [
        FieldRules(Contact(s).name, validators: [Validators.required()]),
        FieldRules(
          Contact(s).email,
          validators: [Validators.required(), Validators.email()],
        ),
      ],
      onSubmit: onSubmit ?? (value) async => submitted.add(value),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  Future<void> pumpForm(
    WidgetTester tester,
    ValueFormController<Values> controller,
  ) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final f = Contact(controller.scope);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(irisTheme.tokens),
        localizationsDelegates: _kitLanguages.delegates,
        home: Scaffold(
          body: ValueForm(
            controller: controller,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FormSaveBar(controller: controller, commitKey: _save),
                const ValidationSummary(),
                Field(f.name, label: 'Name'),
                Field(f.email, label: 'Email'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder input(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is FieldShell && w.label == label),
    matching: find.byType(EditableText),
  );

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(input(label), text);
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
  }

  bool focused(WidgetTester tester, String label) =>
      tester.widget<EditableText>(input(label)).focusNode.hasPrimaryFocus;

  final summary = find.byType(ValidationSummary);

  /// The fields the summary links to, as it words them.
  List<String> listed(WidgetTester tester) => [
    for (final link in tester.widgetList<TextLink>(
      find.descendant(of: summary, matching: find.byType(TextLink)),
    ))
      link.label,
  ];

  /// The summary is drawn, and `showsFor` agrees.
  bool shows(WidgetTester tester, ValueFormController<Values> controller) {
    final drawn = tester.getSize(summary).height > 0;
    expect(ValidationSummary.showsFor(controller).value, drawn);
    return drawn;
  }

  group('a form that tells as it is edited', () {
    testWidgets('an edit into a mistake holds Save back, and the save bar '
        'says it: no summary', (tester) async {
      final controller = contactForm();
      await pumpForm(tester, controller);

      await type(tester, 'Name', '');
      expect(controller.errors.keys, ['name']);
      expect(find.text('1 field needs attention'), findsOneWidget);
      expect(controller.canSubmit, isFalse);
      expect(shows(tester, controller), isFalse);

      await tapSave(tester);
      expect(submitted, isEmpty);
      expect(controller.submitAttempted, isFalse);
      expect(shows(tester, controller), isFalse);

      await type(tester, 'Email', 'ada');
      expect(find.text('2 fields need attention'), findsOneWidget);
      expect(shows(tester, controller), isFalse);
    });

    testWidgets('the save bar’s note takes the user to the first of them, and '
        'shows no summary', (tester) async {
      final controller = contactForm();
      await pumpForm(tester, controller);
      await type(tester, 'Name', '');
      await type(tester, 'Email', 'ada');
      expect(focused(tester, 'Name'), isFalse);

      await tester.tap(find.text('2 fields need attention'));
      await tester.pumpAndSettle();
      expect(focused(tester, 'Name'), isTrue);
      expect(controller.submitAttempted, isFalse);
      expect(shows(tester, controller), isFalse);
    });

    testWidgets('so does the save shortcut', (tester) async {
      final controller = contactForm();
      await pumpForm(tester, controller);
      await type(tester, 'Email', 'ada');
      await tester.tap(input('Name'));
      await tester.pumpAndSettle();
      expect(focused(tester, 'Email'), isFalse);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(focused(tester, 'Email'), isTrue);
      expect(submitted, isEmpty);
      expect(controller.submitAttempted, isFalse);
      expect(shows(tester, controller), isFalse);
    });

    testWidgets('a submit that finds what no edit showed is refused, and the '
        'summary lists it', (tester) async {
      // A new record: its name was never touched, so nothing says it is
      // wanted until Save.
      final controller = contactForm(initial: _blank);
      await pumpForm(tester, controller);
      await type(tester, 'Email', 'ada@example.org');
      expect(controller.errors, isEmpty);
      expect(controller.canSubmit, isTrue);
      expect(shows(tester, controller), isFalse);

      await tapSave(tester);
      expect(submitted, isEmpty);
      expect(controller.submitAttempted, isTrue);
      expect(shows(tester, controller), isTrue);
      expect(listed(tester), ['Name: ${controller.errors['name']}']);
      expect(focused(tester, 'Name'), isTrue);
    });

    testWidgets('from a refused submit to the next save, the summary follows '
        'the edits', (tester) async {
      final controller = contactForm(initial: _blank);
      await pumpForm(tester, controller);
      await type(tester, 'Email', 'ada@example.org');
      await tapSave(tester);
      expect(shows(tester, controller), isTrue);

      await type(tester, 'Name', 'Ada');
      expect(shows(tester, controller), isFalse);

      // The edit that held Save back with no summary before the submit.
      await type(tester, 'Email', 'ada');
      expect(shows(tester, controller), isTrue);
      expect(listed(tester), ['Email: ${controller.errors['email']}']);

      await type(tester, 'Email', 'ada@example.org');
      await tapSave(tester);
      expect(submitted, [_saved]);
      expect(controller.submitAttempted, isFalse);

      await type(tester, 'Name', '');
      expect(find.text('1 field needs attention'), findsOneWidget);
      expect(shows(tester, controller), isFalse);
    });

    testWidgets('a server’s messages are a refused submit’s', (tester) async {
      final controller = contactForm(
        onSubmit: (_) async => throw const FormSubmitException(
          fieldErrors: {'email': 'Already a contact'},
        ),
      );
      await pumpForm(tester, controller);
      await type(tester, 'Name', 'Ada L.');
      expect(shows(tester, controller), isFalse);

      await tapSave(tester);
      expect(controller.status, FormStatus.error);
      expect(shows(tester, controller), isTrue);
      expect(listed(tester), ['Email: Already a contact']);
    });
  });

  group('a form that tells on submit', () {
    testWidgets('an edit into a mistake leaves Save on; the submit is '
        'refused and the summary lists it', (tester) async {
      final controller = contactForm(mode: ValidationMode.onSubmit);
      await pumpForm(tester, controller);

      await type(tester, 'Name', '');
      await type(tester, 'Email', 'ada');
      expect(controller.errors, isEmpty);
      expect(find.textContaining('attention'), findsNothing);
      expect(controller.canSubmit, isTrue);
      expect(shows(tester, controller), isFalse);

      await tapSave(tester);
      expect(submitted, isEmpty);
      expect(shows(tester, controller), isTrue);
      expect(listed(tester), [
        'Name: ${controller.errors['name']}',
        'Email: ${controller.errors['email']}',
      ]);
      expect(focused(tester, 'Name'), isTrue);

      // Live from there: fixing one takes it off the list.
      await type(tester, 'Name', 'Ada');
      expect(listed(tester), ['Email: ${controller.errors['email']}']);
    });
  });

  testWidgets(
    'Save and an entry of the summary, clicked, show the focus on '
    'the control at fault, until it moves on',
    (tester) async {
      final controller = ValueFormController<(bool, bool)>(
        read: (s) => (Terms(s).agreed.value, Terms(s).adult.value),
        write: (s, v) => Terms(s)
          ..agreed.set(v.$1)
          ..adult.set(v.$2),
        initial: (false, false),
        requireChanges: false,
        rules: (s) => [
          for (final cell in [Terms(s).agreed, Terms(s).adult])
            FieldRules(
              cell,
              validators: [(bool on, _) => on ? null : 'Say yes'],
            ),
        ],
        onSubmit: (_) async {},
      );
      addTearDown(controller.dispose);
      final f = Terms(controller.scope);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(irisTheme.tokens),
          localizationsDelegates: _kitLanguages.delegates,
          home: Scaffold(
            body: ValueForm(
              controller: controller,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FormSaveBar(controller: controller, commitKey: _save),
                  const ValidationSummary(),
                  BooleanField(f.agreed, label: 'Terms'),
                  BooleanField(f.adult, label: 'Of age'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ring = paintedRings(irisTheme.tokens);
      void expectRingIn(String label) => expect(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is FieldShell && w.label == label,
          ),
          matching: ring,
        ),
        findsOneWidget,
      );
      await clickOn(tester, find.byKey(_save));
      expectRingIn('Terms');
      await clickOn(
        tester,
        find.descendant(of: summary, matching: find.byType(TextLink)).last,
      );
      expectRingIn('Of age');
      expect(ring, findsOneWidget);

      final adult = FocusManager.instance.primaryFocus!..unfocus();
      await tester.pumpAndSettle();
      adult.requestFocus();
      await tester.pumpAndSettle();
      expect(adult.hasPrimaryFocus, isTrue);
      expect(ring, findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );
}
