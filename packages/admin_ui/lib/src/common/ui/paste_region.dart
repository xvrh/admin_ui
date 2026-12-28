import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../browser_paste.dart';

/// Hands what is pasted into the one-line text field [builder] makes to
/// [onPaste] first, with its line breaks: a one-line field takes them out
/// before the change is seen, and runs the lines of a list together.
///
/// It is told of a paste with the keys and with the menu of a right-click or a
/// long press, in an app and in a browser. What iOS pastes through its own
/// menu, or a phone's keyboard puts in from its clipboard, goes straight to
/// the field, as it would without this.
@internal
class const PasteRegion({
  super.key,

  /// Called with the pasted text. Returns whether it is taken; otherwise the
  /// field has it, as it would.
  required final bool Function(String text) onPaste,

  /// Builds the field, with the `contextMenuBuilder` to give it.
  required final Widget Function(
    BuildContext context,
    EditableTextContextMenuBuilder contextMenuBuilder,
  )
  builder,
}) extends StatefulWidget {
  @override
  State<PasteRegion> createState() => _PasteRegionState();
}

class _PasteRegionState extends State<PasteRegion> {
  /// Ends the listening to the browser's pastes, while there is one.
  VoidCallback? _unlisten;

  @override
  void dispose() {
    _unlisten?.call();
    super.dispose();
  }

  void _onFocusChange(bool focused) {
    _unlisten?.call();
    _unlisten = focused
        ? listenToBrowserPaste((text) => widget.onPaste(text))
        : null;
  }

  Future<void> _paste(SelectionChangedCause cause) async {
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (field == null) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || !field.mounted) return;
    if (widget.onPaste(data?.text ?? '')) {
      field.hideToolbar();
    } else {
      await field.pasteText(cause);
    }
  }

  /// The platform's menu, as a [TextField] has it, but for its Paste.
  Widget _menu(BuildContext context, EditableTextState field) {
    if (SystemContextMenu.isSupportedByField(field)) {
      return SystemContextMenu.editableText(editableTextState: field);
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: field.contextMenuAnchors,
      buttonItems: [
        for (final item in field.contextMenuButtonItems)
          item.type == ContextMenuButtonType.paste
              ? item.copyWith(
                  onPressed: () =>
                      unawaited(_paste(SelectionChangedCause.toolbar)),
                )
              : item,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: _onFocusChange,
    child: Actions(
      actions: {
        PasteTextIntent: CallbackAction<PasteTextIntent>(
          onInvoke: (intent) => _paste(intent.cause),
        ),
      },
      child: Builder(builder: (context) => widget.builder(context, _menu)),
    ),
  );
}
