import 'package:flutter/foundation.dart';

import 'browser_pick.dart' if (dart.library.js_interop) 'browser_pick_web.dart';
import 'file.dart';

/// Stands in for the browser's file dialog in a test: what [pickFiles]
/// answers while it is set.
@visibleForTesting
Future<List<WebFile>> Function({
  required bool multiple,
  required List<String> accept,
})?
debugPickFilesOverride;

/// Opens the browser's file dialog and answers the files chosen, none when
/// it is closed. [accept] narrows what it offers, as an `<input>`'s
/// `accept` does: MIME types (`image/*`, `application/pdf`) and extensions
/// with their dot (`.docx`). Off the web it answers none at once.
Future<List<WebFile>> pickFiles({
  bool multiple = false,
  List<String> accept = const [],
}) {
  final override = debugPickFilesOverride;
  if (override != null) return override(multiple: multiple, accept: accept);
  return pickFromBrowser(multiple: multiple, accept: accept);
}
