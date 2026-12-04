import 'file.dart';

/// Off the web there is no file dialog to open.
Future<List<WebFile>> pickFromBrowser({
  required bool multiple,
  required List<String> accept,
}) async => const [];
