import 'package:flutter/foundation.dart';

import 'browser_save.dart' if (dart.library.js_interop) 'browser_save_web.dart';

/// Stands in for the download or the save panel in a test: what [saveFile]
/// does while it is set.
Future<void> Function(String name, Uint8List bytes, String type)?
debugSaveFileOverride;

/// Hands [bytes] to the browser as a download named [name], of MIME [type].
/// In a macOS app, a save panel offers [name] and the file is written where
/// the person says, or nowhere when they close it. Elsewhere it does
/// nothing.
Future<void> saveFile(
  String name,
  Uint8List bytes, {
  String type = 'application/octet-stream',
}) {
  final override = debugSaveFileOverride;
  if (override != null) return override(name, bytes, type);
  return saveFromBrowser(name, bytes, type);
}
