import 'clipboard.dart';
import 'text_clipboard.dart';

/// In a browser, Flutter's clipboard: text.
Future<void> writePlatformClipboard({String? text, String? html}) =>
    writeTextClipboard(text);

Future<ClipboardContent> readPlatformClipboard() => readTextClipboard();
