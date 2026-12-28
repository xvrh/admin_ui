import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _p = irisPalette;

Widget _host(Widget child, {AdminRadii? radii}) => MaterialApp(
  theme: buildAppTheme(AdminTokens.from(palette: _p, radii: radii)),
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(40),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 320, child: child),
      ),
    ),
  ),
);

/// An in-memory library of [assets]; an id it lacks resolves to null, one in
/// [failing] throws.
class _Source(
  final Map<String, Asset> assets, {
  final Set<String> failing = const {},
}) implements AssetSource {
  final resolved = <String>[];

  @override
  Future<Asset?> resolve(String id) async {
    resolved.add(id);
    if (failing.contains(id)) throw StateError('offline');
    return assets[id];
  }

  @override
  Future<AssetBrowseResult> browse({
    int index = 0,
    int size = 24,
    String? query,
    AssetType? filter,
    List<FilterCondition> where = const [],
  }) async => AssetBrowseResult(assets.values.toList(), assets.length);

  @override
  Future<Asset?> upload(
    WebFile file, {
    required String mime,
    void Function(double progress)? onProgress,
    Future<void>? cancelled,
  }) async => null;

  @override
  Future<Asset?> updateAlt(String id, Map<String, String> alt) async => null;
}

const _hero = Asset(id: '1', name: 'hero.jpg', swatch: Color(0xFF0F9D8F));
const _other = Asset(id: '1', name: 'other.jpg', swatch: Color(0xFFD24B3E));

/// The accessible names of the image tiles.
Iterable<String> _tiles(WidgetTester tester) => tester
    .widgetList<Tappable>(find.byType(Tappable))
    .map((t) => t.semanticLabel)
    .nonNulls;

void main() {
  group('AssetBody', () {
    testWidgets('mounts with a value inside a scope and resolves it', (
      tester,
    ) async {
      final source = _Source({'1': _hero});
      await tester.pumpWidget(
        _host(
          AssetSourceScope(
            source: source,
            child: AssetBody(value: '1', onChanged: (_) {}),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(source.resolved, ['1']);
      expect(_tiles(tester), contains('hero.jpg'));
    });

    testWidgets('an id the source no longer has shows a missing asset that '
        'can still be cleared', (tester) async {
      String? cleared = 'unset';
      await tester.pumpWidget(
        _host(
          AssetSourceScope(
            source: _Source({}),
            child: AssetBody(value: '7', onChanged: (v) => cleared = v),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Asset not found'), findsOneWidget);
      expect(find.text('Loading…'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Remove Asset not found'));
      expect(cleared, isNull);
    });

    testWidgets('a failed resolve offers a retry', (tester) async {
      final source = _Source({'2': _hero}, failing: {'2'});
      await tester.pumpWidget(
        _host(
          AssetSourceScope(
            source: source,
            child: AssetBody(value: '2', onChanged: (_) {}),
          ),
        ),
      );
      await tester.pump();
      expect(_tiles(tester), contains('Retry Asset preview'));

      source.failing.remove('2');
      await tester.tap(find.bySemanticsLabel('Retry Asset preview'));
      await tester.pump();
      expect(_tiles(tester), contains('hero.jpg'));
    });

    testWidgets('swapping the scope re-resolves through the new source', (
      tester,
    ) async {
      final first = _Source({'1': _hero});
      final second = _Source({'1': _other});
      Widget build(AssetSource source) => _host(
        AssetSourceScope(
          source: source,
          child: AssetBody(value: '1', onChanged: (_) {}),
        ),
      );
      await tester.pumpWidget(build(first));
      await tester.pump();
      expect(_tiles(tester), contains('hero.jpg'));

      await tester.pumpWidget(build(second));
      await tester.pump();
      expect(second.resolved, ['1']);
      expect(_tiles(tester), contains('other.jpg'));
    });

    testWidgets('a new value re-resolves; a rebuild with the same one does '
        'not', (tester) async {
      final source = _Source({'1': _hero, '2': _other});
      Widget build(String value) => _host(
        AssetSourceScope(
          source: source,
          child: AssetBody(value: value, onChanged: (_) {}),
        ),
      );
      await tester.pumpWidget(build('1'));
      await tester.pump();
      await tester.pumpWidget(build('1'));
      await tester.pump();
      expect(source.resolved, ['1']);

      await tester.pumpWidget(build('2'));
      await tester.pump();
      expect(source.resolved, ['1', '2']);
    });

    testWidgets('a null onChanged is read-only: no remove', (tester) async {
      await tester.pumpWidget(
        _host(
          AssetSourceScope(
            source: _Source({'1': _hero}),
            child: const AssetBody(value: '1'),
          ),
        ),
      );
      await tester.pump();
      expect(_tiles(tester), contains('hero.jpg'));
      expect(find.bySemanticsLabel('Remove hero.jpg'), findsNothing);
    });

    testWidgets('a read-only empty body keeps its box', (tester) async {
      await tester.pumpWidget(
        _host(
          AssetSourceScope(
            source: _Source({}),
            child: const AssetBody(value: null),
          ),
        ),
      );
      expect(find.text('No media'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('No media'),
          matching: find.byType(FieldChrome),
        ),
        findsOneWidget,
      );
    });
  });

  group('ColorBody', () {
    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.byType(FieldTrigger));
      await tester.pumpAndSettle();
    }

    TextField hexField(WidgetTester tester) => tester.widget<TextField>(
      find.descendant(
        of: find.byType(PopoverMenuSurface),
        matching: find.byType(TextField),
      ),
    );

    testWidgets('the hex input shows one "#": the glyph, digits after it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(ColorBody(value: '#5B5BD6', onChanged: (_) {})),
      );
      await open(tester);
      final field = hexField(tester);
      expect(field.controller!.text, '5B5BD6');
      expect(field.decoration!.hintText, isNot(contains('#')));
      expect(
        find.descendant(
          of: find.byType(PopoverMenuSurface),
          matching: find.byIcon(Icons.tag_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a pasted "#" is dropped and the digits uppercased', (
      tester,
    ) async {
      await tester.pumpWidget(_host(ColorBody(onChanged: (_) {})));
      await open(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(PopoverMenuSurface),
          matching: find.byType(TextField),
        ),
        '#0f9d8f',
      );
      await tester.pump();
      expect(hexField(tester).controller!.text, '0F9D8F');
    });

    testWidgets('an invalid hex is refused with a message and a red outline, '
        'until edited', (tester) async {
      final picked = <String>[];
      await tester.pumpWidget(_host(ColorBody(onChanged: picked.add)));
      await open(tester);
      final input = find.descendant(
        of: find.byType(PopoverMenuSurface),
        matching: find.byType(TextField),
      );
      await tester.enterText(input, '12');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(picked, isEmpty);
      expect(find.text('Enter 3 or 6 hex digits'), findsOneWidget);
      final border =
          hexField(tester).decoration!.border! as WidgetStateInputBorder;
      expect(border.resolve(const {}).borderSide.color, _p.danger);

      await tester.enterText(input, '123');
      await tester.pump();
      expect(find.text('Enter 3 or 6 hex digits'), findsNothing);
      await tester.tap(find.text('Set'));
      await tester.pumpAndSettle();
      expect(picked, ['#112233']);
    });

    group('a paste into the hex box', () {
      const desktops = TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      });
      late List<String> picked;
      setUp(() => picked = []);

      EditableTextState box(WidgetTester tester) => tester.state(
        find.descendant(
          of: find.byType(PopoverMenuSurface),
          matching: find.byType(EditableText),
        ),
      );

      /// Opens the picker of a red and clicks in its hex box, which selects
      /// nothing.
      Future<void> click(WidgetTester tester) async {
        await tester.pumpWidget(
          _host(ColorBody(value: '#D24B3E', onChanged: picked.add)),
        );
        await open(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(PopoverMenuSurface),
            matching: find.byType(EditableText),
          ),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        final value = box(tester).textEditingValue;
        expect(value.text, 'D24B3E');
        expect(value.selection.isCollapsed, isTrue);
      }

      void select(WidgetTester tester, int start, int end) =>
          box(tester).userUpdateTextEditingValue(
            box(tester).textEditingValue.copyWith(
              selection: TextSelection(baseOffset: start, extentOffset: end),
            ),
            SelectionChangedCause.keyboard,
          );

      Future<void> paste(WidgetTester tester, String text) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async =>
              call.method == 'Clipboard.getData' ? {'text': text} : null,
        );
        await box(tester).pasteText(SelectionChangedCause.keyboard);
        await tester.pump();
      }

      Future<void> type(WidgetTester tester, String characters) async {
        for (final character in characters.split('')) {
          final TextEditingValue(:text, :selection) = box(tester)
              .textEditingValue;
          tester.testTextInput.updateEditingValue(
            TextEditingValue(
              text: text.replaceRange(
                selection.start,
                selection.end,
                character,
              ),
              selection: TextSelection.collapsed(offset: selection.start + 1),
            ),
          );
          await tester.pump();
        }
      }

      Future<void> enter(WidgetTester tester) async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      for (final (text, color) in [
        ('#5b5bd6', '#5B5BD6'),
        ('5B5BD6', '#5B5BD6'),
        (' #5b5bd6 ', '#5B5BD6'),
        ('#5b5', '#55BB55'),
        ('5b5', '#55BB55'),
        ('#5b5bd680', '#5B5BD6'),
        ('5B5BD6FF', '#5B5BD6'),
        ('#5b58', '#55BB55'),
        ('color: #5b5bd6;', '#5B5BD6'),
        ("'#5b5bd6',", '#5B5BD6'),
        ('1px solid #5b5bd6', '#5B5BD6'),
        ('rgb(91, 91, 214)', '#5B5BD6'),
        ('rgb(91,91,214)', '#5B5BD6'),
        ('RGB(91 91 214)', '#5B5BD6'),
        ('rgba(91, 91, 214, 0.5)', '#5B5BD6'),
        ('rgb(91 91 214 / 50%)', '#5B5BD6'),
        ('background: rgb(0, 9, 255);', '#0009FF'),
      ]) {
        testWidgets('reads "$text", whatever is selected', (tester) async {
          for (final (start, end) in [(6, 6), (0, 0), (0, 6), (2, 4)]) {
            picked.clear();
            await tester.pumpWidget(const SizedBox());
            await click(tester);
            select(tester, start, end);
            await paste(tester, text);
            await enter(tester);
            expect(picked, [color], reason: 'selected $start to $end');
          }
        }, variant: desktops);
      }

      for (final text in [
        'tomato',
        'hsl(240, 60%, 60%)',
        'rgb(300, 91, 214)',
        'rgb(36%, 36%, 84%)',
        'rgb(91, 91)',
        '91 91 214',
        '#5b5bd',
        '#5b5bd6f',
        'a#5b5bd6',
        '#5b5bd6 #ffffff',
        // Two lines: a one-line field takes the break out.
        '#5b5bd6\n#ffffff',
        '#5b5#fff',
        '1234567',
      ]) {
        testWidgets('says it reads no color in "$text", and changes nothing', (
          tester,
        ) async {
          await click(tester);
          select(tester, 0, 6);
          final before = box(tester).textEditingValue;
          await paste(tester, text);
          expect(box(tester).textEditingValue, before);
          expect(find.text('Enter 3 or 6 hex digits'), findsOneWidget);

          await paste(tester, '#5b5bd6');
          expect(find.text('Enter 3 or 6 hex digits'), findsNothing);
          await enter(tester);
          expect(picked, ['#5B5BD6']);
        }, variant: desktops);
      }

      testWidgets('of the color it holds clears the message', (tester) async {
        await click(tester);
        await paste(tester, 'tomato');
        expect(find.text('Enter 3 or 6 hex digits'), findsOneWidget);
        await paste(tester, '#d24b3e');
        expect(find.text('Enter 3 or 6 hex digits'), findsNothing);
      }, variant: desktops);

      testWidgets('of part of a color goes in where it is pasted', (
        tester,
      ) async {
        await click(tester);
        select(tester, 2, 4);
        await paste(tester, '5b');
        expect(
          box(tester).textEditingValue,
          const TextEditingValue(
            text: 'D25B3E',
            selection: TextSelection.collapsed(offset: 4),
          ),
        );
        // There is no room for two more.
        await paste(tester, '5b');
        expect(box(tester).textEditingValue.text, 'D25B3E');
        expect(find.text('Enter 3 or 6 hex digits'), findsOneWidget);
      }, variant: desktops);

      testWidgets('of as many digits as are selected goes in place of them', (
        tester,
      ) async {
        for (final (start, text, shown) in [
          (3, '123', 'D24123'),
          (2, '5bd6', 'D25BD6'),
          // A year is no colour, and its last digit no transparency.
          (0, '2024', '2024'),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await click(tester);
          select(tester, start, 6);
          await paste(tester, text);
          expect(box(tester).textEditingValue.text, shown);
          await enter(tester);
        }
        expect(picked, ['#D24123', '#D25BD6']);
        expect(find.text('Enter 3 or 6 hex digits'), findsOneWidget);
      }, variant: desktops);

      testWidgets('is undone and done again, and so are typed digits', (
        tester,
      ) async {
        // The history takes a new entry every half second.
        Future<TextEditingValue> settled() async {
          await tester.pump(const Duration(seconds: 1));
          return box(tester).textEditingValue;
        }

        Future<void> undo({bool again = false}) async {
          final command = defaultTargetPlatform == TargetPlatform.macOS
              ? LogicalKeyboardKey.metaLeft
              : LogicalKeyboardKey.controlLeft;
          await tester.sendKeyDownEvent(command);
          if (again) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          if (again) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
          await tester.sendKeyUpEvent(command);
          await tester.pump();
        }

        await click(tester);
        await settled();
        select(tester, 0, 6);
        await type(tester, '12ab');
        final typed = await settled();
        expect(typed.text, '12AB');
        await paste(tester, 'rgb(91, 91, 214)');
        final pasted = await settled();
        expect(pasted.text, '5B5BD6');

        await undo();
        expect(await settled(), typed);
        await undo();
        expect((await settled()).text, 'D24B3E');
        await undo(again: true);
        expect(await settled(), typed);
        await undo(again: true);
        expect(await settled(), pasted);
        expect(find.byType(FieldMessage), findsNothing);
      }, variant: desktops);

      testWidgets('leaves typing as it was: digits go in, and another key '
          'changes nothing', (tester) async {
        await click(tester);
        select(tester, 0, 6);
        final before = box(tester).textEditingValue;
        await type(tester, 'z#');
        expect(box(tester).textEditingValue, before);
        await type(tester, 'fa0');
        expect(box(tester).textEditingValue.text, 'FA0');
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(box(tester).textEditingValue.text, 'FA');
        expect(find.byType(FieldMessage), findsNothing);
      }, variant: desktops);
    });

    testWidgets('the popover closes when focus moves on past it', (
      tester,
    ) async {
      await tester.pumpWidget(_host(ColorBody(onChanged: (_) {})));
      final popover = tester.widget<Popover>(find.byType(Popover));
      expect(popover.closeOnFocusOut, isTrue);
    });

    testWidgets('the keyboard opens it onto the selected swatch', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(ColorBody(value: '#D24B3E', onChanged: (_) {})),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus!.context!;
      final swatch = focused.findAncestorWidgetOfExactType<Tappable>();
      expect(swatch?.semanticLabel, '#D24B3E');
    });

    testWidgets('read-only shows the value with no chevron and opens nothing', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const ColorBody(value: '#D24B3E')));
      expect(find.text('#D24B3E'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNothing);
      final text = tester.widget<Text>(find.text('#D24B3E'));
      expect(text.style!.color, _p.foreground);

      await tester.tap(find.byType(FieldTrigger));
      await tester.pumpAndSettle();
      expect(find.byType(PopoverMenuSurface), findsNothing);
    });

    testWidgets('the swatches follow the theme radius — square in Carbon', (
      tester,
    ) async {
      const square = AdminRadii(radiusSmall: 0, radius: 2, radiusLarge: 4);
      await tester.pumpWidget(
        _host(
          ColorBody(value: '#5B5BD6', onChanged: (_) {}),
          radii: square,
        ),
      );
      await open(tester);
      final radii = tester
          .widgetList<Container>(find.byType(Container))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .where((d) => d.color == const Color(0xFF5B5BD6))
          .map((d) => d.borderRadius)
          .toSet();
      expect(radii, {BorderRadius.zero});
    });
  });
}
