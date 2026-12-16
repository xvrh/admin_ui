import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A stat card's coloured icon and the breakdown of its figure.

const _red = Color(0xFFE5484D);
const _amber = Color(0xFFF59E0B);

Widget _host(Widget child, {double width = 280}) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  themeAnimationDuration: Duration.zero,
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, child: child),
    ),
  ),
);

StatCard _alerts({bool loading = false}) => StatCard(
  label: 'Alerts',
  value: '7',
  caption: 'open alerts',
  icon: Icons.notifications_none,
  iconColor: _red,
  loading: loading,
  breakdown: const [
    StatGroup([
      StatCount('2', 'urgent', color: _red, tinted: true),
      StatCount('0', 'in progress', color: _red, ring: true, tinted: true),
    ]),
    StatGroup([StatCount('5', 'within 24h', color: _amber)]),
  ],
);

void main() {
  testWidgets('the icon takes its colour, muted without one', (tester) async {
    await tester.pumpWidget(_host(_alerts()));
    expect(
      tester.widget<Icon>(find.byIcon(Icons.notifications_none)).color,
      _red,
    );

    await tester.pumpWidget(
      _host(const StatCard(label: 'Alerts', value: '7', icon: Icons.bolt)),
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.bolt)).color,
      defaultTokens.palette.foregroundMuted,
    );
  });

  testWidgets('a line per count, a rule between two groups', (tester) async {
    await tester.pumpWidget(_host(_alerts()));
    for (final line in ['2 urgent', '0 in progress', '5 within 24h']) {
      expect(find.text(line, findRichText: true), findsOneWidget);
    }
    expect(find.byType(Divider), findsOneWidget);
    expect(find.byType(StatusDot), findsNWidgets(3));
    final under = tester.getTopLeft(
      find.text('5 within 24h', findRichText: true),
    );
    final over = tester.getBottomLeft(
      find.text('2 urgent', findRichText: true),
    );
    expect(under.dy, greaterThan(over.dy));
    expect(
      tester.getTopLeft(find.text('2 urgent', findRichText: true)).dy,
      greaterThan(tester.getBottomLeft(find.text('open alerts')).dy),
    );
  });

  testWidgets('a tinted line is in its colour, shaded to read; another is '
      'muted', (tester) async {
    await tester.pumpWidget(_host(_alerts()));
    final colors = defaultTokens.palette;
    RichText line(String text) =>
        tester.widget<RichText>(find.text(text, findRichText: true));
    expect(
      line('2 urgent').text.style!.color,
      colors.readableOn(_red, surfaces: [colors.surface]),
    );
    expect(line('5 within 24h').text.style!.color, colors.foregroundMuted);
  });

  testWidgets('assistive technology reads each count after the caption', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(_alerts()));
    expect(
      find.bySemanticsLabel(
        RegExp('open alerts.*2 urgent.*0 in progress.*5 within 24h'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a loading card is as tall as the loaded one', (tester) async {
    await tester.pumpWidget(_host(_alerts(loading: true)));
    final loading = tester.getSize(find.byType(StatCard));
    expect(find.text('2 urgent', findRichText: true), findsOneWidget);
    await tester.pumpWidget(_host(_alerts()));
    expect(tester.getSize(find.byType(StatCard)), loading);
  });

  testWidgets('a count\'s icon is a small icon, its text level with the '
      'others\'', (tester) async {
    await tester.pumpWidget(
      _host(
        const StatCard(
          label: 'Patients',
          value: '12',
          breakdown: [
            StatGroup([
              StatCount('10', 'active', color: _amber),
              StatCount('2', 'not sharing', icon: Icons.lock_outline),
            ]),
          ],
        ),
      ),
    );
    expect(
      tester.getSize(find.byIcon(Icons.lock_outline)).width,
      defaultTokens.iconSizes.sm,
    );
    expect(
      tester.getTopLeft(find.text('10 active', findRichText: true)).dx,
      tester.getTopLeft(find.text('2 not sharing', findRichText: true)).dx,
    );
  });

  group('a tagged group', () {
    StatCard tagged(String tag) => StatCard(
      label: 'Alerts',
      value: '3',
      caption: 'open alerts',
      breakdown: [
        StatGroup(const [
          StatCount('2', 'to review', color: _red, tinted: true),
          StatCount('0', 'in progress', color: _red, ring: true),
        ], tag: Tag(tag, color: _red)),
        const StatGroup([
          StatCount('1', 'to review', color: _amber, tinted: true),
        ]),
      ],
    );

    testWidgets('has its tag at the end, beside its lines and centred on '
        'them', (tester) async {
      await tester.pumpWidget(_host(tagged('Urgent'), width: 400));
      final tag = tester.getRect(find.byType(Tag));
      final first = tester.getRect(
        find.text('2 to review', findRichText: true),
      );
      final second = tester.getRect(
        find.text('0 in progress', findRichText: true),
      );
      final card = tester.getRect(find.byType(StatCard));
      expect(tag.right, card.right - AdminSpacing.xl);
      expect(tag.left, greaterThan(first.right));
      expect(tag.center.dy, closeTo((first.top + second.bottom) / 2, 1));
    });

    testWidgets('goes under its lines, at the end, where they would not keep '
        'one line beside it', (tester) async {
      await tester.pumpWidget(
        _host(tagged('Within 24 hours and a long way past')),
      );
      final tag = tester.getRect(find.byType(Tag));
      final second = tester.getRect(
        find.text('0 in progress', findRichText: true),
      );
      final card = tester.getRect(find.byType(StatCard));
      expect(tag.top, greaterThanOrEqualTo(second.bottom));
      expect(tag.right, card.right - AdminSpacing.xl);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is read with its tag before its counts', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_host(tagged('Urgent')));
      expect(
        find.bySemanticsLabel(
          RegExp(
            'open alerts.*Urgent.*2 to review.*0 in progress.*1 to review',
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('a loading card is as tall as the loaded one', (tester) async {
      await tester.pumpWidget(
        _host(
          StatCard(
            label: 'Alerts',
            value: '3',
            caption: 'open alerts',
            loading: true,
            breakdown: tagged('Urgent').breakdown,
          ),
        ),
      );
      final loading = tester.getSize(find.byType(StatCard));
      await tester.pumpWidget(_host(tagged('Urgent')));
      expect(tester.getSize(find.byType(StatCard)), loading);
    });
  });
}
