import 'dart:typed_data';

import '../macos/objc.dart';
import 'macos_panels.dart';

/// A macOS app's save panel; elsewhere off the web there is no download to
/// start.
Future<void> saveFromBrowser(String name, Uint8List bytes, String type) async {
  if (inFlutterMacApp) await saveFromMac(name, bytes, type);
}
