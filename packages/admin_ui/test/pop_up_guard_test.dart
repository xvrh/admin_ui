import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Each way the kit opens a pop-up over the page, by name.
final _openers =
    <String, Future<Object?> Function(BuildContext context, Widget body)>{
      'showModal': (context, body) =>
          showModal<Object>(context, builder: (_) => Modal(body: body)),
      'showSideSheet': (context, body) => showSideSheet<Object>(
        context,
        builder: (_) => SideSheet(child: body),
      ),
      'ModalAnchor.show': (context, body) =>
          ModalAnchor.of(context)
              .show<Object>(builder: (_) => Modal(body: body)),
      'ModalAnchor.showSheet': (context, body) =>
          ModalAnchor.of(context)
              .showSheet<Object>(builder: (_) => SideSheet(child: body)),
    };

/// Each way a user dismisses a pop-up, by name.
final _ways = <String, Future<void> Function(WidgetTester tester)>{
  'Escape': (tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape),
  'a click outside': (tester) => tester.tapAt(const Offset(5, 5)),
  'back': (tester) => tester.binding.handlePopRoute(),
  'its close button': (tester) => tester.tap(find.text('Close')),
};

/// A form of one text, dirty as soon as something is typed.
class _Draft extends FormController {
  var _status = FormStatus.clean;

  @override
  FormStatus get status => _status;
  set status(FormStatus status) {
    _status = status;
    notifyListeners();
  }

  @override
  Map<String, String?> get errors => const {};

  @override
  Future<void> submit() async {}

  @override
  void reset() {}
}

/// A form in a pop-up, under a guard.
class const _Editor(final _Draft draft, {final bool enabled = true})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
    controller: draft,
    enabled: enabled,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          label: 'Note',
          autofocus: true,
          onChanged: (_) => draft.status = FormStatus.dirty,
        ),
        Button('Close', onPressed: () => Navigator.of(context).maybePop()),
      ],
    ),
  );
}

void main() {
  late BuildContext page;
  late _Draft draft;

  setUp(() => draft = _Draft());
  tearDown(() => draft.dispose());

  Future<void> pumpPage(WidgetTester tester, {_Draft? form}) async {
    final body = Builder(
      builder: (context) {
        page = context;
        return const Text('Page');
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: AdminScope(
          child: Scaffold(
            body: form == null
                ? body
                : UnsavedChangesGuard(controller: form, child: body),
          ),
        ),
      ),
    );
  }

  final question = find.text('Discard changes?');

  Future<void> answer(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  for (final MapEntry(key: opener, value: open) in _openers.entries) {
    group(opener, () {
      for (final MapEntry(key: way, value: dismiss) in _ways.entries) {
        testWidgets('$way asks before unsaved text is lost', (tester) async {
          await pumpPage(tester);
          var closed = 0;
          open(page, _Editor(draft)).then((_) => closed++);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(EditableText), 'Half a note');
          await tester.pumpAndSettle();

          // Twice: a first Cancel leaves the next one asked too.
          for (var i = 0; i < 2; i++) {
            await dismiss(tester);
            await tester.pumpAndSettle();
            expect(question, findsOneWidget);
            await answer(tester, 'Cancel');
            expect(question, findsNothing);
            expect(find.text('Half a note'), findsOneWidget);
            final field = tester.state<EditableTextState>(
              find.byType(EditableText),
            );
            expect(field.widget.focusNode.hasPrimaryFocus, isTrue);
          }

          await dismiss(tester);
          await tester.pumpAndSettle();
          expect(closed, 0);
          await answer(tester, 'Discard');
          expect(find.byType(EditableText), findsNothing);
          expect(find.text('Page'), findsOneWidget);
          expect(closed, 1);
        });

        testWidgets('$way closes it at once with nothing typed', (
          tester,
        ) async {
          await pumpPage(tester);
          open(page, _Editor(draft));
          await tester.pumpAndSettle();

          await dismiss(tester);
          await tester.pumpAndSettle();
          expect(question, findsNothing);
          expect(find.byType(EditableText), findsNothing);
          expect(find.text('Page'), findsOneWidget);
        });
      }
    });
  }

  group('ModalAnchor', () {
    testWidgets('maybeClose asks and says whether it closed, close does not '
        'ask', (tester) async {
      await pumpPage(tester);
      final modals = ModalAnchor.of(page);
      expect(await modals.maybeClose(), isFalse);

      Object? result = 'open';
      modals
          .show<Object>(builder: (_) => Modal(body: _Editor(draft)))
          .then((value) => result = value);
      draft.status = FormStatus.dirty;
      await tester.pumpAndSettle();

      final stay = modals.maybeClose();
      await tester.pumpAndSettle();
      await answer(tester, 'Cancel');
      expect(await stay, isFalse);
      expect(modals.isOpen, isTrue);

      final leave = modals.maybeClose();
      await tester.pumpAndSettle();
      await answer(tester, 'Discard');
      expect(await leave, isTrue);
      expect(modals.isOpen, isFalse);
      expect(result, isNull);

      modals
          .show<Object>(builder: (_) => Modal(body: _Editor(draft)))
          .then((value) => result = value);
      await tester.pumpAndSettle();
      modals.close('saved');
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(result, 'saved');
    });

    testWidgets('a modal closed while it asks is not closed again by the '
        'answer', (tester) async {
      await pumpPage(tester);
      final modals = ModalAnchor.of(page);
      modals.show<void>(builder: (_) => Modal(body: _Editor(draft)));
      draft.status = FormStatus.dirty;
      await tester.pumpAndSettle();
      final leave = modals.maybeClose();
      await tester.pumpAndSettle();

      modals
        ..close()
        ..show<void>(builder: (_) => const Modal(body: Text('Next')));
      await tester.pumpAndSettle();
      await answer(tester, 'Discard');
      expect(await leave, isFalse);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('leaving the page asks for what a modal holds, once', (
      tester,
    ) async {
      await pumpPage(tester);
      ModalAnchor.of(page)
          .show<void>(builder: (_) => Modal(body: _Editor(draft)));
      draft.status = FormStatus.dirty;
      await tester.pumpAndSettle();

      // Escape, then the browser's back before an answer.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      final leave = LeaveGuardScope.confirmLeave(page);
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await answer(tester, 'Discard');
      expect(question, findsNothing);
      expect(await leave, isTrue);

      expect(await LeaveGuardScope.confirmLeave(page), isTrue);
    });

    testWidgets('a modal with nothing unsaved closes over a page that has '
        'some', (tester) async {
      final form = _Draft();
      addTearDown(form.dispose);
      await pumpPage(tester, form: form);
      form.status = FormStatus.dirty;
      for (final dismiss in _ways.values) {
        ModalAnchor.of(page)
            .show<void>(builder: (_) => Modal(body: _Editor(draft)));
        await tester.pumpAndSettle();
        await dismiss(tester);
        await tester.pumpAndSettle();
        expect(question, findsNothing);
        expect(find.byType(EditableText), findsNothing);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
    });

    testWidgets('back closes the top one of two modals, and asks for the one '
        'under it next', (tester) async {
      await pumpPage(tester);
      final over = ModalAnchorController();
      ModalAnchor.of(page).show<void>(
        builder: (_) => ModalAnchor(
          controller: over,
          child: Modal(body: _Editor(draft)),
        ),
      );
      draft.status = FormStatus.dirty;
      await tester.pumpAndSettle();
      over.show<void>(builder: (_) => const Modal(body: Text('Over')));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Over'), findsNothing);
      expect(question, findsNothing);
      expect(find.byType(EditableText), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
    });

    testWidgets('back asks for the modal left when one opened before it '
        'closes', (tester) async {
      final first = ModalAnchorController();
      final second = ModalAnchorController();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: ModalAnchor(
            controller: first,
            child: ModalAnchor(controller: second, child: const Text('Page')),
          ),
        ),
      );
      first.show<void>(builder: (_) => const Modal(body: Text('First')));
      second.show<void>(builder: (_) => Modal(body: _Editor(draft)));
      draft.status = FormStatus.dirty;
      await tester.pumpAndSettle();
      first.close();
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await answer(tester, 'Discard');
      expect(second.isOpen, isFalse);
    });

    testWidgets('a guard that is off asks nothing', (tester) async {
      await pumpPage(tester);
      ModalAnchor.of(
        page,
      ).show<void>(builder: (_) => Modal(body: _Editor(draft, enabled: false)));
      draft.status = FormStatus.dirty;
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(question, findsNothing);
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('an anchor that goes with its modal open leaves the page as '
        'it was', (tester) async {
      final modals = ModalAnchorController();
      draft.status = FormStatus.dirty;
      Widget app({required bool anchor}) => MaterialApp(
        home: UnsavedChangesGuard(
          controller: draft,
          child: anchor
              ? ModalAnchor(controller: modals, child: const Text('Page'))
              : const Text('Other'),
        ),
      );
      await tester.pumpWidget(app(anchor: true));
      modals.show<void>(builder: (_) => const Text('Modal'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(app(anchor: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Modal'), findsNothing);

      // The guard on the page takes the next back again.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
    });
  });
}
