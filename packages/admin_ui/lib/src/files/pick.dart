import 'browser_pick.dart' if (dart.library.js_interop) 'browser_pick_web.dart';
import 'file.dart';

/// Stands in for the file dialog in a test: what [pickFiles] answers while
/// it is set.
Future<List<WebFile>> Function({
  required bool multiple,
  required List<String> accept,
})?
debugPickFilesOverride;

/// Stands in for the folder dialog in a test: what [pickFolder] answers
/// while it is set.
Future<String?> Function({String? initialDirectory})? debugPickFolderOverride;

/// Opens the browser's file dialog, or a macOS app's open panel, and answers
/// the files chosen, none when it is closed. [accept] narrows what it
/// offers, as an `<input>`'s `accept` does: MIME types (`image/*`,
/// `application/pdf`) and extensions with their dot (`.docx`). Elsewhere it
/// answers none at once.
Future<List<WebFile>> pickFiles({
  bool multiple = false,
  List<String> accept = const [],
}) {
  final override = debugPickFilesOverride;
  if (override != null) return override(multiple: multiple, accept: accept);
  return pickFromBrowser(multiple: multiple, accept: accept);
}

/// Opens a macOS app's open panel for a folder, at [initialDirectory] when
/// given, and answers the folder's path, null when it is closed. A browser
/// never tells a folder's path: there, as anywhere else, it answers null at
/// once.
Future<String?> pickFolder({String? initialDirectory}) {
  final override = debugPickFolderOverride;
  if (override != null) return override(initialDirectory: initialDirectory);
  return pickFolderFromBrowser(initialDirectory: initialDirectory);
}
