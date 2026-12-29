import 'dart:js_interop';
import 'dart:ui' show VoidCallback;

import 'package:web/web.dart' as web;

/// Calls [onPaste] with the text of each paste in the page, before the
/// browser puts it into the field that has the cursor. One it returns true for
/// is taken: the browser puts nothing in. Returns what ends the listening.
///
/// In a browser a paste is the browser's own, whether it is Ctrl+V or its
/// menu's: Flutter hears of the text the field then holds, and a one-line
/// field's has a space for each line break.
VoidCallback listenToBrowserPaste(bool Function(String text) onPaste) {
  final listener = ((web.ClipboardEvent event) {
    final text = event.clipboardData?.getData('text/plain') ?? '';
    if (onPaste(text)) event.preventDefault();
  }).toJS;
  web.document.addEventListener('paste', listener, true.toJS);
  return () => web.document.removeEventListener('paste', listener, true.toJS);
}
