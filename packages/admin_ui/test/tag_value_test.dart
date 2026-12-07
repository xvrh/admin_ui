import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A tag's value: drawn after its label as the joined text was, and kept whole
// where the label gives way.

Widget _host(
  Widget child, {
  AdminTokens? tokens,
  double? width,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildAppTheme(tokens ?? defaultTokens),
  themeAnimationDuration: Duration.zero,
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(
          width: width,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Flexible(child: child)],
          ),
        ),
      ),
    ),
  ),
);

RenderParagraph _paragraph(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)),
    );

void main() {
  final themes = {'the test font': defaultTokens, 'Inter': irisTheme.tokens};

  for (final MapEntry(key: font, value: tokens) in themes.entries) {
    for (final (name, joined, valued) in [
      (
        'plain',
        const Tag('Open tickets 12'),
        const Tag('Open tickets', value: '12'),
      ),
      (
        'with a dot',
        const Tag('Rating 4/5', dot: true, severity: Severity.danger),
        const Tag('Rating', value: '4/5', dot: true, severity: Severity.danger),
      ),
      (
        'removable',
        Tag('Storage 82%', onRemove: () {}),
        Tag('Storage', value: '82%', onRemove: () {}),
      ),
    ]) {
      testWidgets('$name, in $font: a value that fits draws as the joined '
          'text did', (tester) async {
        await tester.pumpWidget(_host(joined, tokens: tokens));
        final size = tester.getSize(find.byType(Tag));
        final text = tester.getRect(find.text(joined.label));

        await tester.pumpWidget(_host(valued, tokens: tokens));
        expect(tester.getSize(find.byType(Tag)), size);
        final label = tester.getRect(find.text(valued.label));
        final value = tester.getRect(find.textContaining(valued.value!));
        expect(label.topLeft, text.topLeft);
        expect(value.right, moreOrLessEquals(text.right));
        expect(value.top, label.top);
        expect(value.height, label.height);
        expect(
          _paragraph(tester, find.text(valued.label)).didExceedMaxLines,
          isFalse,
        );
      });
    }
  }

  testWidgets('in a narrow place the label ends in an ellipsis and the value '
      'stays whole', (tester) async {
    const tag = Tag('Average response time', value: '120 ms', dot: true);
    await tester.pumpWidget(_host(tag));
    final whole = tester.getSize(find.textContaining('120 ms'));
    final room = tester.getSize(find.byType(Tag)).width;

    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        _host(tag, width: room / 2, direction: direction),
      );
      expect(tester.takeException(), isNull);
      final pill = tester.getRect(find.byType(Tag));
      expect(pill.width, lessThanOrEqualTo(room / 2));

      final value = find.textContaining('120 ms');
      expect(tester.getSize(value), whole);
      expect(_paragraph(tester, value).didExceedMaxLines, isFalse);
      final label = find.text('Average response time');
      expect(_paragraph(tester, label).didExceedMaxLines, isTrue);

      final valueRect = tester.getRect(value);
      final labelRect = tester.getRect(label);
      expect(pill.contains(valueRect.topLeft), isTrue);
      expect(pill.contains(valueRect.bottomRight - const Offset(1, 1)), isTrue);
      if (direction == TextDirection.ltr) {
        expect(valueRect.left, moreOrLessEquals(labelRect.right));
      } else {
        expect(valueRect.right, moreOrLessEquals(labelRect.left));
      }
    }
  });

  testWidgets('the label and the value are read as one', (tester) async {
    final handle = SemanticsBinding.instance.ensureSemantics();
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Tag('Open tickets', value: '12'),
            Tag('Storage', value: '82%', onRemove: () {}),
          ],
        ),
      ),
    );

    final tickets = find.bySemanticsLabel('Open tickets 12');
    expect(tickets, findsOneWidget);
    expect(find.bySemanticsLabel('Open tickets'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^\s*12$')), findsNothing);
    final node = tester.getSemantics(tickets);
    final label = tester.getRect(find.text('Open tickets'));
    final value = tester.getRect(find.textContaining('12'));
    expect(node.rect.width, moreOrLessEquals(value.right - label.left));

    expect(find.bySemanticsLabel('Storage 82%'), findsOneWidget);
    expect(find.bySemanticsLabel('Remove Storage 82%'), findsOneWidget);
    handle.dispose();
  });
}
