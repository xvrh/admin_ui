import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'keyboard_focus.dart';

/// Gives [node] the keyboard on a press that landed on its widget, to be
/// called as the pointer goes down.
///
/// A text field that has the keyboard gives it up on a press outside it,
/// which it hears of last, and leaves it to no widget at all: [node], which
/// had just asked for it, never got it. So it asks again once the press has
/// gone around, unless another widget took the keyboard meanwhile. [again]
/// is called just before it does.
@internal
void focusOnPress(FocusNode node, {VoidCallback? again}) {
  KeyboardFocus.instance.forget(node);
  if (!node.hasFocus) node.requestFocus();
  scheduleMicrotask(() {
    if (node.context?.mounted != true) return;
    final manager = FocusManager.instance..applyFocusChangesIfNeeded();
    final focused = manager.primaryFocus;
    // The root has it while the window or the page is away.
    if (focused is! FocusScopeNode || focused == manager.rootScope) return;
    again?.call();
    node.requestFocus();
  });
}
