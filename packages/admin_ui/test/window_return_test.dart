import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// What has the keyboard once another window was in front. Flutter takes the
// keyboard from the control that has it as the window is left, and gives it
// back unless the control is disabled or gone by then. What a browser does is
// in test/browser.

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// A page of Top, [body] and After, in an app that counts F2.
class _Page {
  _Page(this.tester);

  final WidgetTester tester;
  late StateSetter update;
  late BuildContext context;
  int heard = 0;

  Future<void> pump(Widget Function() body) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        builder: (context, child) => CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.f2): () => heard++,
          },
          child: child!,
        ),
        home: AdminScope(
          child: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                this.context = context;
                update = setState;
                return Column(
                  children: [
                    Button('Top', onPressed: () {}),
                    body(),
                    Button('After', onPressed: () {}),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> key(LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// Enter in a text field, as an engine delivers it.
  Future<void> enter() async {
    if (!await tester.sendKeyEvent(LogicalKeyboardKey.enter)) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    }
    await tester.pumpAndSettle();
  }

  /// Goes to another window, has [change] happen, and comes back.
  Future<void> leave([VoidCallback? change]) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    expect(holder, 'nothing', reason: 'the other window has it');
    if (change != null) update(change);
    await tester.pumpAndSettle();
    expect(holder, 'nothing', reason: 'the other window still has it');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  /// What has the keyboard: a button or a field, by its label, else the page
  /// or the dialog, where every shortcut around it is heard, or nothing.
  String get holder {
    final focus = FocusManager.instance;
    final node = focus.primaryFocus;
    if (node == focus.rootScope) return 'nothing';
    String? label;
    node?.context?.visitAncestorElements((element) {
      label = switch (element.widget) {
        Button(:final label) => label,
        InputField(:final label) => label,
        _ => null,
      };
      return label == null;
    });
    return label ??
        (node == FocusScope.of(context, createDependency: false)
            ? 'page'
            : '$node');
  }

  /// Checks that the app hears its shortcut, and that Tab goes to [next].
  Future<void> expectAlive(String next) async {
    heard = 0;
    await key(LogicalKeyboardKey.f2);
    expect(heard, 1);
    await key(LogicalKeyboardKey.tab);
    expect(holder, next);
  }
}

void main() {
  for (final how in ['disabled', 'taken away']) {
    testWidgets('a field $how after Enter leaves the keyboard on the page', (
      tester,
    ) async {
      final page = _Page(tester);
      var busy = false;
      await page.pump(
        () => busy && how == 'taken away'
            ? const Text('Name')
            : InputField(label: 'Name', enabled: !busy),
      );
      await page.key(LogicalKeyboardKey.tab);
      await page.key(LogicalKeyboardKey.tab);
      await page.enter();
      expect(page.holder, 'Name');
      await page.leave(() => busy = true);
      expect(page.holder, 'page');
      await page.expectAlive('Top');
    }, variant: _desktop);

    testWidgets('a field $how with no Enter gives the keyboard to the control '
        'before it, as with the window in front', (tester) async {
      for (final away in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        final page = _Page(tester);
        var busy = false;
        await page.pump(
          () => busy && how == 'taken away'
              ? const Text('Name')
              : InputField(label: 'Name', enabled: !busy),
        );
        await page.key(LogicalKeyboardKey.tab);
        await page.key(LogicalKeyboardKey.tab);
        expect(page.holder, 'Name');
        if (away) {
          await page.leave(() => busy = true);
        } else {
          page.update(() => busy = true);
          await tester.pumpAndSettle();
        }
        expect(page.holder, 'Top');
        await page.expectAlive('After');
      }
    }, variant: _desktop);

    testWidgets('a field $how in a dialog leaves the keyboard in the dialog', (
      tester,
    ) async {
      final page = _Page(tester);
      await page.pump(() => const SizedBox());
      await page.key(LogicalKeyboardKey.tab);
      var busy = false;
      late StateSetter update;
      showModal<void>(
        page.context,
        builder: (context) => Modal(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!busy || how == 'disabled')
                    InputField(label: 'Why', autofocus: true, enabled: !busy),
                  Button('Send', onPressed: () {}),
                ],
              );
            },
          ),
        ),
      ).ignore();
      await tester.pumpAndSettle();
      await page.enter();
      expect(page.holder, 'Why');
      await page.leave(() => update(() => busy = true));
      await page.expectAlive('Send');
      await page.key(LogicalKeyboardKey.escape);
      expect(find.text('Send'), findsNothing);
      expect(page.holder, 'Top');
    }, variant: _desktop);
  }

  testWidgets('a control that is still there has the keyboard back', (
    tester,
  ) async {
    final page = _Page(tester);
    var busy = false;
    await page.pump(() => Button('Save', onPressed: busy ? null : () {}));
    await page.key(LogicalKeyboardKey.tab);
    await page.key(LogicalKeyboardKey.tab);
    await page.leave();
    expect(page.holder, 'Save');
    await page.leave(() => busy = true);
    expect(page.holder, 'Save', reason: 'disabled, until the keyboard moves');
    await page.expectAlive('After');
  }, variant: _desktop);

  testWidgets('no control has the keyboard if none had it', (tester) async {
    final page = _Page(tester);
    var saved = false;
    await page.pump(() => Text(saved ? 'Saved' : 'Not saved'));
    expect(page.holder, 'page');
    await page.leave(() => saved = true);
    expect(page.holder, 'page');
    await page.expectAlive('Top');
  }, variant: _desktop);

  testWidgets('the keyboard is left to what is beside the app, if that had '
      'it', (tester) async {
    final page = _Page(tester);
    await page.pump(() => const InputField(label: 'Name'));
    await page.key(LogicalKeyboardKey.tab);
    // As Flutter does when a view of the app around it takes the keyboard.
    FocusManager.instance.rootScope.requestScopeFocus();
    await tester.pumpAndSettle();
    await page.leave();
    expect(page.holder, 'nothing');
  }, variant: _desktop);
}
