import 'package:flutter/services.dart';

import 'clipboard.dart';

/// Flutter's clipboard, which carries plain text.
Future<void> writeTextClipboard(String? text) =>
    Clipboard.setData(ClipboardData(text: text ?? ''));

Future<ClipboardContent> readTextClipboard() async {
  final data = await Clipboard.getData(Clipboard.kTextPlain);
  return ClipboardContent(text: data?.text);
}
