import '../macos/objc.dart';
import 'clipboard.dart';
import 'macos_pasteboard.dart';
import 'text_clipboard.dart';

/// In a macOS app, the system's pasteboard; elsewhere Flutter's clipboard:
/// text.
Future<void> writePlatformClipboard({String? text, String? html}) async {
  if (!inFlutterMacApp) return writeTextClipboard(text);
  writePasteboard(generalPasteboard, text: text, html: html);
}

Future<ClipboardContent> readPlatformClipboard() async {
  if (!inFlutterMacApp) return readTextClipboard();
  return readPasteboard(generalPasteboard);
}
