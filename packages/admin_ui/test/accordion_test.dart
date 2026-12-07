import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(
  Widget child, {
  double width = 500,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  themeAnimationDuration: Duration.zero,
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [child],
          ),
        ),
      ),
    ),
  ),
);

BuildContext _context(WidgetTester tester) =>
    tester.element(find.byType(Accordion));

Rect _accordion(WidgetTester tester) => tester.getRect(find.byType(Accordion));

/// The node the header keyed [header] announces as.
SemanticsNode _header(WidgetTester tester, Key header) => tester.getSemantics(
  find
      .descendant(
        of: find.byKey(header),
        matching: find.byType(GestureDetector),
      )
      .first,
);

Finder _chevron() => find.descendant(
  of: find.byType(AnimatedRotation),
  matching: find.byType(Icon),
);

/// The way the chevron points on screen, its glyph pointing down unturned:
/// (1, 0) to the right, (0, 1) down.
Offset _points(WidgetTester tester) {
  final turn = tester
      .widget<Transform>(
        find
            .descendant(
              of: find.byType(AnimatedRotation),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .storage;
  return Offset(turn[4], turn[5]);
}

Matcher _pointsAlong(Offset direction) => isA<Offset>()
    .having((o) => o.dx, 'dx', moreOrLessEquals(direction.dx, epsilon: 1e-6))
    .having((o) => o.dy, 'dy', moreOrLessEquals(direction.dy, epsilon: 1e-6));

double _turns(WidgetTester tester) =>
    tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns;

RenderParagraph _paragraph(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)),
    );

/// The global rects of [paragraph]'s characters from [start] to [end], one
/// per line they lie on.
List<Rect> _boxes(RenderParagraph paragraph, int start, int end) => [
  for (final box in paragraph.getBoxesForSelection(
    TextSelection(baseOffset: start, extentOffset: end),
  ))
    MatrixUtils.transformRect(paragraph.getTransformTo(null), box.toRect()),
];

const _sections = [
  AccordionSection(title: 'One', child: Text('body one')),
  AccordionSection(title: 'Two', child: Text('body two')),
  AccordionSection(title: 'Three', child: Text('body three')),
];

void main() {
  testWidgets('starts collapsed by default', (tester) async {
    await tester.pumpWidget(_host(const Accordion(sections: _sections)));
    expect(find.text('body one'), findsNothing);
    expect(find.text('body two'), findsNothing);
  });

  testWidgets('opens the initial section and toggles on tap', (tester) async {
    await tester.pumpWidget(
      _host(const Accordion(initiallyOpen: {0}, sections: _sections)),
    );

    expect(find.text('body one'), findsOneWidget);
    expect(find.text('body two'), findsNothing);

    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    // single-open: opening Two closes One.
    expect(find.text('body two'), findsOneWidget);
    expect(find.text('body one'), findsNothing);
  });

  testWidgets('multiple mode keeps sections open together', (tester) async {
    await tester.pumpWidget(
      _host(
        const Accordion(
          multiple: true,
          initiallyOpen: {0},
          sections: _sections,
        ),
      ),
    );

    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('body one'), findsOneWidget);
    expect(find.text('body two'), findsOneWidget);
  });

  testWidgets('a controlled accordion shows the given set and reports taps', (
    tester,
  ) async {
    final asked = <Set<int>>[];
    Widget build(Set<int> open) => _host(
      Accordion(open: open, onOpenChanged: asked.add, sections: _sections),
    );
    await tester.pumpWidget(build(const {1}));
    expect(find.text('body two'), findsOneWidget);

    await tester.tap(find.text('Three'));
    await tester.pumpAndSettle();
    expect(asked, [
      {2},
    ]);
    // Nothing changes until the host applies it.
    expect(find.text('body two'), findsOneWidget);
    expect(find.text('body three'), findsNothing);

    await tester.pumpWidget(build(const {2}));
    await tester.pumpAndSettle();
    expect(find.text('body three'), findsOneWidget);
    expect(find.text('body two'), findsNothing);
  });

  testWidgets('with no options, a section looks as it always has', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    const header = Key('header');
    const body = Key('body');
    await tester.pumpWidget(
      _host(
        const Accordion(
          sections: [
            AccordionSection(
              key: header,
              title: 'One',
              subtitle: 'The first',
              child: SizedBox(key: body, width: 120, height: 40),
            ),
          ],
        ),
      ),
    );
    final panel = _accordion(tester);
    final title = tester.getRect(find.text('One'));
    final chevron = tester.getRect(_chevron());

    final context = _context(tester);
    expect(
      tester.widget<Text>(find.text('One')).style,
      context.type.bodyStrong.copyWith(color: context.colors.foreground),
    );
    expect(title.left, panel.left + AdminSpacing.xl);
    expect(chevron.right, panel.right - AdminSpacing.xl);
    expect(chevron.left, greaterThan(title.right));
    expect(_turns(tester), 0);
    expect(_points(tester), _pointsAlong(const Offset(0, 1)));
    expect(
      _header(tester, header),
      isSemantics(label: 'One\nThe first', isButton: true, isExpanded: false),
    );

    await tester.tap(find.byKey(header));
    await tester.pumpAndSettle();
    expect(_turns(tester), 0.5);
    expect(_points(tester), _pointsAlong(const Offset(0, -1)));
    final child = tester.getRect(find.byKey(body));
    expect(child.left, panel.left + AdminSpacing.xl);
    expect(child.width, 120);
    expect(child.top, tester.getRect(find.byKey(header)).bottom);
    expect(child.bottom, _accordion(tester).bottom - AdminSpacing.xl);
    handle.dispose();
  });

  for (final direction in TextDirection.values) {
    final rtl = direction == TextDirection.rtl;
    testWidgets('${direction.name}: a leading chevron sits before the icon and '
        'the title, points to the end and turns down when open', (
      tester,
    ) async {
      const header = Key('header');
      await tester.pumpWidget(
        _host(
          const Accordion(
            chevronPlacement: ButtonIconPlacement.leading,
            sections: [
              AccordionSection(
                key: header,
                title: 'One',
                icon: Icons.tune_rounded,
                child: Text('body one'),
              ),
            ],
          ),
          direction: direction,
        ),
      );
      final panel = _accordion(tester);
      final chevron = tester.getRect(_chevron());
      final icon = tester.getRect(find.byIcon(Icons.tune_rounded));
      final title = tester.getRect(find.text('One'));

      if (rtl) {
        expect(chevron.right, panel.right - AdminSpacing.xl);
        expect(chevron.left, greaterThan(icon.right));
        expect(icon.left, greaterThan(title.right));
      } else {
        expect(chevron.left, panel.left + AdminSpacing.xl);
        expect(chevron.right, lessThan(icon.left));
        expect(icon.right, lessThan(title.left));
      }
      expect(_turns(tester), rtl ? 0.25 : -0.25);
      expect(_points(tester), _pointsAlong(Offset(rtl ? -1 : 1, 0)));

      await tester.tap(find.byKey(header));
      await tester.pumpAndSettle();
      expect(find.text('body one'), findsOneWidget);
      expect(_turns(tester), 0);
      expect(_points(tester), _pointsAlong(const Offset(0, 1)));
    });
  }

  testWidgets('a detail follows the title on its line, muted and regular, '
      'with tabular figures', (tester) async {
    const title = 'Open items';
    await tester.pumpWidget(
      _host(
        const Accordion(
          sections: [
            AccordionSection(
              title: title,
              detail: '(3)',
              subtitle: 'Due this week',
              child: Text('body'),
            ),
          ],
        ),
      ),
    );
    final text = find.textContaining(title);
    final paragraph = _paragraph(tester, text);
    final widget = tester.widget<Text>(text);
    final span = widget.textSpan! as TextSpan;
    final detail = span.children!.single as TextSpan;
    final context = _context(tester);
    final titleStyle = context.type.bodyStrong.copyWith(
      color: context.colors.foreground,
    );

    expect(span.toPlainText(), '$title\u00A0(3)');
    expect(widget.style, titleStyle);
    expect(detail.style!.color, context.colors.foregroundMuted);
    expect(detail.style!.fontWeight, context.type.spec.body);
    expect(detail.style!.fontSize, titleStyle.fontSize);
    expect(detail.style!.height, titleStyle.height);
    expect(
      detail.style!.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );

    final titleBox = _boxes(paragraph, 0, title.length).single;
    final detailBox = _boxes(
      paragraph,
      title.length + 1,
      span.toPlainText().length,
    ).single;
    expect(detailBox.top, titleBox.top);
    expect(detailBox.left, greaterThan(titleBox.right));
    expect(
      detailBox.bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Due this week')).top),
    );
  });

  testWidgets('the header is read as the title, then the detail', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    const header = Key('header');
    await tester.pumpWidget(
      _host(
        const Accordion(
          sections: [
            AccordionSection(
              key: header,
              title: 'Open items',
              detail: '(3)',
              child: Text('body'),
            ),
          ],
        ),
      ),
    );
    expect(
      _header(tester, header),
      isSemantics(label: 'Open items (3)', isButton: true),
    );
    handle.dispose();
  });

  for (final direction in TextDirection.values) {
    testWidgets('${direction.name}: a long title with a detail wraps in a '
        'narrow accordion, and the detail stays with its last word', (
      tester,
    ) async {
      const title = 'Every invoice sent to a customer this quarter';
      Future<RenderParagraph> pump(double width) async {
        await tester.pumpWidget(
          _host(
            const Accordion(
              chevronPlacement: ButtonIconPlacement.leading,
              sections: [
                AccordionSection(
                  title: title,
                  detail: '(128)',
                  icon: Icons.receipt_long_rounded,
                  child: Text('body'),
                ),
              ],
            ),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull);
        final text = find.textContaining(title);
        final paragraph = _paragraph(tester, text);
        final box = tester.getRect(text);
        final panel = _accordion(tester);
        expect(box.left, greaterThanOrEqualTo(panel.left));
        expect(box.right, lessThanOrEqualTo(panel.right));
        for (final line in _boxes(
          paragraph,
          title.length + 1,
          paragraph.text.toPlainText().length,
        )) {
          expect(box.inflate(0.01).contains(line.topLeft), isTrue);
          expect(box.inflate(0.01).contains(line.bottomRight), isTrue);
        }
        return paragraph;
      }

      final paragraph = await pump(320);
      final length = paragraph.text.toPlainText().length;
      final lines = _boxes(paragraph, 0, title.length);
      expect(lines.length, greaterThan(1));
      final detail = _boxes(paragraph, title.length + 1, length).single;
      final lastWord = _boxes(
        paragraph,
        title.lastIndexOf(' ') + 1,
        title.length,
      ).single;
      expect(detail.top, lastWord.top);

      // Narrower than a word of the title: it breaks, still inside.
      await pump(140);
    });
  }

  testWidgets('a section with zero padding fills the panel\'s inner width, '
      'and one with padding fills it less that', (tester) async {
    const header = Key('header');
    const flush = Key('flush');
    const inset = Key('inset');
    await tester.pumpWidget(
      _host(
        const Accordion(
          multiple: true,
          initiallyOpen: {0, 1},
          sections: [
            AccordionSection(
              key: header,
              title: 'Flush',
              padding: EdgeInsets.zero,
              child: SizedBox(key: flush, height: 40),
            ),
            AccordionSection(
              title: 'Inset',
              padding: EdgeInsetsDirectional.fromSTEB(8, 4, 12, 6),
              child: SizedBox(key: inset, height: 40),
            ),
          ],
        ),
      ),
    );
    final panel = tester.getRect(find.byType(Panel));
    final body = tester.getRect(find.byKey(flush));
    expect(body.left, panel.left);
    expect(body.right, panel.right);
    expect(body.top, tester.getRect(find.byKey(header)).bottom);

    final padded = tester.getRect(find.byKey(inset));
    expect(padded.left, panel.left + 8);
    expect(padded.right, panel.right - 12);
    expect(padded.bottom, panel.bottom - 6);
  });
}
