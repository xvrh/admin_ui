import 'package:flutter/foundation.dart';

import 'browser_save.dart' if (dart.library.js_interop) 'browser_save_web.dart';

/// Stands in for the browser's download in a test: what [saveFile] does
/// while it is set.
@visibleForTesting
Future<void> Function(String name, Uint8List bytes, String type)?
debugSaveFileOverride;

/// Hands [bytes] to the browser as a download named [name], of MIME [type].
/// Off the web it does nothing.
Future<void> saveFile(
  String name,
  Uint8List bytes, {
  String type = 'application/octet-stream',
}) {
  final override = debugSaveFileOverride;
  if (override != null) return override(name, bytes, type);
  return saveFromBrowser(name, bytes, type);
}
