import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'browser_menu_hold.dart';

/// The menu a right-click opens in the text field [builder] makes: [menu], or
/// the platform's when null, which on the web is the browser's. The browser's
/// is off while the pointer is over a field that has a [menu].
@internal
class const FieldMenuRegion({
  super.key,
  required final EditableTextContextMenuBuilder? menu,

  /// Builds the field, with the `contextMenuBuilder` to give it, null
  /// included.
  required final Widget Function(
    BuildContext context,
    EditableTextContextMenuBuilder? contextMenuBuilder,
  )
  builder,
}) extends StatefulWidget {
  @override
  State<FieldMenuRegion> createState() => _FieldMenuRegionState();
}

class _FieldMenuRegionState extends State<FieldMenuRegion> {
  /// [TextField]'s own default: the platform's menu.
  static final _platformMenu = const TextField().contextMenuBuilder;

  final _browserMenu = BrowserMenuHold();
  bool _over = false;

  /// Whether the field, which has the focus, goes without its menu for a
  /// frame. Flutter decides whether a field uses its own menu when the field
  /// takes the focus, and on the web it does not while the browser's menu is
  /// on: a field focused from the keyboard, the pointer elsewhere, would never
  /// open its menu. Without one for a frame, then with it again, it decides
  /// anew. One focused later decides then: a right-click that comes within
  /// that frame would close the menu it opened.
  bool _menuGone = false;

  @override
  void didUpdateWidget(FieldMenuRegion old) {
    super.didUpdateWidget(old);
    if ((widget.menu == null) != (old.menu == null)) _hold();
  }

  @override
  void dispose() {
    _browserMenu.over = false;
    super.dispose();
  }

  bool get _focused =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<_FieldMenuRegionState>() ==
      this;

  void _hold() {
    final over = _over && widget.menu != null;
    if (over == _browserMenu.over) return;
    _browserMenu.over = over;
    if (!over || !kIsWeb) return;
    unawaited(
      _browserMenu.off.then((_) {
        if (!mounted || !_browserMenu.over || !_focused) return;
        setState(() => _menuGone = true);
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _menuGone = false);
        });
      }),
    );
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) {
      _over = true;
      _hold();
    },
    onExit: (_) {
      _over = false;
      _hold();
    },
    child: widget.builder(
      context,
      _menuGone ? null : widget.menu ?? _platformMenu,
    ),
  );
}
