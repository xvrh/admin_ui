import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The focus of an open pop-up: Tab stays in [child], and Escape calls
/// [onEscape] wherever the focus is in it.
///
/// The scope itself takes the focus as it opens, so Escape works at once. It
/// is no control of [child]'s, which leaves the first one that asks with
/// `autofocus` to have it, as the pop-up opens or once its content has
/// loaded.
@internal
class const PopUpFocusScope({
  super.key,
  required final VoidCallback onEscape,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<PopUpFocusScope> createState() => _PopUpFocusScopeState();
}

class _PopUpFocusScopeState extends State<PopUpFocusScope> {
  final _scope = FocusScopeNode(debugLabel: 'PopUpFocusScope');

  @override
  void initState() {
    super.initState();
    // Once the scope is in the focus tree. Asking for it by `autofocus`
    // would not do: the page's scope has a focused control already.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scope.requestFocus();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    // Above the scope, for the focus to be on the scope itself.
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): widget.onEscape,
    },
    child: FocusScope(node: _scope, child: widget.child),
  );
}
