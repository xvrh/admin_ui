import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// An inbox's rows as the theme sets them: what an unread row is filled with,
// and the time at the row's end.

/// A light blue tint of the theme's own, as a design gives one.
const _tint = Color(0xFFEAF2FD);

const _end = NotificationTimestampPlacement.end;

AdminTokens _themed({
  AdminTokens? base,
  Color? fill,
  NotificationTimestampPlacement placement =
      NotificationTimestampPlacement.below,
}) => (base ?? defaultTokens).copyWith(
  notifications: AdminNotificationStyle(
    unreadFill: fill,
    timestampPlacement: placement,
  ),
);

Future<void> _pump(
  WidgetTester tester,
  AdminTokens tokens,
  List<NotificationItem> items, {
  double width = 480,
  TextDirection direction = TextDirection.ltr,
  bool loading = false,
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(tokens),
    themeAnimationDuration: Duration.zero,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Directionality(
      textDirection: direction,
      child: Scaffold(
        body: Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: width,
            child: NotificationInbox(
              items: items,
              showHeader: false,
              shrinkWrap: true,
              loading: loading,
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The row holding [title].
Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(Tappable)).first;

/// What the row holding [title] is filled with.
Color? _fill(WidgetTester tester, String title) {
  final box = tester.widget<DecoratedBox>(
    find
        .ancestor(of: find.text(title), matching: find.byType(DecoratedBox))
        .first,
  );
  return (box.decoration as BoxDecoration).color;
}

Rect _rect(WidgetTester tester, String text) => tester.getRect(find.text(text));

Color _ink(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!.color!;

/// What [text] is painted in, whatever style it inherits.
Color _painted(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style!.color!;

/// The baseline of [text]'s first line, from the top of the screen.
double _baseline(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    strutStyle: paragraph.strutStyle,
    textHeightBehavior: paragraph.textHeightBehavior,
  )..layout();
  final baseline = painter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  painter.dispose();
  return paragraph.localToGlobal(Offset.zero).dy + baseline;
}

/// The unread dot of the row holding [title].
Finder _dot(String title) => find.descendant(
  of: _row(title),
  matching: find.byWidgetPredicate(
    (w) =>
        w is Container &&
        w.constraints == BoxConstraints.tight(const Size(8, 8)),
  ),
);

Color _dotColor(WidgetTester tester, String title) =>
    (tester.widget<Container>(_dot(title)).decoration! as BoxDecoration).color!;

double _opacityOver(WidgetTester tester, Finder finder) => tester
    .widget<Opacity>(
      find.ancestor(of: finder, matching: find.byType(Opacity)).first,
    )
    .opacity;

const _rows = [
  NotificationItem(
    title: 'Mentioned you',
    body: 'Can you check the copy?',
    timestamp: '5 min ago',
    unread: true,
  ),
  NotificationItem(title: 'Digest ready', timestamp: 'Monday'),
];

void main() {
  testWidgets('a theme that sets neither draws the rows as before', (
    tester,
  ) async {
    final colors = defaultTokens.palette;
    await _pump(tester, defaultTokens, _rows);
    expect(tester.takeException(), isNull);

    expect(_fill(tester, 'Mentioned you'), colors.primaryFaint);
    expect(_fill(tester, 'Digest ready'), isNull);
    expect(_ink(tester, 'Mentioned you'), colors.foreground);
    expect(
      _ink(tester, 'Can you check the copy?'),
      colors.foregroundMutedOnTint,
    );
    expect(_ink(tester, '5 min ago'), colors.foregroundMutedOnTint);
    expect(
      tester.widget<Text>(find.text('5 min ago')).style!.fontFeatures,
      defaultTokens.typography.micro.fontFeatures,
    );
    expect(
      _dotColor(tester, 'Mentioned you'),
      colors.readableOn(
        colors.primary,
        surfaces: [colors.primaryFaint, colors.listHighlight, colors.surface],
        minContrast: 3,
      ),
    );

    // The time under the body, at the text's start; a read row with no menu
    // keeps no slot at its end.
    final pinned = {
      'Mentioned you': const Rect.fromLTRB(12, 12, 181, 32),
      'Can you check the copy?': const Rect.fromLTRB(12, 34, 288, 50),
      '5 min ago': const Rect.fromLTRB(12, 54, 112.8, 68),
      'Monday': const Rect.fromLTRB(12, 116, 79.2, 130),
    };
    for (final MapEntry(key: text, value: rect) in pinned.entries) {
      expect(
        _rect(tester, text),
        rectMoreOrLessEquals(rect, epsilon: 0.01),
        reason: text,
      );
    }
    expect(
      tester.getRect(_dot('Mentioned you')),
      const Rect.fromLTRB(460, 18, 468, 26),
    );
    expect(
      tester.getRect(_row('Mentioned you')),
      const Rect.fromLTRB(0, 0, 480, 80),
    );
    expect(
      tester.getRect(_row('Digest ready')),
      const Rect.fromLTRB(0, 80, 480, 144),
    );
  });

  testWidgets("an unread row is filled with the theme's colour, in an inbox "
      'and in a NotificationCenter, and hovered as before', (tester) async {
    final tokens = _themed(fill: _tint);
    await _pump(tester, tokens, _rows);
    expect(_fill(tester, 'Mentioned you'), _tint);
    expect(_fill(tester, 'Digest ready'), isNull);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(_row('Mentioned you')));
    await tester.pump();
    expect(_fill(tester, 'Mentioned you'), tokens.palette.listHighlight);
    await mouse.removePointer();

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(tokens),
        themeAnimationDuration: Duration.zero,
        home: const Scaffold(
          body: Center(child: NotificationCenter(items: _rows)),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.notifications_none_rounded));
    await tester.pumpAndSettle();
    expect(_fill(tester, 'Mentioned you'), _tint);
    expect(_fill(tester, 'Digest ready'), isNull);
  });

  testWidgets("at the end, the time sits on the title's first line, before "
      'the dot, muted caption text in tabular figures, and the times line '
      'up', (tester) async {
    final tokens = _themed(placement: _end);
    final colors = tokens.palette;
    await _pump(tester, tokens, _rows);
    expect(tester.takeException(), isNull);

    final row = tester.getRect(_row('Mentioned you'));
    final title = _rect(tester, 'Mentioned you');
    final body = _rect(tester, 'Can you check the copy?');
    final time = _rect(tester, '5 min ago');
    final dot = tester.getRect(_dot('Mentioned you'));
    expect(time.left, greaterThanOrEqualTo(title.right + AdminSpacing.md));
    expect(time.left, greaterThanOrEqualTo(body.right + AdminSpacing.md));
    expect(
      _baseline(tester, '5 min ago'),
      moreOrLessEquals(_baseline(tester, 'Mentioned you')),
    );
    expect(time.bottom, lessThanOrEqualTo(body.top));
    expect(dot.right, row.right - AdminSpacing.lg);
    expect(time.right, dot.left - AdminSpacing.md);

    // A read row keeps the dot's slot: its time ends where the unread one's
    // does.
    expect(_rect(tester, 'Monday').right, time.right);
    expect(
      _baseline(tester, 'Monday'),
      moreOrLessEquals(_baseline(tester, 'Digest ready')),
    );

    final style = tester.widget<Text>(find.text('5 min ago')).style!;
    expect(style.color, colors.foregroundMutedOnTint);
    final caption = tokens.typography.caption;
    expect(
      (style.fontSize, style.fontWeight, style.height),
      (caption.fontSize, caption.fontWeight, caption.height),
    );
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    // Only the time moved: the body keeps its line under the title.
    expect(body.left, title.left);
    expect(body.top, greaterThan(title.bottom));
  });

  testWidgets('at the end in a right-to-left inbox, the time is on the left, '
      'after the dot', (tester) async {
    await _pump(
      tester,
      _themed(placement: _end),
      _rows,
      direction: TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);

    final row = tester.getRect(_row('Mentioned you'));
    final title = _rect(tester, 'Mentioned you');
    final body = _rect(tester, 'Can you check the copy?');
    final time = _rect(tester, '5 min ago');
    final dot = tester.getRect(_dot('Mentioned you'));
    expect(title.right, row.right - AdminSpacing.lg);
    expect(time.right, lessThanOrEqualTo(title.left - AdminSpacing.md));
    expect(time.right, lessThanOrEqualTo(body.left - AdminSpacing.md));
    expect(dot.left, row.left + AdminSpacing.lg);
    expect(time.left, dot.right + AdminSpacing.md);
    expect(
      _baseline(tester, '5 min ago'),
      moreOrLessEquals(_baseline(tester, 'Mentioned you')),
    );
    expect(_rect(tester, 'Monday').left, time.left);
  });

  testWidgets('a long title wraps beside the time at the end, never under '
      'or over it', (tester) async {
    const long =
        'Ana Ruiz mentioned you in the launch checklist for the spring '
        'release';
    await _pump(tester, _themed(placement: _end), const [
      NotificationItem(
        title: long,
        body: 'Can you check the copy before Friday?',
        timestamp: '12:45',
        unread: true,
      ),
    ], width: 320);
    expect(tester.takeException(), isNull);

    final line = tester
        .renderObject<RenderParagraph>(find.text(long))
        .getFullHeightForCaret(const TextPosition(offset: 0));
    final title = _rect(tester, long);
    final body = _rect(tester, 'Can you check the copy before Friday?');
    final time = _rect(tester, '12:45');
    expect(title.height, greaterThanOrEqualTo(2 * line), reason: 'it wraps');
    expect(time.left, greaterThanOrEqualTo(title.right + AdminSpacing.md));
    expect(time.left, greaterThanOrEqualTo(body.right + AdminSpacing.md));
    expect(
      _baseline(tester, '12:45'),
      moreOrLessEquals(_baseline(tester, long)),
      reason: "on the title's first line",
    );
    expect(time.bottom, lessThanOrEqualTo(title.top + line));
  });

  testWidgets('with the time at the end, the row menu still takes the '
      "dot's place under the pointer, and the time stays", (tester) async {
    final more = find.byIcon(Icons.more_horiz_rounded);
    await _pump(tester, _themed(placement: _end), [
      NotificationItem(
        title: 'Mentioned you',
        timestamp: '5 min ago',
        unread: true,
        onReadChanged: (_) {},
      ),
      NotificationItem(
        title: 'Digest ready',
        timestamp: 'Monday',
        onDismiss: () {},
      ),
    ]);
    final atRest = _rect(tester, '5 min ago');
    expect(_opacityOver(tester, _dot('Mentioned you')), 1);
    expect(_opacityOver(tester, more.first), 0);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(_row('Mentioned you')));
    await tester.pump();
    expect(_opacityOver(tester, _dot('Mentioned you')), 0);
    expect(_opacityOver(tester, more.first), 1);
    expect(_rect(tester, '5 min ago'), atRest);

    final menu = tester.getRect(find.byType(MenuButton).first);
    final row = tester.getRect(_row('Mentioned you'));
    expect(menu.right, row.right - AdminSpacing.lg);
    expect(atRest.right, menu.left - AdminSpacing.md);
    expect(
      menu.center.dy,
      moreOrLessEquals(tester.getRect(_dot('Mentioned you')).center.dy),
    );
    expect(_rect(tester, 'Monday').right, atRest.right);
    await mouse.removePointer();
  });

  testWidgets("loading, a skeleton row's time bar is at its end", (
    tester,
  ) async {
    await _pump(
      tester,
      _themed(placement: _end),
      const [],
      loading: true,
      width: 400,
    );
    expect(tester.takeException(), isNull);
    final bars = [
      for (final element in find.byType(Skeleton).evaluate())
        if (element.renderObject case final RenderBox box)
          box.localToGlobal(Offset.zero) & box.size,
    ];
    // A circle, a title, a body and a time in each of three rows.
    expect(bars, hasLength(12));
    for (var row = 0; row < 3; row++) {
      final [_, title, body, time] = bars.sublist(4 * row, 4 * row + 4);
      expect(
        time.right,
        400 - AdminSpacing.lg - 8 - AdminSpacing.md,
        reason: "where a row's time ends, before the dot's slot",
      );
      expect(time.left, greaterThan(body.right));
      expect(time.center.dy, title.center.dy, reason: "on the title's line");
    }
  });

  testWidgets('a time that would take more than a third of the row goes '
      'under the title and body, before the action, and the title keeps the '
      'row', (tester) async {
    const time = '12 March 2026, 14:32';
    await _pump(
      tester,
      _themed(placement: _end),
      [
        NotificationItem(
          title: 'Mentioned you',
          body: 'Can you check the copy?',
          timestamp: time,
          icon: Icons.alternate_email_rounded,
          unread: true,
          actionLabel: 'Open',
          onAction: () {},
          onDismiss: () {},
        ),
      ],
      width: 320,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);

    final title = _rect(tester, 'Mentioned you');
    final body = _rect(tester, 'Can you check the copy?');
    final at = _rect(tester, time);
    final action = _rect(tester, 'Open');
    final dot = tester.getRect(_dot('Mentioned you'));
    // The title runs to the dot's slot, as it does with no time.
    expect(
      title.right,
      greaterThan(dot.left - AdminSpacing.md - title.height),
      reason: 'not squeezed beside the time',
    );
    expect(at.left, title.left);
    expect(at.top, greaterThanOrEqualTo(body.bottom + AdminSpacing.xs));
    expect(action.top, greaterThan(at.bottom));
  });

  testWidgets('a row with its time at the end reads its words, then its '
      'time, then that it is unread', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _themed(placement: _end), _rows);
    expect(
      find.bySemanticsLabel(
        'Mentioned you\nCan you check the copy?\n5 min ago\nUnread',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets("a fill of the other mode's is refused in debug", (tester) async {
    // The first error is the refusal; what follows is the error widget's.
    final errors = <FlutterErrorDetails>[];
    final reported = FlutterError.onError;
    FlutterError.onError = errors.add;
    await _pump(
      tester,
      _themed(
        base: AdminTokens.from(palette: shadcnDarkPalette),
        fill: _tint,
      ),
      _rows,
    );
    FlutterError.onError = reported;
    expect(
      errors.first.exception,
      isA<AssertionError>().having(
        (e) => '${e.message}',
        'message',
        contains('Give the other mode its own fill'),
      ),
    );
  });

  group('on a fill of the theme\'s own, the text holds 4.5:1, the dot and '
      'the glyph 3:1', () {
    final cases = {
      'Iris Light, a mid blue': (irisPalette, const Color(0xFFB4CDF0)),
      'Iris Light, a translucent blue': (irisPalette, const Color(0x662563EB)),
      'shadcn Dark, a deep blue': (shadcnDarkPalette, const Color(0xFF1E3A5F)),
      'Carbon Light, a strong blue': (carbonPalette, const Color(0xFF8FB3E8)),
    };
    for (final MapEntry(key: name, value: (palette, fill)) in cases.entries) {
      testWidgets(name, (tester) async {
        final ground = Color.alphaBlend(fill, palette.surface);
        if (name.startsWith('Iris Light, a mid')) {
          expect(
            contrastRatio(palette.foregroundMutedOnTint, ground),
            lessThan(4.5),
            reason: "the kit's muted ink alone would not read on it",
          );
        }
        await _pump(
          tester,
          _themed(
            base: AdminTokens.from(palette: palette),
            fill: fill,
            placement: _end,
          ),
          [
            NotificationItem(
              title: 'Build passed',
              body: 'main · #1482',
              timestamp: '1 hour ago',
              icon: Icons.check_circle_outline_rounded,
              color: palette.success,
              unread: true,
              actionLabel: 'View run',
              onAction: () {},
            ),
            const NotificationItem(title: 'Digest ready', body: 'Weekly'),
          ],
        );
        expect(_fill(tester, 'Build passed'), fill);
        // A read row is on the surface, its ink as before.
        expect(_ink(tester, 'Weekly'), palette.foregroundMutedOnTint);
        expect(_ink(tester, 'Digest ready'), palette.foreground);

        Future<void> expectReadable(Color surface, String on) async {
          for (final text in [
            'Build passed',
            'main · #1482',
            '1 hour ago',
            'View run',
          ]) {
            expect(
              contrastRatio(_painted(tester, text), surface),
              greaterThanOrEqualTo(4.5),
              reason: '$text on $on',
            );
          }
          expect(
            _ink(tester, 'Build passed'),
            isNot(_ink(tester, 'main · #1482')),
            reason: 'the title still stands above the body on $on',
          );
          expect(
            contrastRatio(_dotColor(tester, 'Build passed'), surface),
            greaterThanOrEqualTo(3),
            reason: 'the dot on $on',
          );
          final glyph = tester
              .widget<Icon>(find.byIcon(Icons.check_circle_outline_rounded))
              .color!;
          final wash = Color.alphaBlend(
            palette.success.withValues(alpha: 0.12),
            surface,
          );
          expect(
            contrastRatio(glyph, wash),
            greaterThanOrEqualTo(3),
            reason: 'the glyph on $on',
          );
        }

        await expectReadable(ground, 'the fill');
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(
          location: tester.getCenter(_row('Build passed')),
        );
        await tester.pump();
        expect(_fill(tester, 'Build passed'), palette.listHighlight);
        await expectReadable(palette.listHighlight, 'the hovered row');
        await mouse.removePointer();
      });
    }
  });
}
