import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const _languages = AdminLanguages([adminEn, adminFr]);

// Its own file: intl's date data is global, and these tests need it as an
// app starts, with nothing loaded yet.
void main() {
  final day = DateTime(2026, 1, 5);

  testWidgets('a DateFormat made before the languages load still formats '
      'after', (tester) async {
    // Made in intl's default locale, en_US, the one it knows built in.
    final pattern = DateFormat('dd MMM yyyy');
    final skeleton = DateFormat.yMMMEd();
    expect(pattern.format(day), '05 Jan 2026');

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        localizationsDelegates: _languages.delegates,
        supportedLocales: _languages.locales,
        home: const SizedBox(),
      ),
    );

    expect(pattern.format(day), '05 Jan 2026');
    expect(skeleton.format(day), 'Mon, Jan 5, 2026');
    expect(DateFormat.localeExists('en_US'), isTrue);
    expect(DateFormat.yMMMd('en_US').format(day), 'Jan 5, 2026');
    expect(DateFormat.yMMMd('fr').format(day), '5 janv. 2026');
  });
}
