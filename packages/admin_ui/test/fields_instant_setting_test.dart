// A setting that applies at once: a bare control under a `LabeledField`,
// given its value and told a pick, with no cell and no form. The widget under
// test is the README's sample, `readme/instant_setting.dart`.

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/instant_setting.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SizedBox(width: 320, child: child),
      ),
    ),
  ),
);

/// The sample over a `language` its host holds, as a settings page does.
class _Page extends StatefulWidget {
  final List<String> picked;
  final bool apply;

  const _Page({required this.picked, this.apply = true});

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  var language = 'en';

  @override
  Widget build(BuildContext context) => LanguageSetting(
    language: language,
    onChanged: (code) {
      widget.picked.add(code);
      if (widget.apply) setState(() => language = code);
    },
  );
}

Finder get _trigger => find.byType(FieldTrigger);

/// The label as the theme writes it: in capitals in Iris.
Finder get _label =>
    find.text(defaultTokens.typography.fieldLabelText('Language'));

Finder _shown(String label) =>
    find.descendant(of: _trigger, matching: find.text(label));

Future<void> _pick(WidgetTester tester, String label) async {
  await tester.tap(_trigger);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListboxOption, label));
  await tester.pumpAndSettle();
}

void main() {
  group('a setting that applies at once', () {
    testWidgets('shows its label, its description and the value it is given', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(LanguageSetting(language: 'fr', onChanged: (_) {})),
      );

      expect(_label, findsOneWidget);
      expect(find.text('The language the admin is shown in.'), findsOneWidget);
      expect(_shown('Français'), findsOneWidget);
      expect(_shown('English'), findsNothing);
    });

    testWidgets('a pick is told once, with the option\'s value', (
      tester,
    ) async {
      final picked = <String>[];
      await tester.pumpWidget(_host(_Page(picked: picked)));
      expect(_shown('English'), findsOneWidget);

      await _pick(tester, 'Français');

      expect(picked, ['fr']);
      expect(_shown('Français'), findsOneWidget);
      expect(find.byType(ListboxOption), findsNothing);
    });

    testWidgets('it keeps nothing: a pick its host does not apply is not '
        'shown', (tester) async {
      final picked = <String>[];
      await tester.pumpWidget(_host(_Page(picked: picked, apply: false)));

      await _pick(tester, 'Français');

      expect(picked, ['fr']);
      expect(_shown('English'), findsOneWidget);
      expect(_shown('Français'), findsNothing);
    });

    testWidgets('a value changed from elsewhere is shown', (tester) async {
      await tester.pumpWidget(
        _host(LanguageSetting(language: 'en', onChanged: (_) {})),
      );
      expect(_shown('English'), findsOneWidget);

      // Another control of the app's changes the same setting.
      await tester.pumpWidget(
        _host(LanguageSetting(language: 'ar', onChanged: (_) {})),
      );

      expect(_shown('العربية'), findsOneWidget);
      expect(_shown('English'), findsNothing);
    });

    testWidgets('the control sits in a group named by the label, which is '
        'read once', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(LanguageSetting(language: 'en', onChanged: (_) {})),
      );

      final named = find.bySemanticsLabel('Language');
      expect(named, findsOneWidget);
      final group = tester.getSemantics(named);
      expect(
        group.getSemanticsData().hint,
        'The language the admin is shown in.',
      );
      final controls = <SemanticsNode>[];
      group.visitChildren((node) {
        controls.add(node);
        return true;
      });
      expect(controls, hasLength(1));
      expect(
        controls.single,
        isSemantics(
          label: 'English',
          isButton: true,
          hasTapAction: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('tapping the label focuses the control', (tester) async {
      await tester.pumpWidget(
        _host(LanguageSetting(language: 'en', onChanged: (_) {})),
      );
      final focus = Focus.of(tester.element(_shown('English')));
      expect(focus.hasFocus, isFalse);

      await tester.tap(_label);
      await tester.pump();

      expect(focus.hasFocus, isTrue);
    });
  });

  group('a LabeledField\'s state reaches the bare control', () {
    Widget field({bool enabled = true, bool readOnly = false, String? error}) =>
        _host(
          LabeledField(
            label: 'Language',
            enabled: enabled,
            readOnly: readOnly,
            errorText: error,
            child: SelectBody(
              value: 'en',
              onChanged: (_) {},
              options: const [
                SelectOption(value: 'en', label: 'English'),
                SelectOption(value: 'fr', label: 'Français'),
              ],
            ),
          ),
        );

    testWidgets('enabled, it opens', (tester) async {
      await tester.pumpWidget(field());
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      expect(find.byType(ListboxOption), findsNWidgets(2));
    });

    testWidgets('disabled, it opens nothing', (tester) async {
      await tester.pumpWidget(field(enabled: false));
      await tester.tap(_trigger, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(ListboxOption), findsNothing);
    });

    testWidgets('read-only, it opens nothing', (tester) async {
      await tester.pumpWidget(field(readOnly: true));
      await tester.tap(_trigger, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(ListboxOption), findsNothing);
      expect(_shown('English'), findsOneWidget);
    });

    testWidgets('an error is shown under it', (tester) async {
      await tester.pumpWidget(field(error: 'Not offered here'));
      expect(find.text('Not offered here'), findsOneWidget);
    });
  });
}
