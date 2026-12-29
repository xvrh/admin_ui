import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  AdminTokens? tokens,
}) => MaterialApp(
  theme: buildAppTheme(tokens ?? defaultTokens),
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 400, height: 200, child: child),
      ),
    ),
  ),
);

/// [count] lines of a build log, numbered from [from], each with its
/// elapsed time.
List<LogLine> _lines(int count, {int from = 0}) => [
  for (var i = from; i < from + count; i++)
    LogLine('step $i done', prefix: '${i ~/ 10}.${i % 10} s'),
];

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

/// Whether [text] is built and wholly inside the log's box.
bool _inView(WidgetTester tester, String text) {
  final found = find.text(text);
  if (found.evaluate().isEmpty) return false;
  final view = tester.getRect(find.byType(LogView));
  final line = tester.getRect(found);
  return line.top >= view.top && line.bottom <= view.bottom;
}

void _expectAtEnd(WidgetTester tester, String last) {
  final position = _position(tester);
  expect(position.maxScrollExtent, greaterThan(0));
  expect(position.pixels, position.maxScrollExtent);
  expect(_inView(tester, last), isTrue, reason: '"$last" in view');
}

/// Everything written to the clipboard while the test runs.
List<String> _clipboard(WidgetTester tester) {
  final written = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      written.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return written;
}

const _desktop = TargetPlatformVariant({.macOS, .windows});

/// Clicks a log's line that shows [text], as a reader does before the keys.
Future<void> _click(WidgetTester tester, String text) async {
  await tester.tapAt(tester.getCenter(find.text(text)), kind: .mouse);
  // Past a double-click, which the next click would be.
  await tester.pump(kDoubleTapTimeout);
  await tester.pumpAndSettle();
}

/// Drags a mouse over the log's lines that show [from] to [to], whole.
Future<void> _drag(WidgetTester tester, String from, String to) async {
  final mouse = await tester.startGesture(
    tester.getTopLeft(find.text(from)) + const Offset(1, 4),
    kind: .mouse,
  );
  await mouse.moveBy(const Offset(40, 0));
  await mouse.moveTo(tester.getRect(find.text(to)).bottomRight);
  await mouse.up();
  await tester.pumpAndSettle();
}

/// Presses [key] with Ctrl, or ⌘ on macOS.
Future<void> _shortcut(WidgetTester tester, LogicalKeyboardKey key) async {
  final modifier =
      defaultTargetPlatform == .macOS || defaultTargetPlatform == .iOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(modifier);
  await tester.pumpAndSettle();
}

Future<void> _withShift(
  WidgetTester tester,
  Future<void> Function() press,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await press();
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, double pixels) async {
  _position(tester).jumpTo(pixels);
  await tester.pumpAndSettle();
}

/// How much of a text is drawn as selected.
enum _Drawn { all, part, none }

/// The texts of the log that are built, each with how much of it is drawn as
/// selected.
Map<String, _Drawn> _shown(WidgetTester tester) => {
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.descendant(of: find.byType(LogView), matching: find.byType(RichText)),
  ))
    text.text.toPlainText(): _drawn(text),
};

_Drawn _drawn(RenderParagraph text) {
  // The list gives each line a boundary of its own.
  var line = text.parent!;
  while (line is! RenderRepaintBoundary) {
    line = line.parent!;
  }
  final canvas = TestRecordingCanvas();
  const at = Offset(8, 16);
  line.paint(TestRecordingPaintingContext(canvas), at);
  final highlights = [
    for (final RecordedInvocation(:invocation) in canvas.invocations)
      if (invocation.memberName == #drawRect)
        if (invocation.positionalArguments
            case [final Rect rect, Paint(:final color)]
            when color.toARGB32() == text.selectionColor!.toARGB32())
          rect,
  ];

  final toLine = text.getTransformTo(line);
  final words = text.text.toPlainText();
  final boxes = [
    for (final box in text.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: words.length),
    ))
      MatrixUtils.transformRect(toLine, box.toRect()).shift(at),
  ];
  // Drawn twice, a box would be darker than the rest.
  if (boxes.every((box) => highlights.where((it) => it == box).length == 1)) {
    return .all;
  }
  final any = boxes.any(
    (box) => highlights.any((rect) => rect.deflate(0.01).overlaps(box)),
  );
  return any ? .part : .none;
}

/// [lines] as they are copied.
String _asText(List<LogLine> lines) => [
  for (final line in lines)
    [?line.prefix, if (line.text.isNotEmpty) line.text].join('\t'),
].join('\n');

void main() {
  testWidgets('a long log opens on its last line', (tester) async {
    await tester.pumpWidget(_host(LogView(lines: _lines(2000))));

    _expectAtEnd(tester, 'step 1999 done');
    expect(find.text('step 0 done'), findsNothing);
    // Only the lines around the end are built.
    expect(find.byType(Text).evaluate().length, lessThan(100));
  });

  testWidgets('it follows lines that arrive while the reader is at the end, '
      'a burst of them in one frame too', (tester) async {
    final lines = _lines(100);
    await tester.pumpWidget(_host(LogView(lines: lines)));

    lines.add(const LogLine('step 100 done'));
    await tester.pumpWidget(_host(LogView(lines: lines)));
    _expectAtEnd(tester, 'step 100 done');

    // Lines that wrap are taller than the rest: the end still lands.
    const long =
        'Uploading build/web/assets/fonts/MaterialIcons-Regular.otf to the '
        'release bucket, 1.6 MB, attempt 1 of 3';
    final burst = [
      ...lines,
      for (var i = 0; i < 500; i++) LogLine(i.isEven ? long : 'chunk $i'),
      const LogLine('deployed'),
    ];
    await tester.pumpWidget(_host(LogView(lines: burst)));
    _expectAtEnd(tester, 'deployed');
  });

  testWidgets('a reader up the log stays there while lines arrive, and is '
      'followed again once back at the end', (tester) async {
    var lines = _lines(200);
    await tester.pumpWidget(_host(LogView(lines: lines)));

    await tester.drag(find.byType(LogView), const Offset(0, 300));
    await tester.pumpAndSettle();
    final reading = _position(tester).pixels;
    expect(reading, lessThan(_position(tester).maxScrollExtent));
    const anchor = 'step 185 done';
    expect(_inView(tester, anchor), isTrue);
    final top = tester.getRect(find.text(anchor)).top;

    lines = [...lines, ..._lines(50, from: 200)];
    await tester.pumpWidget(_host(LogView(lines: lines)));
    expect(_position(tester).pixels, reading);
    expect(tester.getRect(find.text(anchor)).top, top);
    expect(find.text('step 249 done'), findsNothing);

    await tester.drag(find.byType(LogView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    _expectAtEnd(tester, 'step 249 done');

    lines = [...lines, const LogLine('deployed')];
    await tester.pumpWidget(_host(LogView(lines: lines)));
    _expectAtEnd(tester, 'deployed');
  });

  testWidgets('it stays on the end through a new theme and a new width', (
    tester,
  ) async {
    // A new theme replaces the list's scroll position, and new type metrics
    // and a narrower box move every line below.
    final lines = [
      for (var i = 0; i < 300; i++)
        LogLine(
          i.isEven ? 'step $i done' : 'step $i wrote ${'x' * (i % 60)} bytes',
          prefix: '$i s',
        ),
    ];
    await tester.pumpWidget(_host(LogView(lines: lines)));
    final before = _position(tester);
    _expectAtEnd(tester, 'step 299 wrote ${'x' * 59} bytes');

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(carbonTheme.tokens),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              height: 200,
              child: LogView(lines: lines),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_position(tester), isNot(same(before)));
    _expectAtEnd(tester, 'step 299 wrote ${'x' * 59} bytes');
  });

  testWidgets('without follow it opens on the first line and never moves', (
    tester,
  ) async {
    var lines = _lines(200);
    await tester.pumpWidget(_host(LogView(lines: lines, follow: false)));
    expect(_position(tester).pixels, 0);
    expect(_inView(tester, 'step 0 done'), isTrue);

    lines = [...lines, ..._lines(20, from: 200)];
    await tester.pumpWidget(_host(LogView(lines: lines, follow: false)));
    expect(_position(tester).pixels, 0);

    // Not even from the end.
    await tester.drag(find.byType(LogView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    final end = _position(tester).pixels;
    expect(end, _position(tester).maxScrollExtent);
    lines = [...lines, const LogLine('deployed')];
    await tester.pumpWidget(_host(LogView(lines: lines, follow: false)));
    expect(_position(tester).pixels, end);
    expect(_position(tester).maxScrollExtent, greaterThan(end));
    expect(_inView(tester, 'deployed'), isFalse);
  });

  testWidgets('a log with no lines says so', (tester) async {
    await tester.pumpWidget(_host(const LogView(lines: [])));
    expect(find.text('No output yet'), findsOneWidget);

    await tester.pumpWidget(
      _host(const LogView(lines: [], emptyText: 'Waiting for a runner')),
    );
    expect(find.text('Waiting for a runner'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
  });

  testWidgets('a danger line takes the danger text colour, a warning the '
      'warning one, and the rest stay plain', (tester) async {
    await tester.pumpWidget(
      _host(
        const LogView(
          lines: [
            LogLine('Resolving dependencies', prefix: '0.4 s'),
            LogLine('Cache miss', severity: Severity.info),
            LogLine('3 packages are deprecated', severity: Severity.warning),
            LogLine('Build failed', severity: Severity.danger),
          ],
        ),
      ),
    );
    final palette = defaultTokens.palette;
    Color? colorOf(String text) {
      final found = find.text(text);
      final style = tester.widget<Text>(found).style;
      return DefaultTextStyle.of(tester.element(found)).style
          .merge(style)
          .color;
    }

    expect(colorOf('Build failed'), palette.dangerText);
    expect(colorOf('3 packages are deprecated'), palette.warningText);
    expect(colorOf('Cache miss'), palette.foreground);
    expect(colorOf('Resolving dependencies'), palette.foreground);
    expect(colorOf('0.4 s'), palette.foregroundMuted);
  });

  testWidgets('a copy across lines keeps one line per line', (tester) async {
    final clipboard = _clipboard(tester);
    await tester.pumpWidget(
      _host(
        const LogView(
          lines: [
            LogLine('Compiling', prefix: '0.1 s'),
            LogLine(''),
            LogLine('Done', prefix: '12.4 s'),
          ],
        ),
      ),
    );

    // The selection takes in the lines in the frames after they are built.
    await tester.pumpAndSettle();
    final line = tester.element(find.text('Compiling'));
    Actions.invoke(
      line,
      const SelectAllTextIntent(SelectionChangedCause.keyboard),
    );
    Actions.invoke(line, CopySelectionTextIntent.copy);
    await tester.pump();

    expect(clipboard, ['0.1 s\tCompiling\n\n12.4 s\tDone']);
  });

  testWidgets('right to left the prefix column leads on the right, and a '
      'line keeps the direction it was written in', (tester) async {
    await tester.pumpWidget(
      _host(
        const LogView(
          lines: [
            LogLine('npm ci --omit=dev', prefix: '1.2 s'),
            LogLine('تم النشر', prefix: '9.8 s'),
          ],
        ),
        direction: TextDirection.rtl,
      ),
    );

    final prefix = tester.getRect(find.text('1.2 s'));
    final command = tester.getRect(find.text('npm ci --omit=dev'));
    expect(prefix.left, greaterThan(command.right));
    expect(
      tester.widget<Text>(find.text('npm ci --omit=dev')).textDirection,
      TextDirection.ltr,
    );
    expect(
      tester.widget<Text>(find.text('تم النشر')).textDirection,
      TextDirection.rtl,
    );
  });

  group('select-all', () {
    late List<String> clipboard;

    /// Pumps a log of [lines] on a page whose text is selectable too.
    Future<void> pump(
      WidgetTester tester,
      List<LogLine> lines, {
      bool follow = true,
      TextDirection direction = .ltr,
    }) async {
      tester.binding.handleAppLifecycleStateChanged(.resumed);
      clipboard = _clipboard(tester);
      await tester.pumpWidget(
        _host(
          AdminScope(
            child: LogView(lines: lines, follow: follow),
          ),
          direction: direction,
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<String?> copy(WidgetTester tester) async {
      clipboard.clear();
      await _shortcut(tester, .keyC);
      return clipboard.singleOrNull;
    }

    for (final direction in TextDirection.values) {
      testWidgets('takes every line of a long log, ${direction.name}', (
        tester,
      ) async {
        final lines = _lines(1000)
          ..[3] = const LogLine('')
          ..[500] = const LogLine('', prefix: '50.0 s')
          ..[501] = const LogLine('no prefix')
          ..[502] = const LogLine('no prefix either', prefix: '');
        await pump(tester, lines, direction: direction);
        await _click(tester, 'step 999 done');
        await _shortcut(tester, .keyA);

        final copied = (await copy(tester))!.split('\n');
        expect(copied, hasLength(1000));
        expect(copied.sublist(498, 504), [
          '49.8 s\tstep 498 done',
          '49.9 s\tstep 499 done',
          '50.0 s',
          'no prefix',
          'no prefix either',
          '50.3 s\tstep 503 done',
        ]);
        expect(copied[3], '');
        expect(copied.last, '99.9 s\tstep 999 done');
      }, variant: _desktop);
    }

    /// A line as the last frame painted it.
    Future<List<int>?> pixels(WidgetTester tester, String text) {
      final line = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.text(text),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      return tester.runAsync(() async {
        final image = await line.toImage();
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!.buffer.asUint8List();
      });
    }

    testWidgets('and the click that lets go of it are on the screen a frame '
        'later', (tester) async {
      await pump(tester, _lines(5));
      await _click(tester, 'step 4 done');
      final before = await pixels(tester, 'step 2 done');
      await _shortcut(tester, .keyA);
      expect(await pixels(tester, 'step 2 done'), isNot(before));
      await _click(tester, 'step 4 done');
      expect(await pixels(tester, 'step 2 done'), before);
    }, variant: _desktop);

    testWidgets('takes the colour of a new accent', (tester) async {
      await pump(tester, _lines(5));
      await _click(tester, 'step 4 done');
      await _shortcut(tester, .keyA);
      final before = await pixels(tester, 'step 2 done');
      await tester.pumpWidget(
        _host(
          AdminScope(child: LogView(lines: _lines(5))),
          tokens: defaultTokens.branded(const Color(0xFFB91C1C)),
        ),
      );
      await tester.pumpAndSettle();
      final after = await pixels(tester, 'step 2 done');
      expect(after, isNot(before));

      // What it is when all is selected under that accent.
      await _click(tester, 'step 4 done');
      await _shortcut(tester, .keyA);
      expect(await pixels(tester, 'step 2 done'), after);
    }, variant: _desktop);

    testWidgets('takes them after a click on a line now out of view', (
      tester,
    ) async {
      final lines = _lines(1000);
      await pump(tester, lines, follow: false);
      await _click(tester, 'step 3 done');
      await _scrollTo(tester, 5000);
      await _shortcut(tester, .keyA);
      expect(_shown(tester).values, everyElement(_Drawn.all));
      expect(await copy(tester), _asText(lines));

      // Again, over a few lines selected with the mouse, in view and not.
      for (final pixels in [0.0, 5000.0]) {
        await _scrollTo(tester, 0);
        await _drag(tester, 'step 3 done', 'step 5 done');
        await _scrollTo(tester, pixels);
        await _shortcut(tester, .keyA);
        expect(_shown(tester).values, everyElement(_Drawn.all));
        expect(await copy(tester), _asText(lines));
      }
    }, variant: _desktop);

    testWidgets('shows on the lines scrolled to, and a right-click on one '
        'copies the whole log', (tester) async {
      final lines = _lines(1000);
      await pump(tester, lines);
      await _click(tester, 'step 999 done');
      await _shortcut(tester, .keyA);
      _position(tester).jumpTo(5000);
      // The lines come in with their selection, not a frame after it.
      await tester.pump();
      expect(_shown(tester), isNot(contains('step 999 done')));
      expect(_shown(tester).values, everyElement(_Drawn.all));

      final line = _shown(tester).keys
          .where((text) => text.startsWith('step') && _inView(tester, text));
      await tester.tapAt(
        tester.getCenter(find.text(line.first)),
        kind: .mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(_shown(tester).values, everyElement(_Drawn.all));
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard.single, _asText(lines));
    }, variant: _desktop);

    testWidgets('takes the lines that arrive after it, and lets go of those '
        'the app drops', (tester) async {
      final lines = _lines(200);
      await pump(tester, lines);
      await _click(tester, 'step 199 done');
      await _shortcut(tester, .keyA);

      lines.addAll(_lines(50, from: 200));
      await pump(tester, lines);
      expect(_shown(tester), contains('step 249 done'));
      expect(_shown(tester).values, everyElement(_Drawn.all));
      expect(await copy(tester), _asText(_lines(250)));

      lines.removeRange(0, 100);
      await pump(tester, lines);
      expect(_shown(tester).values, everyElement(_Drawn.all));
      expect(await copy(tester), _asText(_lines(150, from: 100)));
    }, variant: _desktop);

    testWidgets('shows on the whole of a line whose words change', (
      tester,
    ) async {
      // A log that keeps its last 100 lines, of several lengths: each line in
      // view takes the words of the next as one arrives.
      List<LogLine> lines(int from) => [
        for (var i = from; i < from + 100; i++)
          LogLine('chunk $i${' sent' * (i * 7 % 9)}', prefix: '$i s'),
      ];
      await pump(tester, lines(0));
      await _click(tester, lines(0).last.text);
      await _shortcut(tester, .keyA);
      for (var from = 1; from < 4; from++) {
        await tester.pumpWidget(
          _host(AdminScope(child: LogView(lines: lines(from)))),
        );
        expect(_shown(tester), contains(lines(from).last.text));
        expect(_shown(tester).values, everyElement(_Drawn.all));
      }
      expect(await copy(tester), _asText(lines(3)));
    }, variant: _desktop);

    testWidgets('is still there for a right-click once the log grew', (
      tester,
    ) async {
      // In lines, then in height: on the words, then where the log ended lower
      // before.
      await pump(tester, _lines(5));
      await _click(tester, 'step 4 done');
      await _shortcut(tester, .keyA);
      Future<void> rightClick(String text) async {
        clipboard.clear();
        await tester.tapAt(
          tester.getTopLeft(find.text(text)) + const Offset(6, 8),
          kind: .mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
      }

      await rightClick('step 2 done');
      await pump(tester, _lines(6));
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard.single, _asText(_lines(6)));

      Future<void> resize(double height) async {
        await tester.pumpWidget(
          _host(
            AdminScope(
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  height: height,
                  child: LogView(lines: _lines(6)),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await resize(60);
      await _click(tester, 'step 5 done');
      await _shortcut(tester, .keyA);
      await resize(200);
      await rightClick('step 5 done');
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard.single, _asText(_lines(6)));
    }, variant: _desktop);

    testWidgets('leaves the lines out of view to the list', (tester) async {
      await pump(tester, _lines(2000), follow: false);
      int built() => find
          .descendant(
            of: find.byType(LogView),
            matching: find.byType(RichText, skipOffstage: false),
            skipOffstage: false,
          )
          .evaluate()
          .length;
      await _scrollTo(tester, 400);
      final before = built();
      await _click(tester, _shown(tester).keys.elementAt(9));
      await _shortcut(tester, .keyA);
      for (var i = 0; i < 40; i++) {
        _position(tester).jumpTo(_position(tester).pixels + 200);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(built(), lessThan(before + 10));
    }, variant: _desktop);

    testWidgets('goes at a click, from the lines out of view too', (
      tester,
    ) async {
      await pump(tester, _lines(1000));
      await _click(tester, 'step 999 done');
      await _shortcut(tester, .keyA);
      await _scrollTo(tester, _position(tester).pixels - 300);
      final line = _shown(tester).keys.firstWhere(
        (text) => text.startsWith('step') && _inView(tester, text),
      );
      await _click(tester, line);
      expect(_shown(tester).values, everyElement(_Drawn.none));
      await _scrollTo(tester, _position(tester).maxScrollExtent);
      expect(_shown(tester).values, everyElement(_Drawn.none));

      // And a drag after it selects what it passes, no more.
      await _drag(tester, 'step 995 done', 'step 996 done');
      expect(await copy(tester), startsWith('step 995 done\n'));
      expect(await copy(tester), isNot(contains('step 997')));
    }, variant: _desktop);

    testWidgets('stays whole at Shift and a click or an arrow, where lines '
        'are out of view', (tester) async {
      final lines = _lines(200);
      await pump(tester, lines);
      // Every line has been built by now, if not at once.
      for (var i = 0; i < 200; i += 5) {
        await _scrollTo(tester, i / 200 * _position(tester).maxScrollExtent);
      }
      await _scrollTo(tester, _position(tester).maxScrollExtent);
      await _click(tester, 'step 199 done');
      await _shortcut(tester, .keyA);
      await _withShift(tester, () => _click(tester, 'step 195 done'));
      expect(_shown(tester).values, everyElement(_Drawn.all));
      expect(await copy(tester), _asText(lines));
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowLeft,
      ]) {
        await _withShift(tester, () => tester.sendKeyEvent(key));
        expect(_shown(tester).values, everyElement(_Drawn.all));
        expect(await copy(tester), _asText(lines));
      }
    }, variant: _desktop);

    testWidgets('gives way to Shift and a click or an arrow in a short log', (
      tester,
    ) async {
      await pump(tester, _lines(5));
      await _click(tester, 'step 4 done');
      await _shortcut(tester, .keyA);
      // The first arrow says which edge moves.
      await _withShift(tester, () async {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      });
      expect(await copy(tester), endsWith('\n0.4 s\tstep 4 don'));

      final line = tester.getRect(find.text('step 2 done'));
      await _withShift(
        tester,
        () => tester.tapAt(line.centerRight - const Offset(1, 0), kind: .mouse),
      );
      await tester.pumpAndSettle(kDoubleTapTimeout);
      final copied = (await copy(tester))!;
      expect(copied, startsWith('0.0 s\tstep 0 done\n'));
      expect(copied, isNot(contains('step 3')));
    }, variant: _desktop);

    testWidgets('gives way to Shift in a log rewritten as it was selected', (
      tester,
    ) async {
      await pump(tester, _lines(200));
      await _click(tester, 'step 199 done');
      // None of the lines built before is built now, and select-all comes
      // before the next frame.
      await tester.pumpWidget(
        _host(AdminScope(child: LogView(lines: _lines(3)))),
      );
      await _shortcut(tester, .keyA);
      await _withShift(
        tester,
        () => tester.sendKeyEvent(LogicalKeyboardKey.arrowRight),
      );
      expect(await copy(tester), _asText(_lines(3)));
    }, variant: _desktop);

    testWidgets('goes with the lines of a log that is emptied', (tester) async {
      await pump(tester, _lines(200));
      await _click(tester, 'step 199 done');
      await _shortcut(tester, .keyA);
      await pump(tester, const []);
      await pump(tester, _lines(200));
      expect(_shown(tester), contains('step 199 done'));
      expect(_shown(tester).values, everyElement(_Drawn.none));
      expect(await copy(tester), isNull);
    }, variant: _desktop);

    testWidgets('and a drag leave nothing selected in the lines of the next '
        'run', (tester) async {
      await pump(tester, _lines(200));
      await _drag(tester, 'step 193 done', 'step 196 done');
      expect(await copy(tester), startsWith('step 193 done\n'));
      await pump(tester, const []);
      await pump(tester, _lines(200, from: 200));
      expect(_shown(tester).values, everyElement(_Drawn.none));
      expect(await copy(tester), isNull);
    }, variant: _desktop);

    testWidgets(
      'goes as a dialog opens in the frame of a last burst of lines',
      (tester) async {
        await pump(tester, _lines(200));
        await _click(tester, 'step 199 done');
        await _shortcut(tester, .keyA);

        final page = tester.element(find.byType(LogView));
        showDialog<void>(
          context: page,
          builder: (_) => const Text('Deployed'),
        ).ignore();
        // Enough of them that none of the lines built before is built now.
        await pump(tester, _lines(300));
        expect(_shown(tester).values, everyElement(_Drawn.none));

        Navigator.of(page).pop();
        await tester.pumpAndSettle();
        expect(await copy(tester), isNull);
      },
      variant: _desktop,
    );

    testWidgets('takes a log clicked in the frame after a burst of lines', (
      tester,
    ) async {
      await pump(tester, _lines(200));
      await tester.pumpWidget(
        _host(AdminScope(child: LogView(lines: _lines(300)))),
      );
      await _click(tester, 'step 299 done');
      await _shortcut(tester, .keyA);
      expect(await copy(tester), _asText(_lines(300)));
    }, variant: _desktop);

    testWidgets('on a phone goes at a tap, and at a drag of a mouse', (
      tester,
    ) async {
      await pump(tester, _lines(1000));
      await _click(tester, 'step 999 done');
      await _shortcut(tester, .keyA);
      expect(_shown(tester).values, everyElement(_Drawn.all));
      await _drag(tester, 'step 995 done', 'step 996 done');
      final copied = await copy(tester);
      expect(copied, startsWith('step 995 done\n'));
      expect(copied, isNot(contains('step 997')));

      // On iOS a tap on what is selected opens its menu.
      if (defaultTargetPlatform == .iOS) return;
      await _shortcut(tester, .keyA);
      expect(_shown(tester).values, everyElement(_Drawn.all));
      await tester.tap(find.text('step 995 done'));
      await tester.pumpAndSettle(kDoubleTapTimeout);
      expect(_shown(tester).values, everyElement(_Drawn.none));
    }, variant: const TargetPlatformVariant({.android, .iOS}));

    testWidgets('of the menu a long press opens takes every line', (
      tester,
    ) async {
      final lines = _lines(1000);
      await pump(tester, lines);
      await tester.longPress(find.text('step 995 done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      expect(_shown(tester).values, everyElement(_Drawn.all));
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(clipboard.single, _asText(lines));
    }, variant: TargetPlatformVariant.only(.android));
  });
}
