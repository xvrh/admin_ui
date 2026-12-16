import '../macos/objc.dart';
import 'file.dart';
import 'macos_panels.dart';

/// A macOS app's open panel; elsewhere off the web there is no file dialog
/// to open.
Future<List<WebFile>> pickFromBrowser({
  required bool multiple,
  required List<String> accept,
}) async => inFlutterMacApp
    ? pickFilesFromMac(multiple: multiple, accept: accept)
    : const [];

/// A macOS app's open panel, for a folder; elsewhere off the web there is
/// none to open.
Future<String?> pickFolderFromBrowser({String? initialDirectory}) async =>
    inFlutterMacApp
    ? pickFolderFromMac(initialDirectory: initialDirectory)
    : null;
