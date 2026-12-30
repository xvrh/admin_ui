import 'dart:async';

import 'package:admin_ui/src/common/ui/admin_scope.dart';
import 'package:admin_ui/src/common/ui/button.dart';
import 'package:admin_ui/src/common/ui/command_palette.dart';
import 'package:admin_ui/src/common/ui/error_text.dart';
import 'package:admin_ui/src/common/ui/field_registry.dart';
import 'package:admin_ui/src/common/ui/modal.dart';
import 'package:admin_ui/src/common/ui/modal_anchor.dart';
import 'package:admin_ui/src/common/ui/panel.dart';
import 'package:admin_ui/src/common/ui/popover.dart';
import 'package:admin_ui/src/common/ui/side_sheet.dart';
import 'package:admin_ui/src/common/ui/spinner.dart';
import 'package:admin_ui/src/common/ui/tappable.dart';
import 'package:admin_ui/src/common/ui/tip.dart';
import 'package:admin_ui/src/forms/form_actions.dart';
import 'package:admin_ui/src/forms/form_controller.dart';
import 'package:admin_ui/src/forms/form_save_bar.dart';
import 'package:admin_ui/src/forms/form_shortcuts.dart';
import 'package:admin_ui/src/forms/value_fields.dart';
import 'package:admin_ui/src/forms/value_form.dart';
import 'package:admin_ui/src/forms/value_form_controller.dart';
import 'package:admin_ui/src/shell/ui/page_scaffold.dart';
import 'package:admin_ui/src/shell/ui/save_bar.dart';
import 'package:admin_ui/src/shell/ui/save_cluster.dart';
import 'package:admin_ui/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Form({var FormStatus _status = FormStatus.clean})
    extends FormController {
  Map<String, String?> _errors = const {};
  String? failure;
  Object? thrown;
  var submits = 0;
  var resets = 0;

  /// Makes [submit] fail as a backing does: status error, then a rethrow.
  bool throwOnSubmit = false;

  @override
  FormStatus get status => _status;
  set status(FormStatus s) {
    _status = s;
    notifyListeners();
  }

  @override
  Map<String, String?> get errors => _errors;
  set errors(Map<String, String?> e) {
    _errors = e;
    notifyListeners();
  }

  @override
  String? get submitError => failure;

  @override
  Object? get submitFailure => thrown;

  @override
  Future<void> submit() async {
    submits++;
    if (throwOnSubmit) {
      status = FormStatus.error;
      throw StateError('offline');
    }
  }

  @override
  void reset() => resets++;
}

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(body: child),
);

Widget _bar(FormController form, {FormFieldRegistry? fields}) => _host(
  Align(
    alignment: Alignment.topCenter,
    child: FormSaveBar(
      controller: form,
      commitLabel: 'Save',
      showDiscard: true,
      fields: fields,
    ),
  ),
);

Button _button(WidgetTester tester, String label) => tester.widget<Button>(
  find.ancestor(of: find.text(label), matching: find.byType(Button)).first,
);

String? _tipOn(WidgetTester tester, String label) => tester
    .widgetList<Tip>(
      find.ancestor(of: find.text(label), matching: find.byType(Tip)),
    )
    .map((t) => t.message)
    .firstOrNull;

void main() {
  group('FormSaveBar maps each FormStatus', () {
    testWidgets('clean: no status, Discard and Save shown disabled', (
      tester,
    ) async {
      final form = _Form();
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));

      expect(find.text('Unsaved changes'), findsNothing);
      expect(_button(tester, 'Discard').onPressed, isNull);
      expect(_button(tester, 'Save').onPressed, isNull);
      // A label of the caller's own gets a hint that fits any submit.
      expect(_tipOn(tester, 'Save'), 'No changes');
    });

    testWidgets('clean, default label of an autosaving document: Publish '
        'says there is nothing to publish', (tester) async {
      final form = _Form();
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(
          FormSaveBar(
            controller: form,
            showDiscard: true,
            flow: SaveFlow.publish,
          ),
        ),
      );

      expect(_button(tester, 'Publish').onPressed, isNull);
      expect(_tipOn(tester, 'Publish'), 'No changes to publish');
    });

    testWidgets('clean, default label of an explicit-save form: Save, with '
        'nothing to save', (tester) async {
      final form = _Form();
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(FormSaveBar(controller: form, showDiscard: true)),
      );

      expect(find.text('Publish'), findsNothing);
      expect(_button(tester, 'Save').onPressed, isNull);
      expect(_tipOn(tester, 'Save'), 'No changes');
    });

    testWidgets('dirty: status, Discard and Save live', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));

      expect(find.text('Unsaved changes'), findsOneWidget);
      expect(_button(tester, 'Discard').onPressed, isNotNull);
      expect(_button(tester, 'Save').onPressed, isNotNull);
      await tester.tap(find.text('Discard'));
      await tester.tap(find.text('Save'));
      expect(form.resets, 1);
      expect(form.submits, 1);
    });

    testWidgets('submitting: "Saving…" and one spinner, in the button', (
      tester,
    ) async {
      final form = _Form(status: FormStatus.submitting);
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));

      expect(find.text('Saving…'), findsOneWidget);
      expect(find.byType(Spinner), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Button),
          matching: find.byType(Spinner),
        ),
        findsOneWidget,
      );
      final save = _button(tester, 'Save');
      expect(save.loading, isTrue);
      expect(save.onPressed, isNotNull, reason: 'keeps its tone');
      expect(_button(tester, 'Discard').onPressed, isNull);
    });

    testWidgets('submitted: "Saved"', (tester) async {
      final form = _Form(status: FormStatus.submitted);
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));

      expect(find.text('Saved'), findsOneWidget);
      expect(_button(tester, 'Save').onPressed, isNull);
    });

    testWidgets('error: the controller’s message, else what failed in words, '
        'else the generic one', (tester) async {
      final form = _Form(status: FormStatus.error);
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));
      expect(find.text('Couldn’t save'), findsOneWidget);
      expect(_button(tester, 'Save').onPressed, isNotNull, reason: 'retry');

      form.thrown = Exception('Connection refused');
      form.status = FormStatus.error;
      await tester.pump();
      expect(
        find.text(
          'Can’t reach the server. Check your connection and try again.',
        ),
        findsOneWidget,
      );

      form.failure = 'The slug is already taken';
      form.status = FormStatus.error;
      await tester.pump();
      expect(find.text('The slug is already taken'), findsOneWidget);
    });

    testWidgets(
      'FormActions words a failure as the ErrorTextScope above does',
      (tester) async {
        final form = _Form(status: FormStatus.error)
          ..thrown = Exception('Connection refused');
        addTearDown(form.dispose);
        await tester.pumpWidget(
          _host(
            ErrorTextScope(
              describe: (_) => 'The catalogue is offline.',
              child: Align(
                alignment: Alignment.topCenter,
                child: FormActions(controller: form),
              ),
            ),
          ),
        );
        expect(find.text('The catalogue is offline.'), findsOneWidget);
      },
    );

    testWidgets('dirty and invalid: the fields that need attention', (
      tester,
    ) async {
      final form = _Form(status: FormStatus.dirty)
        ..errors = {'name': 'Required', 'email': 'Invalid', 'phone': null};
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));

      final status = find.text('2 fields need attention');
      expect(status, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(status).text.style!.color,
        irisPalette.dangerText,
      );
      expect(find.textContaining('No changes'), findsNothing);
      expect(
        find.ancestor(of: status, matching: find.byType(Tappable)),
        findsNothing,
        reason: 'no fields to reveal, so no dead button',
      );
      expect(_button(tester, 'Save').onPressed, isNull);
      expect(_tipOn(tester, 'Save'), '2 fields need attention');
      expect(_button(tester, 'Discard').onPressed, isNotNull);

      form.errors = {'name': 'Required'};
      await tester.pump();
      expect(find.text('1 field needs attention'), findsOneWidget);
    });

    testWidgets('clean and invalid: Save says the fields stop it, not the '
        'want of changes', (tester) async {
      final form = _Form()..errors = {'name': 'Required'};
      addTearDown(form.dispose);
      for (final commit in [
        FormActions(controller: form),
        FormActions(controller: form, commitDisabledHint: 'Nothing new'),
        FormSaveBar(controller: form),
      ]) {
        await tester.pumpWidget(_host(commit));
        expect(_button(tester, 'Save').onPressed, isNull);
        expect(_tipOn(tester, 'Save'), '1 field needs attention');
      }

      form.errors = const {};
      await tester.pump();
      expect(_tipOn(tester, 'Save'), 'No changes');
    });
  });

  group('focus the first invalid field', () {
    late FormFieldRegistry fields;
    late List<FocusNode> nodes;

    Widget page(FormController form) => _host(
      FormFieldScope(
        registry: fields,
        child: Column(
          children: [
            FormSaveBar(controller: form, commitLabel: 'Save'),
            for (final (i, id) in ['name', 'email', 'phone'].indexed)
              TextField(key: ValueKey(id), focusNode: nodes[i]),
          ],
        ),
      ),
    );

    setUp(() {
      nodes = [for (var i = 0; i < 3; i++) FocusNode()];
      fields = FormFieldRegistry();
      for (final (i, id) in ['name', 'email', 'phone'].indexed) {
        fields.register(
          FormFieldEntry(id: id, label: id, focus: nodes[i].requestFocus),
        );
      }
    });

    tearDown(() {
      for (final node in nodes) {
        node.dispose();
      }
    });

    testWidgets('from the status', (tester) async {
      final form = _Form(status: FormStatus.dirty)
        ..errors = {'email': 'Invalid', 'phone': 'Required'};
      addTearDown(form.dispose);
      await tester.pumpWidget(page(form));

      await tester.tap(find.text('2 fields need attention'));
      await tester.pump();
      expect(nodes[1].hasPrimaryFocus, isTrue, reason: 'email is first');
      expect(form.submits, 0);
    });

    testWidgets('from Cmd+S', (tester) async {
      final form = _Form(status: FormStatus.dirty)..errors = {'phone': 'Req'};
      addTearDown(form.dispose);
      await tester.pumpWidget(page(form));
      nodes[0].requestFocus();
      await tester.pump();

      await _pressSave(tester, meta: true);
      await tester.pump();
      expect(nodes[2].hasPrimaryFocus, isTrue);
      expect(form.submits, 0);
    });

    testWidgets('FormActions in a header, given the body’s registry', (
      tester,
    ) async {
      final form = _Form(status: FormStatus.dirty)..errors = {'name': 'Req'};
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              FormActions(controller: form, fields: fields),
              FormFieldScope(
                registry: fields,
                child: TextField(focusNode: nodes[0]),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('1 field needs attention'));
      await tester.pump();
      expect(nodes[0].hasPrimaryFocus, isTrue);
    });
  });

  group('Discard', () {
    testWidgets('is present but disabled while clean, not inserted on the '
        'first edit', (tester) async {
      final form = _Form();
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));
      final clean = tester.getRect(find.text('Discard'));
      expect(_button(tester, 'Discard').onPressed, isNull);

      form.status = FormStatus.dirty;
      await tester.pump();
      expect(tester.getRect(find.text('Discard')), clean);
      expect(_button(tester, 'Discard').onPressed, isNotNull);
    });

    testWidgets('FormActions too', (tester) async {
      final form = _Form();
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(
          Center(
            child: FormActions(
              controller: form,
              commitLabel: 'Save',
              showDiscard: true,
            ),
          ),
        ),
      );
      expect(find.text('Discard'), findsOneWidget);
      expect(_button(tester, 'Discard').onPressed, isNull);
    });
  });

  group('no shift while saving', () {
    Future<Map<String, Rect>> rects(
      WidgetTester tester,
      List<String> labels,
    ) async => {
      for (final label in labels)
        label: tester.getRect(
          find.ancestor(of: find.text(label), matching: find.byType(Button)),
        ),
    };

    testWidgets('FormSaveBar: unsaved → saving → saved', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form));
      final unsaved = await rects(tester, ['Discard', 'Save']);
      final statusEnd = tester.getRect(find.text('Unsaved changes')).right;

      form.status = FormStatus.submitting;
      await tester.pump();
      expect(await rects(tester, ['Discard', 'Save']), unsaved);
      expect(tester.getRect(find.text('Saving…')).right, statusEnd);

      form.status = FormStatus.submitted;
      await tester.pump();
      expect(await rects(tester, ['Discard', 'Save']), unsaved);
    });

    testWidgets('SaveBar with Save and a split Publish', (tester) async {
      Widget bar(SaveState state, {bool publishing = false}) => _host(
        SaveBar(
          state: state,
          committing: publishing,
          onDiscard: () {},
          onSave: () {},
          onCommit: () {},
          overflowActions: [
            SaveBarAction(label: 'Duplicate', onPressed: () {}),
          ],
          commitMenu: [SaveBarAction(label: 'Schedule…', onPressed: () {})],
        ),
      );
      const labels = ['Discard', 'Save', 'Publish'];
      await tester.pumpWidget(bar(SaveState.unsaved));
      final unsaved = await rects(tester, labels);
      final more = tester.getRect(find.byIcon(Icons.more_horiz_rounded));

      await tester.pumpWidget(bar(SaveState.saving));
      expect(await rects(tester, labels), unsaved);
      expect(tester.getRect(find.byIcon(Icons.more_horiz_rounded)), more);
      expect(find.byType(Spinner), findsOneWidget);

      await tester.pumpWidget(bar(SaveState.unsaved, publishing: true));
      expect(await rects(tester, labels), unsaved);
      expect(find.byType(Spinner), findsOneWidget);
    });
  });

  group('Cmd+S / Ctrl+S', () {
    Widget page(FormController form) => _host(
      Column(
        children: [
          FormSaveBar(controller: form, commitLabel: 'Save'),
          const TextField(key: ValueKey('field')),
        ],
      ),
    );

    for (final meta in [true, false]) {
      final name = meta ? 'Cmd+S' : 'Ctrl+S';
      testWidgets('$name saves from a field and is consumed', (tester) async {
        final form = _Form(status: FormStatus.dirty);
        addTearDown(form.dispose);
        await tester.pumpWidget(page(form));
        await tester.tap(find.byKey(const ValueKey('field')));
        await tester.pump();

        final handled = await _pressSave(tester, meta: meta);
        expect(form.submits, 1);
        expect(handled, isTrue, reason: 'kept from the browser');
      });
    }

    testWidgets('a save that fails shows in the status, not the zone', (
      tester,
    ) async {
      final form = _Form(status: FormStatus.dirty)..throwOnSubmit = true;
      addTearDown(form.dispose);
      await tester.pumpWidget(page(form));

      await _pressSave(tester, meta: true);
      await tester.pump();
      expect(form.submits, 1);
      expect(form.status, FormStatus.error);
      expect(tester.takeException(), isNull);

      await tester.tap(find.widgetWithText(Button, 'Save'));
      await tester.pump();
      expect(form.submits, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a clean form swallows the key and does nothing', (
      tester,
    ) async {
      final form = _Form();
      addTearDown(form.dispose);
      await tester.pumpWidget(page(form));

      expect(await _pressSave(tester, meta: true), isTrue);
      expect(form.submits, 0);
    });

    testWidgets('Shift or Alt with it is not the shortcut', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(page(form));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      expect(form.submits, 0);
    });

    testWidgets('only while its route is on top', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(page(form));
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push<void>(
        MaterialPageRoute(builder: (_) => const Scaffold(body: Text('over'))),
      );
      await tester.pumpAndSettle();

      expect(await _pressSave(tester, meta: true), isFalse);
      expect(form.submits, 0);

      navigator.pop();
      await tester.pumpAndSettle();
      await _pressSave(tester, meta: true);
      expect(form.submits, 1);
    });

    testWidgets('unmounted, it is gone', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(page(form));
      await tester.pumpWidget(_host(const SizedBox()));

      expect(await _pressSave(tester, meta: true), isFalse);
      expect(form.submits, 0);
    });

    testWidgets('FormShortcuts wraps a custom surface; one controller in '
        'two places acts once', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(
          FormShortcuts(
            controller: form,
            child: Column(
              children: [
                FormActions(controller: form),
                const TextField(key: ValueKey('field')),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('field')));
      await _pressSave(tester, meta: false);
      expect(form.submits, 1);
    });

    testWidgets('of two forms, the one holding focus saves', (tester) async {
      final a = _Form(status: FormStatus.dirty);
      final b = _Form(status: FormStatus.dirty);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              FormShortcuts(
                controller: a,
                child: const TextField(key: ValueKey('a')),
              ),
              FormShortcuts(controller: b, child: const SizedBox()),
            ],
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('a')));
      await _pressSave(tester, meta: true);
      expect(a.submits, 1);
      expect(b.submits, 0);
    });

    const desktop = TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    });

    Future<bool> save(WidgetTester tester) =>
        _pressSave(tester, meta: defaultTargetPlatform == TargetPlatform.macOS);

    Future<void> click(WidgetTester tester, String key) async {
      await tester.tap(
        find.byKey(ValueKey(key)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
    }

    _Form unsaved() {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      return form;
    }

    testWidgets('a form under a modal of its anchor is not saved, and one in '
        'the modal is', (tester) async {
      final form = unsaved();
      final inSheet = unsaved();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: AdminScope(
            child: Scaffold(body: FormSaveBar(controller: form)),
          ),
        ),
      );
      final context = tester.element(find.byType(FormSaveBar));
      final modals = ModalAnchor.of(context);

      unawaited(showCommandPalette(context));
      await tester.pumpAndSettle();
      expect(await save(tester), isTrue, reason: 'kept from the browser');
      expect(form.submits, 0);

      // The page is on top again as soon as the palette starts to leave.
      modals.close();
      await tester.pump();
      expect(await save(tester), isTrue);
      expect(form.submits, 1);
      await tester.pumpAndSettle();

      unawaited(
        modals.showSheet<void>(
          builder: (_) => SideSheet(
            title: 'Edit',
            child: FormActions(controller: inSheet),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(await save(tester), isTrue);
      expect(form.submits, 1);
      expect(inSheet.submits, 1);
    }, variant: desktop);

    for (final nested in [false, true]) {
      final where = nested ? 'over a nested navigator' : 'in its navigator';
      testWidgets('a form under a dialog $where is not saved, and one in the '
          'dialog is', (tester) async {
        final form = unsaved();
        final inDialog = unsaved();
        final bar = Scaffold(body: FormSaveBar(controller: form));
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(defaultTokens),
            home: nested
                ? Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute<void>(builder: (_) => bar),
                  )
                : bar,
          ),
        );
        final context = tester.element(find.byType(FormSaveBar));

        unawaited(
          showModal<void>(context, builder: (_) => const Modal(title: 'Busy')),
        );
        await tester.pumpAndSettle();
        expect(await save(tester), isTrue, reason: 'kept from the browser');
        expect(form.submits, 0);

        unawaited(
          showModal<void>(
            context,
            builder: (_) => Modal(
              title: 'Edit',
              actions: [FormActions(controller: inDialog)],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await save(tester);
        expect(form.submits, 0);
        expect(inDialog.submits, 1);

        Navigator.of(context, rootNavigator: true)
          ..pop()
          ..pop();
        await tester.pumpAndSettle();
        await save(tester);
        expect(form.submits, 1);
      }, variant: desktop);
    }

    testWidgets('a form on a hidden page that is kept is not saved', (
      tester,
    ) async {
      final forms = [unsaved(), unsaved()];
      Widget pages(int shown) => _host(
        IndexedStack(
          index: shown,
          children: [
            for (final (i, form) in forms.indexed)
              Column(
                children: [
                  FormSaveBar(controller: form),
                  TextField(key: ValueKey('page $i')),
                ],
              ),
          ],
        ),
      );
      await tester.pumpWidget(pages(0));
      await click(tester, 'page 0');
      await save(tester);
      expect(forms.map((form) => form.submits), [1, 0]);

      await tester.pumpWidget(pages(1));
      await save(tester);
      expect(forms.map((form) => form.submits), [1, 1]);

      await tester.pumpWidget(
        _host(
          Visibility.maintain(
            visible: false,
            child: FormSaveBar(controller: forms.first),
          ),
        ),
      );
      expect(await save(tester), isFalse);
      expect(forms.first.submits, 1);

      final shown = _Form();
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              FormSaveBar(controller: shown),
              Offstage(child: FormSaveBar(controller: forms.first)),
            ],
          ),
        ),
      );
      await save(tester);
      expect(forms.first.submits, 1);
    }, variant: desktop);

    /// Two cards, 'Shop' and 'Taxes', each with a field, a button that opens
    /// a pop-up with a field, and its own save.
    Widget cards(FormController shop, FormController taxes) => _host(
      Column(
        children: [
          for (final (name, form) in [('Shop', shop), ('Taxes', taxes)])
            Panel(
              title: name,
              child: Column(
                children: [
                  TextField(key: ValueKey(name)),
                  Popover(
                    anchor: (context, popover) => Button(
                      'More',
                      key: ValueKey('$name more'),
                      onPressed: popover.toggle,
                    ),
                    content: (_, _) => TextField(key: ValueKey('$name pop-up')),
                  ),
                  FormActions(controller: form),
                ],
              ),
            ),
        ],
      ),
    );

    testWidgets('of two cards that each save, the one being typed in', (
      tester,
    ) async {
      final shop = unsaved();
      final taxes = unsaved();
      await tester.pumpWidget(cards(shop, taxes));

      await click(tester, 'Shop');
      await save(tester);
      expect((shop.submits, taxes.submits), (1, 0));
      await click(tester, 'Taxes');
      await save(tester);
      expect((shop.submits, taxes.submits), (1, 1));

      await click(tester, 'Shop more');
      await click(tester, 'Shop pop-up');
      await save(tester);
      expect((shop.submits, taxes.submits), (2, 1));
    }, variant: desktop);

    testWidgets("a page's form is saved from its own fields, beside a card "
        'that saves by itself', (tester) async {
      final page = unsaved();
      final card = unsaved();
      await tester.pumpWidget(
        _host(
          FormErrorsScope(
            controller: page,
            child: Column(
              children: [
                Column(
                  children: [
                    const TextField(key: ValueKey('page')),
                    FormErrorsScope(
                      controller: card,
                      child: Column(
                        children: [
                          const TextField(key: ValueKey('card')),
                          FormActions(controller: card),
                        ],
                      ),
                    ),
                  ],
                ),
                FormSaveBar(controller: page),
              ],
            ),
          ),
        ),
      );
      await click(tester, 'page');
      await save(tester);
      expect((page.submits, card.submits), (1, 0));
      await click(tester, 'card');
      await save(tester);
      expect((page.submits, card.submits), (1, 1));
    }, variant: desktop);

    _Form clean() {
      final form = _Form();
      addTearDown(form.dispose);
      return form;
    }

    /// A page with a field and its own save, at the top or at the bottom,
    /// around [card].
    Widget pageWith(
      FormController form,
      Widget card, {
      bool saveOnTop = false,
    }) => MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: PageScaffold(
          title: 'Settings',
          actions: [if (saveOnTop) FormActions(controller: form)],
          bottomBar: saveOnTop
              ? null
              : FormSaveBar(
                  controller: form,
                  placement: SaveBarPlacement.bottom,
                ),
          body: Column(
            children: [
              const TextField(key: ValueKey('page')),
              card,
            ],
          ),
        ),
      ),
    );

    Widget cardOf(FormController form) => Column(
      children: [
        const TextField(key: ValueKey('card')),
        FormActions(controller: form),
      ],
    );

    testWidgets('with the focus in neither of two forms, the one with unsaved '
        'changes', (tester) async {
      final shop = unsaved();
      final taxes = clean();
      await tester.pumpWidget(cards(shop, taxes));
      await save(tester);
      expect((shop.submits, taxes.submits), (1, 0));

      // Of a page and a card, both changed, the last: the focus has left the
      // field that was being typed in, wherever that was.
      final form = unsaved();
      final cardForm = unsaved();
      await tester.pumpWidget(
        pageWith(form, Panel(child: cardOf(cardForm)), saveOnTop: true),
      );
      await click(tester, 'card');
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await save(tester);
      expect((form.submits, cardForm.submits), (0, 1));
    }, variant: desktop);

    for (final saveOnTop in [false, true]) {
      final layout = saveOnTop ? 'its save on top' : 'a bar at its bottom';
      for (final scoped in [false, true]) {
        final which = scoped ? 'a card in its scope' : 'a card with no scope';
        testWidgets('a page with $layout is saved from a field of its own, '
            'beside $which', (tester) async {
          for (final cardForm in [clean(), unsaved()]) {
            final form = unsaved();
            Widget card = Panel(child: cardOf(cardForm));
            if (scoped) {
              card = FormErrorsScope(controller: cardForm, child: card);
            }
            await tester.pumpWidget(pageWith(form, card, saveOnTop: saveOnTop));
            await click(tester, 'page');
            await save(tester);
            expect((form.submits, cardForm.submits), (1, 0));

            if (cardForm.hasUnsavedChanges) {
              await click(tester, 'card');
              await save(tester);
              expect((form.submits, cardForm.submits), (1, 1));
            }
            await tester.pumpWidget(const SizedBox());
          }
        }, variant: desktop);
      }
    }

    for (final saveOnTop in [false, true]) {
      final layout = saveOnTop ? 'its save on top' : 'a bar at its bottom';
      testWidgets('beside a page with $layout, a second press from a card '
          'saves nothing more', (tester) async {
        final form = unsaved();
        final cardForm = unsaved();
        await tester.pumpWidget(
          pageWith(form, Panel(child: cardOf(cardForm)), saveOnTop: saveOnTop),
        );
        await click(tester, 'card');
        await save(tester);
        expect((form.submits, cardForm.submits), (0, 1));
        for (final status in [FormStatus.submitting, FormStatus.submitted]) {
          cardForm.status = status;
          await tester.pump();
          await save(tester);
          expect((form.submits, cardForm.submits), (0, 1), reason: '$status');
        }

        // What has changed since is not left out, wherever the focus is.
        form.status = FormStatus.clean;
        form.status = FormStatus.dirty;
        await tester.pump();
        await save(tester);
        expect((form.submits, cardForm.submits), (1, 1));
      }, variant: desktop);
    }

    /// A form of one text, that [saved] tells of. Its save begins once its
    /// checks are done, not as it is asked for.
    ValueFormController<String> textForm(List<String> saved) {
      final form = ValueFormController<String>(
        read: (s) => s.text('name').value,
        write: (s, name) => s.text('name').set(name),
        initial: '',
        onSubmit: (name) async => saved.add(name),
      );
      addTearDown(form.dispose);
      return form;
    }

    testWidgets('a save by its button hands the key to no form that had '
        'changes then', (tester) async {
      final saved = <String>[];
      final form = textForm(saved);
      final other = textForm(saved);
      Widget page({bool both = true}) => _host(
        Column(
          children: [
            Panel(
              child: ValueForm(controller: form, child: cardOf(form)),
            ),
            if (both) Panel(child: FormActions(controller: other)),
          ],
        ),
      );
      await tester.pumpWidget(page());
      form.scope.text('name').set('Weekly');
      other.scope.text('name').set('Half');
      await tester.pumpAndSettle();
      await click(tester, 'card');
      await tester.tap(find.text('Save').first, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await click(tester, 'card');
      await save(tester);
      await tester.pumpAndSettle();
      expect(saved, ['Weekly']);

      // Nor once its save control has gone and come back.
      await tester.pumpWidget(page(both: false));
      await tester.pumpWidget(page());
      await save(tester);
      await tester.pumpAndSettle();
      expect(saved, ['Weekly']);

      // Until it is saved, and changes again.
      await tester.tap(find.text('Save').last, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(saved, ['Weekly', 'Half']);
      other.scope.text('name').set('Whole');
      await tester.pumpAndSettle();
      await save(tester);
      await tester.pumpAndSettle();
      expect(saved, ['Weekly', 'Half', 'Whole']);
    }, variant: desktop);

    testWidgets('a second press from a page whose fields are in no scope does '
        'not save a card', (tester) async {
      final saved = <String>[];
      final form = textForm(saved);
      final cardForm = textForm(saved);
      await tester.pumpWidget(
        pageWith(
          form,
          Column(
            children: [
              Panel(
                child: ValueForm(controller: cardForm, child: cardOf(cardForm)),
              ),
              // The page's second save: both tell of the one it begins.
              FormActions(controller: form),
            ],
          ),
        ),
      );
      cardForm.scope.text('name').set('Half');
      form.scope.text('name').set('Weekly');
      await tester.pumpAndSettle();
      await click(tester, 'page');
      for (var i = 0; i < 3; i++) {
        await save(tester);
        await tester.pumpAndSettle();
        expect(saved, ['Weekly']);
      }
      await click(tester, 'card');
      await save(tester);
      await tester.pumpAndSettle();
      expect(saved, ['Weekly', 'Half']);
    }, variant: desktop);

    testWidgets('a page is saved from a field of its own that shares a panel '
        'with a card whose save is beside its scope', (tester) async {
      final form = unsaved();
      final cardForm = unsaved();
      await tester.pumpWidget(
        pageWith(
          form,
          Panel(
            child: Column(
              children: [
                const TextField(key: ValueKey('page in panel')),
                FormErrorsScope(
                  controller: cardForm,
                  child: const TextField(key: ValueKey('card')),
                ),
                FormActions(controller: cardForm),
              ],
            ),
          ),
        ),
      );
      await click(tester, 'page in panel');
      await save(tester);
      expect((form.submits, cardForm.submits), (1, 0));
      await click(tester, 'card');
      await save(tester);
      expect((form.submits, cardForm.submits), (1, 1));
    }, variant: desktop);

    testWidgets('a form that can be saved as it is keeps the key from another '
        'one', (tester) async {
      var saved = 0;
      final asIs = ValueFormController<String>(
        read: (s) => s.text('name').value,
        write: (s, name) => s.text('name').set(name),
        initial: 'Weekly',
        requireChanges: false,
        onSubmit: (_) async => saved++,
      );
      addTearDown(asIs.dispose);
      final other = unsaved();
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              FormActions(controller: other),
              ValueForm(controller: asIs, child: cardOf(asIs)),
              Panel(child: FormActions(controller: other)),
            ],
          ),
        ),
      );
      expect(asIs.status, FormStatus.clean);
      await click(tester, 'card');
      await save(tester);
      await tester.pumpAndSettle();
      expect((saved, other.submits), (1, 0));
    }, variant: desktop);

    testWidgets('a page is saved with the focus in a card that has no changes, '
        'with or without its scope', (tester) async {
      for (final scoped in [false, true]) {
        final form = unsaved();
        final cardForm = clean();
        Widget card = Panel(child: cardOf(cardForm));
        if (scoped) card = FormErrorsScope(controller: cardForm, child: card);
        await tester.pumpWidget(pageWith(form, card));
        await click(tester, 'page');
        await click(tester, 'card');
        await save(tester);
        expect((form.submits, cardForm.submits), (1, 0), reason: '$scoped');
        await tester.pumpWidget(const SizedBox());
      }
    }, variant: desktop);

    testWidgets('a page with its save on top is saved from a field of its own '
        'that has scrolled away', (tester) async {
      final form = unsaved();
      final cardForm = unsaved();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _host(
          FormErrorsScope(
            controller: form,
            child: Column(
              children: [
                FormActions(controller: form),
                Expanded(
                  child: ListView(
                    controller: scroll,
                    children: [
                      const TextField(key: ValueKey('page')),
                      const SizedBox(height: 4000),
                      FormErrorsScope(
                        controller: cardForm,
                        child: cardOf(cardForm),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await click(tester, 'page');
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('card')), findsOneWidget);
      await save(tester);
      expect((form.submits, cardForm.submits), (1, 0));
    }, variant: desktop);

    testWidgets('a page with a bar at its bottom is saved from a field of its '
        'own, beside a card that is no panel', (tester) async {
      final form = unsaved();
      final cardForm = unsaved();
      await tester.pumpWidget(pageWith(form, cardOf(cardForm)));
      await click(tester, 'page');
      await save(tester);
      expect((form.submits, cardForm.submits), (1, 0));
    }, variant: desktop);

    testWidgets('a page is saved from a field of its own that shares a panel '
        'with a form in its scope, or with one that has no changes', (
      tester,
    ) async {
      for (final inside in [unsaved(), clean()]) {
        final form = unsaved();
        final section = inside.hasUnsavedChanges
            ? FormErrorsScope(controller: inside, child: cardOf(inside))
            : cardOf(inside);
        await tester.pumpWidget(
          _host(
            Column(
              children: [
                FormSaveBar(controller: form),
                Panel(
                  child: Column(
                    children: [
                      const TextField(key: ValueKey('page')),
                      section,
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        await click(tester, 'page');
        await save(tester);
        expect((form.submits, inside.submits), (1, 0));
        await tester.pumpWidget(const SizedBox());
      }
    }, variant: desktop);

    testWidgets("a card or a pop-up in the page's scope is saved from its own "
        'field', (tester) async {
      final form = unsaved();
      final cardForm = unsaved();
      final popUp = unsaved();
      await tester.pumpWidget(
        FormErrorsScope(
          controller: form,
          child: pageWith(
            form,
            Panel(
              child: Column(
                children: [
                  cardOf(cardForm),
                  Popover(
                    anchor: (context, popover) => Button(
                      'New category',
                      key: const ValueKey('open'),
                      onPressed: popover.toggle,
                    ),
                    content: (_, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const TextField(key: ValueKey('pop-up')),
                        FormActions(controller: popUp),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      List<int> submits() => [
        for (final f in [form, cardForm, popUp]) f.submits,
      ];
      await click(tester, 'card');
      await save(tester);
      expect(submits(), [0, 1, 0]);

      // Open, the pop-up has the focus before any of its fields.
      await click(tester, 'open');
      await save(tester);
      expect(submits(), [0, 1, 1]);
      await click(tester, 'pop-up');
      await save(tester);
      expect(submits(), [0, 1, 2]);
      popUp.status = FormStatus.clean;
      await tester.pumpAndSettle();
      await save(tester);
      expect(submits(), [0, 1, 2]);
    }, variant: desktop);

    testWidgets('a form on a tab that is kept but not shown is not saved', (
      tester,
    ) async {
      final forms = [unsaved(), clean()];
      final tabs = TabController(length: 2, vsync: tester);
      addTearDown(tabs.dispose);
      await tester.pumpWidget(
        _host(
          TabBarView(
            controller: tabs,
            children: [
              for (final (i, form) in forms.indexed)
                _Kept(
                  child: FormErrorsScope(
                    controller: form,
                    child: Column(
                      children: [
                        TextField(key: ValueKey('tab $i')),
                        FormActions(controller: form),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      await click(tester, 'tab 0');
      final focus = FocusManager.instance.primaryFocus;
      tabs.index = 1;
      await tester.pumpAndSettle();
      // Left behind on the hidden tab, the focus names no form.
      expect(FocusManager.instance.primaryFocus, focus);
      expect(await save(tester), isTrue);
      expect(forms.map((form) => form.submits), [0, 0]);

      forms.last.status = FormStatus.dirty;
      await save(tester);
      expect(forms.map((form) => form.submits), [0, 1]);
    }, variant: desktop);

    testWidgets('a form whose save is kept out of sight is saved from its own '
        'field, or when it is the only one', (tester) async {
      final form = unsaved();
      final other = clean();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      Widget list({required bool alone}) => _host(
        ListView(
          controller: scroll,
          children: [
            _Kept(child: FormActions(controller: form)),
            const SizedBox(height: 4000),
            FormErrorsScope(
              controller: form,
              child: const TextField(key: ValueKey('field')),
            ),
            if (!alone) Panel(child: FormActions(controller: other)),
          ],
        ),
      );
      await tester.pumpWidget(list(alone: false));
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      await save(tester);
      expect(form.submits, 0);
      await click(tester, 'field');
      await save(tester);
      expect(form.submits, 1);

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpWidget(list(alone: true));
      await tester.pumpAndSettle();
      await save(tester);
      expect(form.submits, 2);
    }, variant: desktop);

    testWidgets('of two saves of one form, the one that knows its fields shows '
        'the invalid one', (tester) async {
      final form = unsaved()..errors = {'name': 'Required'};
      var shown = 0;
      final fields = FormFieldRegistry()
        ..register(
          FormFieldEntry(id: 'name', label: 'Name', focus: () => shown++),
        );
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              FormSaveBar(controller: form, fields: fields),
              Panel(child: cardOf(form)),
            ],
          ),
        ),
      );
      await click(tester, 'card');
      await save(tester);
      expect(shown, 1);
    }, variant: desktop);

    testWidgets(
      'under SaveFlow.publish the key is consumed, never publishing',
      (tester) async {
        final form = _Form(status: FormStatus.dirty);
        addTearDown(form.dispose);
        await tester.pumpWidget(
          _host(
            Center(
              child: FormActions(controller: form, flow: SaveFlow.publish),
            ),
          ),
        );
        expect(await _pressSave(tester, meta: true), isTrue);
        expect(form.submits, 0);
      },
    );

    testWidgets('saveShortcut: false opts out', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(FormSaveBar(controller: form, saveShortcut: false)),
      );
      expect(await _pressSave(tester, meta: true), isFalse);
      expect(form.submits, 0);
    });
  });

  group('semantics', () {
    testWidgets('the status is a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(_bar(form, fields: FormFieldRegistry()));

      bool live(String text) => tester
          .getSemantics(find.text(text))
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion;
      expect(live('Unsaved changes'), isTrue);

      form.status = FormStatus.submitting;
      await tester.pump();
      expect(live('Saving…'), isTrue);

      form.errors = {'name': 'Required'};
      form.status = FormStatus.dirty;
      await tester.pump();
      // One node: a button named by the message, which is the live region.
      final invalid = tester
          .getSemantics(find.text('1 field needs attention'))
          .getSemanticsData();
      expect(invalid.flagsCollection.isLiveRegion, isTrue);
      expect(invalid.flagsCollection.isButton, isTrue);
      expect(invalid.label, '1 field needs attention');
      semantics.dispose();
    });

    testWidgets('the compact status names itself', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: const AdminBreakpoints().medium - 1,
              child: SaveBar(state: SaveState.unsaved, onSave: () {}),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Unsaved changes'), findsOneWidget);
      final node = tester.getSemantics(
        find.bySemanticsLabel('Unsaved changes'),
      );
      expect(node.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
      semantics.dispose();
    });

    testWidgets('the split caret is named and the overflow is "More actions"', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(
          Center(
            child: FormActions(
              controller: form,
              overflowActions: [
                SaveBarAction(label: 'Duplicate', onPressed: () {}),
              ],
              commitMenu: [SaveBarAction(label: 'Schedule…', onPressed: () {})],
            ),
          ),
        ),
      );
      expect(find.byType(SplitButton), findsOneWidget);
      expect(
        tester.widget<SplitButton>(find.byType(SplitButton)).menuSemanticLabel,
        'More publish options',
      );
      expect(find.bySemanticsLabel('More publish options'), findsOneWidget);
      expect(find.bySemanticsLabel('More actions'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('the default submit label follows the flow', () {
    for (final flow in SaveFlow.values) {
      final publish = flow == SaveFlow.publish;
      final label = publish ? 'Publish' : 'Save';
      final saving = publish ? 'Publishing…' : 'Saving…';
      testWidgets('FormActions, ${flow.name} → "$label"', (tester) async {
        final form = _Form(status: FormStatus.dirty);
        addTearDown(form.dispose);
        await tester.pumpWidget(
          _host(
            Center(
              child: FormActions(controller: form, flow: flow),
            ),
          ),
        );
        expect(find.widgetWithText(Button, label), findsOneWidget);
        await tester.tap(find.text(label));
        expect(form.submits, 1);

        form.status = FormStatus.submitting;
        await tester.pump();
        expect(find.text(saving), findsOneWidget);
      });

      testWidgets('FormSaveBar, ${flow.name} → "$label"', (tester) async {
        final form = _Form(status: FormStatus.dirty);
        addTearDown(form.dispose);
        await tester.pumpWidget(
          _host(FormSaveBar(controller: form, flow: flow)),
        );
        expect(find.widgetWithText(Button, label), findsOneWidget);
      });
    }

    testWidgets('a label of the caller’s own still wins', (tester) async {
      final form = _Form(status: FormStatus.dirty);
      addTearDown(form.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              FormSaveBar(controller: form, commitLabel: 'Go live'),
              FormActions(
                controller: form,
                flow: SaveFlow.publish,
                commitLabel: 'Update',
                saveShortcut: false,
              ),
            ],
          ),
        ),
      );
      expect(find.widgetWithText(Button, 'Go live'), findsOneWidget);
      expect(find.widgetWithText(Button, 'Update'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Publish'), findsNothing);
    });
  });

  testWidgets('SaveCluster alone keeps its buttons in one row', (tester) async {
    await tester.pumpWidget(
      _host(
        Center(
          child: SaveCluster(
            state: SaveState.unsaved,
            onDiscard: () {},
            onSave: () {},
          ),
        ),
      ),
    );
    final discard = tester.getRect(find.text('Discard'));
    final save = tester.getRect(find.text('Save'));
    expect(discard.center.dy, save.center.dy);
    expect(discard.right, lessThan(save.left));
  });
}

/// Presses S with Cmd ([meta]) or Ctrl held; returns whether the press was
/// handled.
Future<bool> _pressSave(WidgetTester tester, {required bool meta}) async {
  final modifier = meta
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  final handled = await tester.sendKeyDownEvent(LogicalKeyboardKey.keyS);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.keyS);
  await tester.sendKeyUpEvent(modifier);
  return handled;
}

/// Keeps [child] alive in a tab or a list that no longer shows it.
class const _Kept({required final Widget child}) extends StatefulWidget {
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
