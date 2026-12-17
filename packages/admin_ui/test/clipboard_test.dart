import 'package:admin_ui/clipboard.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Off a macOS app, as a test is: Flutter's clipboard, through the
  // platform channel.
  String? held;
  setUp(() {
    held = 'before';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          switch (call.method) {
            case 'Clipboard.setData':
              held = (call.arguments as Map)['text'] as String?;
            case 'Clipboard.getData':
              return {'text': held};
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    debugWriteClipboardOverride = null;
    debugReadClipboardOverride = null;
  });

  test('off a macOS app, the text goes through Flutter and the HTML does '
      'not', () async {
    await writeClipboard(text: 'Title', html: '<h2>Title</h2>');
    expect(held, 'Title');
    final read = await readClipboard();
    expect((read.text, read.html), ('Title', null));
    expect(read.files, isEmpty);
  });

  test('a write with no text empties the clipboard', () async {
    await writeClipboard(html: '<p>x</p>');
    expect(held, '');
  });

  test('the overrides stand in for the clipboard', () async {
    var content = const ClipboardContent();
    debugWriteClipboardOverride = ({text, html}) async =>
        content = ClipboardContent(text: text, html: html);
    debugReadClipboardOverride = () async => content;

    await writeClipboard(text: 'Title', html: '<h2>Title</h2>');
    final read = await readClipboard();
    expect((read.text, read.html), ('Title', '<h2>Title</h2>'));
    expect(held, 'before', reason: "Flutter's clipboard is left alone");
  });
}
