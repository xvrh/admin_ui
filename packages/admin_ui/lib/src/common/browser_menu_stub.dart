import 'dart:ui' show Offset;

/// Keeps the browser's own menu closed where a right-click opens one of the
/// kit's. There is no browser: this does nothing.
void replaceBrowserMenu(bool Function(Offset position, int viewId) where) {}

/// Whether the browser's last press was one with Control held. There is no
/// browser.
bool get browserPressHasControl => false;

/// Says that a press or a key has just opened a menu of the kit's. There is
/// no browser: this does nothing.
void browserMenuReplaced() {}
