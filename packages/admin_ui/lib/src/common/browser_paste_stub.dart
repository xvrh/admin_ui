import 'dart:ui' show VoidCallback;

/// Does nothing: there is no browser.
VoidCallback listenToBrowserPaste(bool Function(String text) onPaste) => () {};
