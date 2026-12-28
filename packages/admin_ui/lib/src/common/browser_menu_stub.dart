import 'dart:ui' show Offset;

/// Keeps the browser's own menu closed where a right-click opens one of the
/// kit's. There is no browser: this does nothing.
void replaceBrowserMenu(bool Function(Offset position, int viewId) where) {}

/// Says that a press or a key has just opened a menu of the kit's. There is
/// no browser: this does nothing.
void browserMenuReplaced() {}
