import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _languages = AdminLanguages([adminEn, adminFr]);

Widget _host(
  Widget child, {
  AdminTokens? tokens,
  Locale? locale,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildAppTheme(tokens ?? defaultTokens),
  locale: locale,
  supportedLocales: _languages.locales,
  localizationsDelegates: _languages.delegates,
  home: Scaffold(
    body: Directionality(
      textDirection: direction,
      child: Center(child: child),
    ),
  ),
);

/// The provider's mark: the one painter in the button given a size.
final _mark = find.descendant(
  of: find.byType(ProviderButton),
  matching: find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.size != Size.zero,
  ),
);

/// The opacities the mark is drawn at, innermost first.
List<double> _markOpacities(WidgetTester tester) => [
  for (final opacity in tester.widgetList<Opacity>(
    find.ancestor(of: _mark, matching: find.byType(Opacity)),
  ))
    opacity.opacity,
];

void _noop() {}

void main() {
  testWidgets('reads "Continue with Google", in the app\'s language', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const ProviderButton.google(onPressed: _noop)),
    );
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        const ProviderButton.google(onPressed: _noop),
        locale: const Locale('fr'),
      ),
    );
    await tester.pump();
    expect(find.text('Continuer avec Google'), findsOneWidget);
  });

  testWidgets('a label replaces it, and names the button alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const ProviderButton.google(
          label: 'Sign in with Google',
          onPressed: _noop,
        ),
      ),
    );

    expect(find.text('Continue with Google'), findsNothing);
    expect(
      tester.getSemantics(find.byType(ProviderButton)),
      isSemantics(
        label: 'Sign in with Google',
        isButton: true,
        isEnabled: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('fires; disabled, it does not, and the mark fades', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(ProviderButton.google(onPressed: () => taps++)),
    );
    await tester.tap(find.byType(ProviderButton));
    expect(taps, 1);
    expect(_markOpacities(tester), isEmpty);

    await tester.pumpWidget(
      _host(const ProviderButton.google(onPressed: null)),
    );
    await tester.tap(find.byType(ProviderButton), warnIfMissed: false);
    expect(taps, 1);
    expect(_markOpacities(tester), [
      defaultTokens.palette.stateLayer.disabledContent,
    ]);
  });

  testWidgets('where a disabled button fades whole, the mark fades with it '
      'once', (tester) async {
    final tokens = shadcnTheme.tokens;
    await tester.pumpWidget(
      _host(const ProviderButton.google(onPressed: null), tokens: tokens),
    );
    expect(_markOpacities(tester), [tokens.button.fadedOpacity]);
  });

  for (final (name, tokens) in [
    ('light', defaultTokens),
    ('dark', AdminTokens.from(palette: irisDarkPalette)),
  ]) {
    testWidgets('draws the G in Google\'s four colours, $name', (tester) async {
      await tester.pumpWidget(
        _host(const ProviderButton.google(onPressed: _noop), tokens: tokens),
      );
      expect(
        tester.renderObject(_mark),
        paints
          ..path(color: const Color(0xFF4285F4))
          ..path(color: const Color(0xFF34A853))
          ..path(color: const Color(0xFFFBBC04))
          ..path(color: const Color(0xFFE94235)),
      );
    });
  }

  testWidgets('the mark is half the control height, at every size', (
    tester,
  ) async {
    for (final size in ControlSize.values) {
      await tester.pumpWidget(
        _host(ProviderButton.google(size: size, onPressed: _noop)),
      );
      expect(
        tester.getSize(_mark),
        Size.square(defaultTokens.sizes.height(size) / 2),
      );
      expect(
        tester.getCenter(_mark).dy,
        tester.getCenter(find.byType(ProviderButton)).dy,
      );
    }
  });

  testWidgets('the mark leads the label where a theme sets glyphs at the '
      'end', (tester) async {
    await tester.pumpWidget(
      _host(
        const ProviderButton.google(onPressed: _noop),
        tokens: carbonTheme.tokens,
      ),
    );
    expect(
      tester.getRect(_mark).right,
      lessThan(tester.getRect(find.text('Continue with Google')).left),
    );
  });

  testWidgets('right to left, the mark is at the start, on the right', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const ProviderButton.google(onPressed: _noop),
        direction: TextDirection.rtl,
      ),
    );
    expect(
      tester.getRect(_mark).left,
      greaterThan(tester.getRect(find.text('Continue with Google')).right),
    );
  });

  testWidgets('loading: the spinner in the mark\'s place, at the resting '
      'width, and no tap', (tester) async {
    var taps = 0;
    Widget button({required bool loading}) =>
        _host(ProviderButton.google(loading: loading, onPressed: () => taps++));
    await tester.pumpWidget(button(loading: false));
    final resting = tester.getSize(find.byType(ProviderButton));
    final markCenter = tester.getCenter(_mark);

    await tester.pumpWidget(button(loading: true));
    expect(tester.getSize(find.byType(ProviderButton)), resting);
    expect(tester.getCenter(find.byType(Spinner)), markCenter);
    expect(_markOpacities(tester), [0]);

    await tester.tap(find.byType(ProviderButton));
    expect(taps, 0);
  });

  testWidgets('stretches, as the sign-in form lays it out', (tester) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 360,
          child: SignInForm(
            onSignIn: (_, _) {},
            providerButtons: const [ProviderButton.google(onPressed: _noop)],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(ProviderButton)).width, 360);
  });
}
