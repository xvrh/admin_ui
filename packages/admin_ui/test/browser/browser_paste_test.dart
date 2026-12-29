@TestOn('browser')
library;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// In a browser a paste is the browser's own: Flutter is told of the text a
// field then holds, a one-line one's with its line breaks gone. Run with
// `fvm flutter test --platform chrome test/browser`.

/// Pastes [text] as the browser does, and returns whether the browser is left
/// to put it in the field.
bool _paste(String text) {
  final data = web.DataTransfer()..setData('text/plain', text);
  return web.document.body!.dispatchEvent(
    web.ClipboardEvent(
      'paste',
      web.ClipboardEventInit(
        clipboardData: data,
        bubbles: true,
        cancelable: true,
      ),
    ),
  );
}

void main() {
  testWidgets('a list pasted in a tag field adds each tag, and a word goes in '
      'the input', (tester) async {
    final reported = <List<String>>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(
          body: Column(
            children: [
              TagsBody(value: const ['black'], onChanged: reported.add),
              const InputField(label: 'Other'),
            ],
          ),
        ),
      ),
    );
    expect(_paste('red\ngreen'), isTrue, reason: 'the keyboard is elsewhere');

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(_paste('red'), isTrue);
    expect(reported, isEmpty);
    expect(_paste('red\ngreen, blue'), isFalse);
    expect(reported, [
      ['black', 'red', 'green', 'blue'],
    ]);

    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    expect(_paste('red\ngreen'), isTrue);
    expect(reported, hasLength(1));

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    expect(_paste('red\ngreen'), isTrue, reason: 'the field is gone');
    expect(reported, hasLength(1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
