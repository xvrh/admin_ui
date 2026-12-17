import '../files/file.dart';
import 'platform_clipboard.dart'
    if (dart.library.js_interop) 'platform_clipboard_web.dart'
    as platform;

/// What the clipboard holds.
class const ClipboardContent({
  /// Its plain text, null when it holds none. Files copied in Finder come
  /// with their names here.
  final String? text,

  /// Its HTML, null when it holds none: what an app that keeps formatting,
  /// such as a browser or a mail app, pastes.
  final String? html,

  /// Files copied in Finder, or an image copied, as a PNG.
  final List<WebFile> files = const [],
});

/// Stands in for the clipboard in a test: what [writeClipboard] does while
/// it is set.
Future<void> Function({String? text, String? html})?
debugWriteClipboardOverride;

/// Stands in for the clipboard in a test: what [readClipboard] answers
/// while it is set.
Future<ClipboardContent> Function()? debugReadClipboardOverride;

/// Puts [text] and [html] on the clipboard, together and in place of what
/// it held. In a macOS app both go on the system's pasteboard, for each app
/// to paste the one it prefers; elsewhere, a browser included, only [text]
/// goes, through Flutter's clipboard.
Future<void> writeClipboard({String? text, String? html}) {
  final override = debugWriteClipboardOverride;
  if (override != null) return override(text: text, html: html);
  return platform.writePlatformClipboard(text: text, html: html);
}

/// What the clipboard holds. In a macOS app, its text, its HTML and its
/// files; elsewhere, a browser included, its text alone, through Flutter's
/// clipboard.
Future<ClipboardContent> readClipboard() {
  final override = debugReadClipboardOverride;
  if (override != null) return override();
  return platform.readPlatformClipboard();
}
