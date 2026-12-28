import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../browser_menu.dart';
import 'menu.dart';
import 'menu_press.dart';
import 'popover.dart';

/// Opens a [Menu] of [entries] where [child] is right-clicked, or where a
/// finger long-presses it: a context menu, as Radix's `ContextMenu` and Ant's
/// `contextMenu` trigger. The menu opens below the point and lined up with
/// it, flipping above it or shifting in from the window's edges where it
/// does not fit. On a Mac, Control and a click is a right-click too, and no
/// click for [child].
///
/// **Keyboard.** Shift+F10 or the context-menu key opens it while focus is
/// inside [child], below the focused control's start corner, on its first
/// item; the menu's own keys are [Menu]'s. Escape closes it and hands focus
/// back to what held it, as does choosing an item. Every other key, the
/// arrows included, is left to [child] and what holds it, such as a list
/// moving between its rows.
///
/// A text field in [child] keeps its own menu, and so does text with a
/// selection area of its own, such as a `LogView`'s: the browser's, on the
/// web. There the region's opens in place of the browser's own context menu,
/// which still opens everywhere else, and over an HTML element in [child].
class const ContextMenuRegion({
  super.key,

  /// Builds the menu's entries each time it opens, below the region: a
  /// region per row of a long list costs nothing until its menu opens, and
  /// the entries can reflect the state at that moment.
  ///
  /// Called at a right-click and at the menu key too, outside any build, to
  /// know whether there are any: with none, no menu opens, and a right-click
  /// is left to [child] and the browser.
  required final List<MenuEntry> Function(BuildContext context) entries,
  required final Widget child,

  /// Whether the region opens its menu. A disabled one leaves the pointer
  /// and the keys to [child], and the browser's context menu too.
  final bool enabled = true,
  final double minWidth = 180,
  final double maxWidth = 320,

  /// Called as the menu opens (true) and closes (false), so the host can
  /// mark what it acts on while it is open — the row a table's menu was
  /// opened on, tinted as selected — as Radix's `data-state="open"` on the
  /// trigger.
  final ValueChanged<bool>? onOpenChanged,
}) extends StatefulWidget {
  @override
  State<ContextMenuRegion> createState() => _ContextMenuRegionState();
}

class _ContextMenuRegionState extends State<ContextMenuRegion> {
  /// How far below the point the menu opens: clear of the pointer's tip, as
  /// Radix's context menu stands 2px off it.
  static const _gap = 2.0;

  PopoverController? _menu;
  FocusNode? _returnTo;

  @override
  void didUpdateWidget(ContextMenuRegion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.enabled) _menu?.close();
      });
    }
  }

  /// Whether there is a menu to open now.
  bool _hasMenu() =>
      widget.enabled && _menu != null && widget.entries(context).isNotEmpty;

  void _openAt(Offset position) {
    if (!_hasMenu()) return;
    _returnTo = FocusManager.instance.primaryFocus;
    _menu!.openAt(position & Size.zero);
    browserMenuReplaced();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final opens =
        key == LogicalKeyboardKey.contextMenu ||
        (key == LogicalKeyboardKey.f10 &&
            keyboard.isShiftPressed &&
            !keyboard.isControlPressed &&
            !keyboard.isAltPressed &&
            !keyboard.isMetaPressed);
    if (!opens || !_hasMenu()) return KeyEventResult.ignored;

    final menu = _menu!;
    final focused = FocusManager.instance.primaryFocus;
    _returnTo = focused;
    final box = focused?.context?.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty) {
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final rtl = Directionality.of(context) == TextDirection.rtl;
      menu.openAt((rtl ? rect.bottomRight : rect.bottomLeft) & Size.zero);
    } else {
      menu.open();
    }
    browserMenuReplaced();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: MenuPress(
        onOpen: widget.enabled ? _openAt : null,
        opens: _hasMenu,
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            widget.child,
            // The menu's anchor lies over the child rather than around
            // it: the child's keys reach what holds the region without
            // passing the anchor's own, and a tap on the child is
            // outside the open menu, which closes it.
            Positioned.fill(
              child: Menu.region(
                entries: widget.entries,
                returnFocus: () => _returnTo,
                gap: _gap,
                minWidth: widget.minWidth,
                maxWidth: widget.maxWidth,
                onOpenChanged: widget.onOpenChanged,
                builder: (context, c) {
                  _menu = c;
                  return const SizedBox.expand();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
