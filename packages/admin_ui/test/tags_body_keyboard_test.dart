import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Tags typed one after the other, a word left half typed, and a list pasted.

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

const _phones = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

/// A tag field that keeps its tags, between two controls, its input with the
/// keyboard.
class _Page {
  _Page(this.tester, this.tags);

  final WidgetTester tester;
  List<String> tags;

  /// Every list reported, in order.
  final reported = <List<String>>[];

  Future<void> pump() async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: AdminScope(
          child: Scaffold(
            body: Column(
              children: [
                Button('Top', onPressed: () {}),
                ContextMenuRegion(
                  entries: (_) => [MenuItem('Archive', onSelect: () {})],
                  child: StatefulBuilder(
                    builder: (context, setState) => TagsBody(
                      value: tags,
                      onChanged: (v) {
                        reported.add(v);
                        setState(() => tags = v);
                      },
                    ),
                  ),
                ),
                Button('After', onPressed: () {}),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(input, kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(typing, isTrue);
  }

  final input = find.byType(EditableText);

  EditableTextState get field => tester.state(input);

  /// What is in the input.
  String get word => field.textEditingValue.text;

  /// Whether the input has the keyboard.
  bool get typing => field.widget.focusNode.hasPrimaryFocus;

  Future<void> type(String word) async {
    tester.testTextInput.enterText(word);
    await tester.pump();
  }

  Future<void> key(LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// Enter as an engine delivers it to a text field: the key, then, as nothing
  /// took it, the field's action.
  Future<void> enter() async {
    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    if (!handled) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    }
    await tester.pumpAndSettle();
  }

  /// Puts [text] on the clipboard.
  void copy(String text) =>
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => switch (call.method) {
          'Clipboard.getData' => {'text': text},
          'Clipboard.hasStrings' => {'value': true},
          _ => null,
        },
      );

  /// Pastes with the platform's keys.
  Future<void> paste(String text) async {
    copy(text);
    final modifier = defaultTargetPlatform == TargetPlatform.macOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
  }
}

Future<_Page> _open(WidgetTester tester, [List<String> tags = const []]) async {
  final page = _Page(tester, tags);
  await page.pump();
  return page;
}

void main() {
  group('Enter', () {
    testWidgets('adds a tag and leaves the keyboard for the next', (
      tester,
    ) async {
      final page = await _open(tester);
      for (final word in ['red', ' green ', 'red', '']) {
        await page.type(word);
        await page.enter();
        expect(page.typing, isTrue, reason: 'after "$word"');
        expect(page.word, '');
      }
      expect(page.tags, ['red', 'green']);
      expect(page.reported, hasLength(2));
    }, variant: _desktop);

    testWidgets('adds a tag typed with a comma as one', (tester) async {
      final page = await _open(tester);
      await page.type('Paris');
      await page.type('Paris,');
      await page.type('Paris, France');
      expect(page.tags, isEmpty);
      await page.enter();
      expect(page.tags, ['Paris, France']);
    }, variant: _desktop);

    testWidgets('that ends what an input method composes adds nothing', (
      tester,
    ) async {
      final page = await _open(tester);
      const composing = TextEditingValue(
        text: 'かみ',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      );
      tester.testTextInput.updateEditingValue(composing);
      await tester.pump();
      // The input method takes the key, and no action comes of it.
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
      expect(page.field.textEditingValue, composing);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '紙',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();
      expect(page.tags, isEmpty);
      await page.enter();
      expect(page.tags, ['紙']);
    }, variant: _desktop);

    testWidgets('done on a phone keeps the keyboard up after a tag, and closes '
        'it with nothing typed', (tester) async {
      final page = await _open(tester);
      await page.type('red');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(page.tags, ['red']);
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
    }, variant: _phones);
  });

  group('a word left in the input', () {
    testWidgets('becomes a tag with Tab', (tester) async {
      final page = await _open(tester, ['red']);
      await page.type(' green ');
      await page.key(LogicalKeyboardKey.tab);
      expect(page.typing, isFalse);
      expect(page.reported, [
        ['red', 'green'],
      ]);
      expect(page.word, '');
    }, variant: _desktop);

    testWidgets('becomes a tag with a click elsewhere, before what the click '
        'does', (tester) async {
      final page = await _open(tester);
      await page.type('red');
      final click = await tester.startGesture(
        tester.getCenter(find.text('After')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(page.tags, ['red'], reason: 'as the button goes down');
      await click.up();
      await tester.pumpAndSettle();
      expect(page.reported, hasLength(1));

      await tester.tap(page.input, kind: PointerDeviceKind.mouse);
      await tester.pump();
      await page.type('green');
      await tester.tapAt(const Offset(780, 580), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(page.tags, ['red', 'green'], reason: 'on the empty page');
    }, variant: _desktop);

    testWidgets('is dropped when it is a tag already', (tester) async {
      final page = await _open(tester, ['red']);
      await page.type('red');
      await page.key(LogicalKeyboardKey.tab);
      expect(page.reported, isEmpty);
      expect(page.word, '');
    }, variant: _desktop);

    testWidgets('stays as a chip of the field is removed, and the keyboard '
        'with it', (tester) async {
      final page = await _open(tester, ['red', 'green']);
      await page.type('blu');
      await tester.tap(
        find.byIcon(Icons.close_rounded).first,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(page.reported, [
        ['green'],
      ]);
      expect(page.word, 'blu');
      expect(page.typing, isTrue);
    }, variant: _desktop);

    testWidgets('waits under a dialog, and is typed on after it', (
      tester,
    ) async {
      final page = await _open(tester);
      await page.type('gre');
      unawaited(
        showConfirmDialog(
          tester.element(page.input),
          title: 'Leave?',
          message: 'It is not saved.',
        ),
      );
      await tester.pumpAndSettle();
      expect(page.typing, isFalse);
      await page.key(LogicalKeyboardKey.tab);
      expect(page.reported, isEmpty);
      await page.key(LogicalKeyboardKey.escape);
      expect(page.typing, isTrue);
      expect(page.word, 'gre');
      await page.type('green');
      await page.enter();
      expect(page.tags, ['green']);
    }, variant: _desktop);

    testWidgets('waits under a menu', (tester) async {
      final page = await _open(tester, ['red']);
      await page.type('gre');
      await tester.tap(
        find.text('red'),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text('Archive'), findsOneWidget);
      expect(page.typing, isFalse);
      expect(page.reported, isEmpty);
      expect(page.word, 'gre');
      await page.key(LogicalKeyboardKey.escape);
      expect(page.typing, isTrue);
      expect(page.word, 'gre');
    }, variant: _desktop);

    testWidgets('waits while another window has the keyboard', (tester) async {
      FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
      final page = await _open(tester);
      await page.type('gre');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      final left = page.typing;
      final reported = page.reported.length;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(left, isFalse);
      expect(reported, 0);
      expect(page.typing, isTrue);
      expect(page.word, 'gre');
    }, variant: _desktop);
  });

  group('a paste', () {
    for (final (name, text) in [
      ('of lines', 'red\ngreen\nblue'),
      ("of Windows' lines", 'red\r\ngreen\r\nblue\r\n'),
      ('with commas', 'red, green,blue'),
      ("of a spreadsheet's row", 'red\tgreen\tblue'),
      ('with blanks and repeats', '\n red ,\n,red\ngreen\n\nblue, green'),
    ]) {
      testWidgets('$name adds each tag, together', (tester) async {
        final page = await _open(tester, ['black', 'green']);
        await page.paste(text);
        expect(page.reported, [
          ['black', 'green', 'red', 'blue'],
        ]);
        expect(page.word, '');
        expect(page.typing, isTrue);
      }, variant: _desktop);
    }

    testWidgets('of a list goes on from the word around the cursor', (
      tester,
    ) async {
      final page = await _open(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'reXXen',
          selection: TextSelection(baseOffset: 2, extentOffset: 4),
        ),
      );
      await tester.pump();
      await page.paste('d\ngre');
      expect(page.tags, ['red', 'green']);
    }, variant: _desktop);

    testWidgets('of one word goes in the input, to be typed on', (
      tester,
    ) async {
      final page = await _open(tester);
      await page.type('light ');
      await page.paste('green');
      expect(page.reported, isEmpty);
      expect(page.word, 'light green');
      expect(
        page.field.textEditingValue.selection,
        const TextSelection.collapsed(offset: 11),
      );
    }, variant: _desktop);

    testWidgets('with the menu of a right-click adds each tag', (tester) async {
      final page = await _open(tester);
      page.copy('red\ngreen');
      await tester.tapAt(
        tester.getCenter(page.input),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(page.tags, ['red', 'green']);
      expect(find.text('Paste'), findsNothing);
      expect(page.typing, isTrue);
    }, variant: _desktop);
  });
}
