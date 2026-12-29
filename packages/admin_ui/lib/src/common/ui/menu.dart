/// @docImport 'button.dart';
/// @docImport 'context_menu.dart';
/// @docImport 'listbox.dart';
/// @docImport '../../theme/typography.dart';
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../fuzzy.dart';
import 'input_decoration.dart';
import 'kept_selection.dart';
import 'listbox.dart';
import 'menu_press.dart';
import 'popover.dart';
import 'popover_menu.dart';
import 'tappable.dart';

/// One entry in a [Menu]: a [MenuItem], a [MenuCheckboxItem], a
/// [MenuSubmenu], a [MenuDivider], or a [MenuHeader].
sealed class const MenuEntry();

/// A selectable row. A null [onSelect] renders it disabled; [danger] tints it
/// red for destructive actions; [shortcut] shows a muted hint at the end, read
/// left to right in either direction.
///
/// Set [uri] to render the row as a real link (an `<a>` on web): it then
/// supports the browser's native middle-click / ⌘-click / right-click ("open in
/// new tab", "open in split view"). Left click follows the link — opening a new
/// tab when [target] is [LinkTarget.blank] — and still closes the menu;
/// [onSelect] is ignored when [uri] is set.
class const MenuItem(
  final String label, {

  /// The key of the row built for this item, to find it by in a test.
  final Key? key,

  /// A second, muted line under [label] saying what the item does, as M3's
  /// supporting text and Fluent's secondary content. It wraps rather than
  /// widening the menu past its maximum width.
  final String? description,
  final IconData? icon,

  /// An icon that is not an [IconData], such as an SVG glyph, shown in place
  /// of [icon]. It is drawn in the row's [IconTheme], whose size and colour
  /// follow the highlight as [icon]'s do: a glyph that reads its colour from
  /// there matches the other rows.
  final Widget? iconWidget,

  /// The colour this item stands for, such as a highlight's: a small filled
  /// square in place of [icon], outlined so a fill near the menu's own colour
  /// still shows.
  final Color? swatch,
  final String? shortcut,

  /// Called when the item is chosen, after the menu closes.
  final VoidCallback? onSelect,
  final bool danger = false,
  final Uri? uri,
  final LinkTarget target = LinkTarget.defaultTarget,

  /// Makes the item one choice of a single-select group, a menu radio item,
  /// and marks the chosen one with a trailing check. Null, it is a plain
  /// action.
  final bool? checked,

  /// Other words a [Menu.search] finds the item by, besides its label:
  /// "h2" for Heading 2, "copy" for Duplicate.
  final List<String> keywords = const [],
}) extends MenuEntry {
  bool get _enabled => uri != null || onSelect != null;
}

/// A row that turns an option on or off, as Radix's `CheckboxItem`: a check
/// at its end shows [checked], in the column a radio [MenuItem] marks its
/// choice in, and choosing the row calls [onChanged] with the other value.
/// A null [onChanged] renders it disabled.
///
/// Choosing it closes the menu, then calls [onChanged]. With [keepOpen] the
/// menu stays open on it instead, for a menu that toggles several options
/// in a row, such as the columns a table shows; the host rebuilds it with
/// the new [checked].
class const MenuCheckboxItem(
  final String label, {

  /// The key of the row built for this item, to find it by in a test.
  final Key? key,
  required final bool checked,
  required final ValueChanged<bool>? onChanged,
  final IconData? icon,
  final String? shortcut,

  /// A second, muted line under [label], as [MenuItem.description].
  final String? description,
  final bool keepOpen = false,

  /// Other words a [Menu.search] finds the item by, as
  /// [MenuItem.keywords].
  final List<String> keywords = const [],
}) extends MenuEntry;

/// A row that opens a nested menu of [entries] beside it, as Radix's `Sub`
/// and M3's cascading menus. The row ends in a chevron toward its end side,
/// where the menu opens with its first row level with this one; it opens on
/// the start side instead when the end has no room, and over the menu when
/// neither side has.
///
/// Resting the pointer on the row opens it, and moving on to another row
/// closes it after a short grace, so a diagonal move into it does not. A
/// click opens it, or closes one a click opened. From the keyboard, →
/// (← in a right-to-left app), Enter or Space opens it on its first item,
/// and ← (→) or Escape closes it back to the row. Choosing an item in it
/// closes every level. A submenu that is not [enabled], or has no entries,
/// is skipped by the arrow keys but still announced, as disabled.
class const MenuSubmenu(
  final String label, {

  /// The key of the row that opens this submenu, to find it by in a test.
  final Key? key,
  final IconData? icon,

  /// A second, muted line under [label], as [MenuItem.description].
  final String? description,
  required final List<MenuEntry> entries,
  final bool enabled = true,

  /// Other words a [Menu.search] finds the submenu's items by, as its
  /// [label] does: "convert" for the items of Turn into.
  final List<String> keywords = const [],
}) extends MenuEntry;

/// A hairline separating groups of items.
class const MenuDivider() extends MenuEntry;

/// A caption labelling a group of items, cased by the theme: in small
/// capitals where its type spec sets [AdminTypeSpec.uppercaseLabels], as
/// Iris does, and otherwise in sentence case, a muted caption as shadcn's
/// `DropdownMenuLabel`, Ant's group title and Fluent's `MenuGroupHeader` are.
/// Screen readers get the label as written. A [Listbox]'s group headings
/// look the same.
class const MenuHeader(final String label) extends MenuEntry;

/// The search box that heads a [Menu]; see [Menu.search].
class const MenuSearch({
  /// The box's placeholder: the kit's "Search…" when null.
  final String? hint,
});

/// The rows a menu's keys and pointer move between, and what they show.
extension on MenuEntry {
  /// The row's label; null for a divider or a header, which take no focus.
  String? get _rowLabel => switch (this) {
    MenuItem(:final label) ||
    MenuCheckboxItem(:final label) ||
    MenuSubmenu(:final label) => label,
    MenuDivider() || MenuHeader() => null,
  };

  bool get _rowEnabled => switch (this) {
    final MenuItem item => item._enabled,
    final MenuCheckboxItem item => item.onChanged != null,
    final MenuSubmenu submenu => submenu.enabled && submenu.entries.isNotEmpty,
    MenuDivider() || MenuHeader() => false,
  };
}

/// A dropdown action menu anchored to a trigger.
///
/// The [builder] supplies the trigger and is handed the [PopoverController] so it
/// can toggle the menu (typically an [Button] with `onPressed: c.toggle`).
/// Selecting an item closes the menu, then fires its callback.
///
/// **Keyboard**, as a WAI-ARIA menu button: Enter, Space or ↓ on the trigger
/// opens the menu on its first enabled item (↑ on its last); a pointer open
/// focuses the menu itself, so the keys work from there too. ↑/↓ move
/// between enabled items and wrap, Home/End jump to the ends, and typing
/// jumps to the next item starting with the typed letters. Enter or Space
/// runs the item. Escape closes the menu and returns focus to the trigger;
/// Tab and Shift+Tab close it and move on from the trigger. Disabled items
/// are skipped but still announced, as disabled. Each [MenuSubmenu] level
/// keeps these keys to itself; see there for the ones that open and close
/// it.
///
/// The pointer and the keyboard share one highlight: moving the pointer onto
/// an item focuses it, so the next arrow key continues from there.
///
/// Where any row of a menu carries an icon or a swatch, the rows without one
/// keep its place empty, so the labels line up in one column.
///
/// A [header] heads the open menu with content of its own, such as the
/// signed-in account above its actions: it takes no focus, and the keys and
/// the screen reader's menu start at the first entry under it.
///
/// [PopoverController.openAt] opens the menu around a rect instead of its
/// trigger, such as a text caret, for a menu a shortcut opens: [builder]
/// may then return an empty box that only holds the menu's place, and the
/// host takes focus back in [onOpenChanged].
///
/// A [search] box heads a menu whose items are many or nested, as a text
/// editor's block menu: see there.
class Menu extends StatefulWidget {
  final List<MenuEntry> entries;

  /// Heads the menu with a search box, as a text editor's block menu, which
  /// takes focus as the menu opens.
  ///
  /// With the box empty, the menu is its [entries], submenus and all: ↓ and
  /// ↑ move from the box to the first and the last item, and from there the
  /// keys are any menu's. A letter typed on an item, at any level, goes to
  /// the box, where a menu without one jumps to the item it starts.
  ///
  /// With text in the box, the menu is the items of every level that match
  /// it, best first: a match on an item's label ranks above one on its
  /// `keywords`, and that above one on the label or keywords of a submenu it
  /// sits in. A match inside a submenu says which, in place of its
  /// description: Heading 2 under "Turn into", or "Format › Turn into" two
  /// levels down. Focus stays in the box: ↑ and ↓ move the
  /// highlight over the matches, Home and End stay the text's, Enter chooses
  /// the highlighted one, and the pointer moves the highlight too. The menu
  /// keeps the width it opened with, so it does not resize as the text
  /// changes, and says so when nothing matches.
  final MenuSearch? search;

  /// Shown above the entries, in the menu's padding, and parted from them by
  /// a divider. Not an item: the arrow keys and typeahead never reach it.
  final Widget? header;
  final Widget Function(BuildContext context, PopoverController controller)
  builder;
  final PopoverSide side;
  final PopoverAlign align;

  /// Gap between the trigger and the menu — see [Popover.gap].
  final double gap;

  final double minWidth;
  final double maxWidth;

  /// Whether focus leaving the open menu closes it — see
  /// [Popover.closeOnFocusOut].
  final bool closeOnFocusOut;

  /// Called as the menu opens (true) and closes (false) — see
  /// [Popover.onOpenChanged].
  final ValueChanged<bool>? onOpenChanged;

  final List<MenuEntry> Function(BuildContext context)? _entriesOf;
  final FocusNode? Function()? _returnFocus;

  const Menu({
    super.key,
    required this.entries,
    required this.builder,
    this.search,
    this.header,
    this.side = PopoverSide.bottom,
    this.align = PopoverAlign.start,
    this.gap = 6,
    this.minWidth = 180,
    this.maxWidth = 320,
    this.closeOnFocusOut = true,
    this.onOpenChanged,
  }) : _entriesOf = null,
       _returnFocus = null;

  /// The menu a [ContextMenuRegion] opens at a point, with no trigger of its
  /// own: [entries] builds its entries each time it builds open, ↑ and ↓ on
  /// its anchor do not open it, and Escape and Tab hand focus back to, or
  /// move on from, [returnFocus] — what held focus as it opened.
  @internal
  const Menu.region({
    super.key,
    required List<MenuEntry> Function(BuildContext context) entries,
    required this.builder,
    required this._returnFocus,
    this.gap = 6,
    this.minWidth = 180,
    this.maxWidth = 320,
    this.onOpenChanged,
  }) : entries = const [],
       search = null,
       header = null,
       side = PopoverSide.bottom,
       align = PopoverAlign.start,
       closeOnFocusOut = true,
       _entriesOf = entries;

  /// Renders one [MenuEntry] row — shared with popovers that mix entries with
  /// non-menu content (an overflow popover with a form in it). Outside a
  /// [Menu] an item is a plain focusable button, with no arrow-key model of
  /// its own, and a [MenuSubmenu] opens its menu on a tap or on Enter.
  ///
  /// Pass [iconColumn] when another row of the same surface carries an icon or
  /// a swatch: a row without one then keeps its place empty, so the labels
  /// line up, as in a [Menu].
  static Widget entry(
    BuildContext context,
    MenuEntry entry,
    PopoverController controller, {
    bool iconColumn = false,
  }) {
    return switch (entry) {
      MenuItem() || MenuCheckboxItem() || MenuSubmenu() => _MenuRow(
        entry: entry,
        iconColumn: iconColumn,
        tree: _MenuTree(
          close: controller.close,
          tabOut: (_) => controller.close(),
          minWidth: 180,
          maxWidth: 320,
        ),
      ),
      MenuDivider() => const _MenuDividerRow(),
      MenuHeader(:final label) => MenuGroupLabel(
        label,
        inset: PopoverMenuSurface.rowInset(context) + AdminSpacing.md,
      ),
    };
  }

  @override
  State<Menu> createState() => _MenuState();
}

class _MenuState extends State<Menu> {
  final _anchorNode = FocusNode(
    debugLabel: 'Menu trigger',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// Set by ↑ on the closed trigger, so the menu opens on its last item.
  bool _openOnLast = false;

  /// The search box's way in from every level of the open menu.
  final _searchHook = _SearchHook();

  @override
  void dispose() {
    _anchorNode.dispose();
    super.dispose();
  }

  KeyEventResult _onTriggerKey(PopoverController c, KeyEvent event) {
    if (event is! KeyDownEvent || widget._entriesOf != null) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.arrowDown &&
        key != LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }
    if (c.isOpen) return KeyEventResult.ignored;
    _openOnLast = key == LogicalKeyboardKey.arrowUp;
    c.open();
    return KeyEventResult.handled;
  }

  /// What held focus as the region's menu opened, if it can take it back.
  FocusNode? get _returnNode {
    final node = widget._returnFocus?.call();
    if (node == null || node is FocusScopeNode || node.context == null) {
      return null;
    }
    return node;
  }

  /// Tab out of the open menu: close it, then move on from the trigger (a
  /// region's menu, from what held focus as it opened) once the menu has
  /// left the tree, so traversal never lands on a closing item.
  void _tabOut(PopoverController c, {required bool forward}) {
    final from = _returnNode;
    c.close();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nodes = _anchorNode.traversalDescendants.toList();
      final trigger =
          from ??
          nodes
              .where((node) => !node.ancestors.any(nodes.contains))
              .firstOrNull;
      if (trigger == null) return;
      forward ? trigger.nextFocus() : trigger.previousFocus();
    });
  }

  /// Escape in a region's menu: close it and hand focus back to what held
  /// it as the menu opened.
  void _escape(PopoverController c) {
    final back = _returnNode;
    c.close();
    back?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Popover(
      side: widget.side,
      align: widget.align,
      gap: widget.gap,
      closeOnFocusOut: widget.closeOnFocusOut,
      onOpenChanged: widget.onOpenChanged,
      anchor: (context, c) => Focus(
        focusNode: _anchorNode,
        includeSemantics: false,
        onKeyEvent: (_, event) => _onTriggerKey(c, event),
        child: widget.builder(context, c),
      ),
      content: (context, c) {
        final last = _openOnLast;
        _openOnLast = false;
        return _MenuPanel(
          entries: widget._entriesOf?.call(context) ?? widget.entries,
          header: widget.header,
          search: widget.search,
          controller: c,
          tree: _MenuTree(
            close: c.close,
            tabOut: (forward) => _tabOut(c, forward: forward),
            minWidth: widget.minWidth,
            maxWidth: widget.maxWidth,
            search: widget.search == null ? null : _searchHook,
          ),
          startOnLast: last,
          onEscape: widget._returnFocus == null ? null : () => _escape(c),
        );
      },
    );
  }
}

/// What every level of one open menu shares.
class const _MenuTree({
  /// Closes every level.
  required final VoidCallback close,

  /// Closes every level and moves focus on from the trigger: forward when
  /// true, back when false.
  required final ValueChanged<bool> tabOut,
  required final double minWidth,
  required final double maxWidth,

  /// A searchable menu's box, for every level to type into.
  final _SearchHook? search,
});

/// A searchable menu's way into its box from any level: a letter typed on
/// an item of a submenu goes there too.
class _SearchHook {
  /// Moves focus to the box and adds [char] to its text; set while the
  /// menu's first level is open.
  ValueChanged<String>? type;
}

/// An item a [Menu.search] found, and the labels of the submenus it sits
/// in, outermost first.
class const _Match(final MenuEntry entry, final List<String> path);

/// The items of every level of [entries] that [query] matches, best first:
/// a match on an item's label above one on its keywords, and that above one
/// on a submenu it sits in, as the insert picker ranks its entries. Ties
/// keep the menu's order.
List<_Match> _matchesFor(String query, List<MenuEntry> entries) {
  int? best(Iterable<String> texts, int boost) {
    int? top;
    for (final text in texts) {
      final match = fuzzyMatch(query, text);
      if (match != null && (top == null || match.score + boost > top)) {
        top = match.score + boost;
      }
    }
    return top;
  }

  int? higher(int? a, int? b) => a == null || (b != null && b > a) ? b : a;

  final found = <(int, int, _Match)>[];
  void walk(List<MenuEntry> entries, List<String> path, int? under) {
    for (final entry in entries) {
      switch (entry) {
        case MenuSubmenu(:final label, :final keywords, :final entries):
          if (!entry.enabled) continue;
          walk(entries, [
            ...path,
            label,
          ], higher(under, best([label, ...keywords], 0)));
        case MenuItem(:final label, :final keywords) ||
            MenuCheckboxItem(:final label, :final keywords):
          final score = higher(
            higher(best([label], 100), best(keywords, 20)),
            under,
          );
          if (score != null) {
            found.add((score, found.length, _Match(entry, path)));
          }
        case MenuDivider() || MenuHeader():
      }
    }
  }

  walk(entries, const [], null);
  found.sort((a, b) => a.$1 == b.$1 ? a.$2.compareTo(b.$2) : b.$1 - a.$1);
  return [for (final (_, _, match) in found) match];
}

/// A panel's handle on one of its [MenuSubmenu] rows: the row's popover once
/// it is built, and the panel it opens.
class _SubmenuLink {
  PopoverController? controller;
  final panel = GlobalKey<_MenuPanelState>();

  /// Whether the pointer resting on the row opened it, rather than a click
  /// or a key: a click then keeps it open instead of closing it.
  bool openedByHover = false;

  bool get isOpen => controller?.isOpen ?? false;

  /// The open submenu's box, in global coordinates.
  Rect? get panelRect {
    final box = panel.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

/// The way from a submenu's row to the open submenu, which the pointer may
/// cross over other rows without closing it, as Radix's pointer grace: the
/// triangle from where the pointer left the row to the submenu's near edge.
class const _PointerGrace(
  final Offset from,
  final Offset top,
  final Offset bottom,
) {
  /// The grace from [exit], where the pointer left the row, to [submenu].
  /// Its tip stands a little behind the exit, so the pointer's next move,
  /// however slight, is inside it.
  factory _PointerGrace.toward(Offset exit, Rect submenu) {
    final right = submenu.center.dx > exit.dx;
    final edge = right ? submenu.left : submenu.right;
    return _PointerGrace(
      exit.translate(right ? -5 : 5, 0),
      Offset(edge, submenu.top),
      Offset(edge, submenu.bottom),
    );
  }

  bool contains(Offset p) {
    double side(Offset a, Offset b) =>
        (b.dx - a.dx) * (p.dy - a.dy) - (b.dy - a.dy) * (p.dx - a.dx);
    final d1 = side(from, top);
    final d2 = side(top, bottom);
    final d3 = side(bottom, from);
    final negative = d1 < 0 || d2 < 0 || d3 < 0;
    final positive = d1 > 0 || d2 > 0 || d3 > 0;
    return !(negative && positive);
  }
}

/// One level of the open menu: the surface, its rows, and the keyboard and
/// pointer model over them.
class const _MenuPanel({
  super.key,
  required final List<MenuEntry> entries,

  /// [Menu.header]; a submenu has none.
  final Widget? header,

  /// [Menu.search]; a submenu has none.
  final MenuSearch? search,

  /// This level's popover.
  required final PopoverController controller,
  required final _MenuTree tree,
  final bool startOnLast = false,

  /// A submenu's panel: ← (→ in a right-to-left app) closes it, and a
  /// pointer open leaves focus on its row in the parent.
  final bool submenu = false,

  /// Called as the pointer enters a submenu's panel, which keeps it open.
  final VoidCallback? onPointerEnter,

  /// Answers Escape in place of the popover, which closes it and focuses its
  /// trigger.
  final VoidCallback? onEscape,
}) extends StatefulWidget {
  @override
  State<_MenuPanel> createState() => _MenuPanelState();
}

class _MenuPanelState extends State<_MenuPanel> {
  static const _typeaheadWindow = Duration(seconds: 1);

  /// How long the pointer rests on a submenu's row before it opens, and how
  /// long it may spend over other rows before an open one closes: Radix's
  /// timings, long enough to cross a row on the way in.
  static const _openDelay = Duration(milliseconds: 100);
  static const _closeDelay = Duration(milliseconds: 150);

  final _panelNode = FocusNode(debugLabel: 'Menu', skipTraversal: true);
  final _scroll = ScrollController();

  /// One node per row that takes focus, in order. Kept across rebuilds by
  /// position, so a host rebuilding with a fresh `entries` list leaves the
  /// highlighted item focused.
  final List<FocusNode> _itemNodes = [];

  /// [_itemNodes] laid over the entries; null for dividers and headers.
  List<FocusNode?> _nodes = const [];

  /// One link per [MenuSubmenu] row, kept by position as [_itemNodes] are.
  final List<_SubmenuLink> _submenus = [];

  /// [_submenus] laid over the entries; null for every other entry.
  List<_SubmenuLink?> _links = const [];

  /// Whether the pointer, rather than a key, put the highlight where it is —
  /// so a row the list scrolls away from under a still pointer keeps it.
  bool _pointerDriven = false;

  String _typed = '';
  Timer? _typedReset;

  /// The row under the pointer.
  int? _hovered;
  Timer? _openTimer;
  Timer? _closeTimer;
  _PointerGrace? _grace;

  /// [Menu.search]'s box, on a searchable menu's first level; null on any
  /// other.
  TextEditingController? _searchText;
  FocusNode? _searchNode;

  /// The highlight over [_matches], which the box's keys move.
  ListboxController? _highlight;

  /// The box's text, trimmed, as last matched.
  String _query = '';
  List<_Match> _matches = const [];
  List<GlobalKey<_MenuRowState>> _matchRows = const [];
  int? _announced;

  /// The panel's content, measured as it opens: a search keeps its width.
  final _content = GlobalKey();
  double? _width;

  bool get _searching => _query.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _syncNodes();
    if (widget.search != null) {
      _searchText = TextEditingController()..addListener(_onSearchText);
      _searchNode = FocusNode(debugLabel: 'Menu search');
      _highlight = ListboxController(onActivate: _choose)
        ..addListener(_onHighlight);
      widget.tree.search?.type = _typeIntoSearch;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_searchNode case final box?) {
        final content = _content.currentContext?.findRenderObject();
        if (content is RenderBox && content.hasSize) {
          setState(() => _width = content.size.width);
        }
        box.requestFocus();
        return;
      }
      final enabled = _enabledIndexes;
      if (Popover.openedByKeyboard(context) && enabled.isNotEmpty) {
        _focusItem(widget.startOnLast ? enabled.last : enabled.first);
      } else if (!widget.submenu) {
        _panelNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(_MenuPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNodes();
    if (_searching && widget.entries != oldWidget.entries) {
      _match(keepHighlight: true);
    }
  }

  @override
  void dispose() {
    final hook = widget.tree.search;
    if (hook != null && hook.type == _typeIntoSearch) hook.type = null;
    _searchText?.dispose();
    _searchNode?.dispose();
    _highlight?.dispose();
    _typedReset?.cancel();
    _openTimer?.cancel();
    _closeTimer?.cancel();
    _panelNode.dispose();
    _scroll.dispose();
    for (final node in _itemNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncNodes() {
    final entries = widget.entries;
    final rows = entries.where((entry) => entry._rowLabel != null).length;
    while (_itemNodes.length > rows) {
      // The row it served unmounts in the coming build, still holding it.
      final node = _itemNodes.removeLast();
      WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
    }
    while (_itemNodes.length < rows) {
      _itemNodes.add(FocusNode());
    }
    final submenus = entries.whereType<MenuSubmenu>().length;
    if (_submenus.length > submenus) _submenus.length = submenus;
    while (_submenus.length < submenus) {
      _submenus.add(_SubmenuLink());
    }
    var k = 0;
    var s = 0;
    _nodes = [
      for (final entry in entries)
        if (entry._rowLabel case final label?)
          (_itemNodes[k++]..debugLabel = label)
        else
          null,
    ];
    _links = [
      for (final entry in entries)
        if (entry is MenuSubmenu) _submenus[s++] else null,
    ];
  }

  List<int> get _enabledIndexes => [
    for (var i = 0; i < widget.entries.length; i++)
      if (widget.entries[i]._rowEnabled) i,
  ];

  int? get _focusedIndex {
    for (var i = 0; i < _nodes.length; i++) {
      if (_nodes[i]?.hasFocus ?? false) return i;
    }
    return null;
  }

  /// The row whose submenu is open.
  int? get _openSubmenu {
    for (var i = 0; i < _links.length; i++) {
      if (_links[i]?.isOpen ?? false) return i;
    }
    return null;
  }

  void _focusItem(int index, {bool pointer = false}) {
    final node = _nodes[index];
    if (node == null) return;
    // The keyboard moving on closes a submenu at once; the pointer gives it
    // a grace, see [_onPointerMove].
    if (!pointer) _closeSubmenus(except: index);
    _pointerDriven = pointer;
    node.requestFocus();
    final itemContext = node.context;
    if (!pointer && itemContext != null) {
      Scrollable.ensureVisible(
        itemContext,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        itemContext,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    }
  }

  /// Focuses the first enabled row, as a submenu opened from the keyboard.
  void _focusFirst() {
    final enabled = _enabledIndexes;
    if (enabled.isNotEmpty) _focusItem(enabled.first);
  }

  void _move(int delta) {
    final enabled = _enabledIndexes;
    if (enabled.isEmpty) return;
    final at = enabled.indexOf(_focusedIndex ?? -1);
    final next = at < 0
        ? (delta > 0 ? 0 : enabled.length - 1)
        : (at + delta) % enabled.length;
    _focusItem(enabled[next]);
  }

  /// Radix's typeahead: letters typed within a second of each other build a
  /// prefix; a repeated single letter cycles through the items starting with
  /// it.
  void _typeahead(String char) {
    _typedReset?.cancel();
    _typedReset = Timer(_typeaheadWindow, () => _typed = '');
    _typed += char.toLowerCase();
    final repeated = _typed.split('').every((c) => c == _typed[0]);
    final search = repeated ? _typed[0] : _typed;

    final enabled = _enabledIndexes;
    if (enabled.isEmpty) return;
    final current = _focusedIndex;
    final start = current == null ? 0 : enabled.indexOf(current);
    final order = [
      for (var k = 0; k < enabled.length; k++)
        enabled[(start + k) % enabled.length],
    ];
    if (search.length == 1 && current != null) order.remove(current);
    for (final i in order) {
      final label = widget.entries[i]._rowLabel!;
      if (label.toLowerCase().startsWith(search)) {
        if (i != current) _focusItem(i);
        return;
      }
    }
  }

  /// Opens the submenu of the row at [index], closing any other; from the
  /// keyboard, with [focusFirst], on its first item.
  void _openSubmenuAt(
    int index, {
    bool focusFirst = false,
    bool hover = false,
  }) {
    _openTimer?.cancel();
    _closeTimer?.cancel();
    _grace = null;
    _closeSubmenus(except: index);
    final link = _links[index]!;
    if (link.isOpen) {
      if (!hover) link.openedByHover = false;
      if (focusFirst) link.panel.currentState?._focusFirst();
      return;
    }
    link.openedByHover = hover;
    // Opened while the key is down, the submenu focuses its first item.
    link.controller?.open();
  }

  /// A click on a submenu's row: opens it, or closes one a click opened.
  void _clickSubmenu(int index) {
    final link = _links[index]!;
    if (!link.isOpen || link.openedByHover) {
      _openSubmenuAt(index);
    } else {
      link.controller?.close();
    }
  }

  void _closeSubmenus({int? except}) {
    _closeTimer?.cancel();
    for (var i = 0; i < _links.length; i++) {
      final link = _links[i];
      if (i != except && link != null && link.isOpen) {
        link.controller?.close();
      }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // A key an open submenu left alone is not this level's to answer.
    final primary = FocusManager.instance.primaryFocus;
    if (primary != _panelNode && !_itemNodes.contains(primary)) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final down = event is KeyDownEvent;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final inward = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final outward = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    if (key == LogicalKeyboardKey.arrowDown) {
      _move(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _move(-1);
      return KeyEventResult.handled;
    }
    if (key == inward ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      final focused = _focusedIndex;
      if (focused != null && _links[focused] != null) {
        if (down) _openSubmenuAt(focused, focusFirst: true);
        return KeyEventResult.handled;
      }
      // Enter and Space run the row itself.
      return key == inward ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (key == outward) {
      // A menu has no neighbour to move to: the key is spent here rather
      // than moving focus out of it.
      if (down && widget.submenu) Popover.dismiss(context);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && widget.onEscape != null) {
      if (down) widget.onEscape!();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end) {
      final enabled = _enabledIndexes;
      if (enabled.isNotEmpty) {
        _focusItem(
          key == LogicalKeyboardKey.home ? enabled.first : enabled.last,
        );
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab) {
      if (down) {
        widget.tree.tabOut(!HardwareKeyboard.instance.isShiftPressed);
      }
      return KeyEventResult.handled;
    }
    final keyboard = HardwareKeyboard.instance;
    final char = event.character;
    if (char != null &&
        char.length == 1 &&
        char.trim().isNotEmpty &&
        !keyboard.isControlPressed &&
        !keyboard.isMetaPressed &&
        !keyboard.isAltPressed) {
      if (widget.tree.search?.type case final type?) {
        type(char);
      } else {
        _typeahead(char);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// The search box's keys. Empty, ↓ and ↑ move into the rows; with text,
  /// they move the highlight over the matches, and Enter chooses the
  /// highlighted one.
  KeyEventResult _onSearchKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (key == LogicalKeyboardKey.tab) {
      if (event is KeyDownEvent) {
        widget.tree.tabOut(!HardwareKeyboard.instance.isShiftPressed);
      }
      return KeyEventResult.handled;
    }
    // The keys are an input method's while it composes a word.
    if (_searchText!.value.isComposingRangeValid) return KeyEventResult.ignored;
    // The text's, as in any field.
    if (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end) {
      return KeyEventResult.ignored;
    }
    if (!_searching) {
      if (key == LogicalKeyboardKey.arrowDown) {
        _move(1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        _move(-1);
        return KeyEventResult.handled;
      }
      // Nothing to choose: Enter stays in the box.
      return enter ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    final result = _highlight!.handleKey(event, textInput: true);
    return enter ? KeyEventResult.handled : result;
  }

  /// A letter typed on an item, at any level: the box takes focus, and the
  /// letter.
  void _typeIntoSearch(String char) {
    _closeSubmenus();
    _searchNode!.requestFocus();
    final text = _searchText!.text + char;
    _searchText!.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onSearchText() {
    final query = _searchText!.text.trim();
    // The caret moving changes the value, not the query.
    if (query == _query) return;
    _query = query;
    _closeSubmenus();
    _match(keepHighlight: false);
  }

  /// Matches the box's text against the entries again: as it changes, from
  /// the best match; as the entries change, from where the highlight is.
  void _match({required bool keepHighlight}) {
    final matches = _searching
        ? _matchesFor(_query, widget.entries)
        : const <_Match>[];
    setState(() {
      _matches = matches;
      _matchRows = [for (final _ in matches) GlobalKey<_MenuRowState>()];
    });
    String labelOf(int index) => matches[index].entry._rowLabel!;
    bool enabledOf(int index) => matches[index].entry._rowEnabled;
    if (keepHighlight) {
      _highlight!.update(
        matches.length,
        labelOf: labelOf,
        enabledOf: enabledOf,
      );
    } else {
      _announced = null;
      _highlight!.reset(matches.length, labelOf: labelOf, enabledOf: enabledOf);
    }
  }

  void _onHighlight() {
    setState(() {});
    final highlight = _highlight!;
    final index = highlight.highlighted;
    if (index == null || !highlight.highlightFromKeyboard) return;
    final row = _matchRows[index].currentContext;
    if (row != null) {
      Scrollable.ensureVisible(
        row,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        row,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    }
    // Focus stays in the box: the screen reader hears where the highlight
    // went, as a listbox's does.
    if (index != _announced && SemanticsBinding.instance.semanticsEnabled) {
      _announced = index;
      SemanticsService.sendAnnouncement(
        View.of(context),
        context.adminL10n.inputs.optionOf(
          _matches[index].entry._rowLabel!,
          index + 1,
          _matches.length,
        ),
        Directionality.of(context),
      );
    }
  }

  /// Enter on a match: what a tap on its row does.
  void _choose(int index) => _matchRows[index].currentState?._choose();

  /// [_onKey] for a submenu's row, which answers before the popover it
  /// anchors, whose own keys would take the arrows and Escape: Escape
  /// closes this level, as it would from any other row.
  KeyEventResult _onSubmenuRowKey(FocusNode node, KeyEvent event) {
    final result = _onKey(node, event);
    if (result != KeyEventResult.ignored ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return result;
    }
    Popover.dismiss(context);
    return KeyEventResult.handled;
  }

  /// The pointer moving over the row at [index]. With another row's submenu
  /// open, that submenu closes after [_closeDelay] unless the pointer
  /// reaches it first, and the highlight stays on its row while the pointer
  /// is on the way there.
  void _onPointerMove(int index, Offset position) {
    _hovered = index;
    final open = _openSubmenu;
    if (open != null && open != index) {
      _closeAfterGrace();
      if (_grace?.contains(position) ?? false) return;
    } else if (open == index) {
      _closeTimer?.cancel();
    }
    _grace = null;
    _hover(index);
  }

  /// Highlights the row at [index] under the pointer, and a submenu's row
  /// opens its submenu once the pointer has rested on it for [_openDelay].
  void _hover(int index) {
    if (widget.entries[index]._rowEnabled) {
      if (!(_nodes[index]?.hasPrimaryFocus ?? false)) {
        _focusItem(index, pointer: true);
      }
      final link = _links[index];
      if (link != null && !link.isOpen && !(_openTimer?.isActive ?? false)) {
        _openTimer = Timer(_openDelay, () {
          if (mounted && _hovered == index) {
            _openSubmenuAt(index, hover: true);
          }
        });
      }
    } else if (_focusedIndex != null) {
      _pointerDriven = true;
      _panelNode.requestFocus();
    }
  }

  void _onPointerExit(int index, Offset position) {
    if (_hovered == index) _hovered = null;
    _openTimer?.cancel();
    final link = _links[index];
    if (link != null && link.isOpen) {
      // On its way into the submenu: the row keeps the highlight, and the
      // keys, until the pointer settles elsewhere.
      if (link.panelRect case final submenu?) {
        _grace = _PointerGrace.toward(position, submenu);
      }
      return;
    }
    if (_pointerDriven && (_nodes[index]?.hasFocus ?? false)) {
      _panelNode.requestFocus();
    }
  }

  void _onSubmenuEntered() {
    _closeTimer?.cancel();
    _grace = null;
  }

  void _closeAfterGrace() {
    if (_closeTimer?.isActive ?? false) return;
    _closeTimer = Timer(_closeDelay, () {
      if (!mounted) return;
      _grace = null;
      final open = _openSubmenu;
      final hovered = _hovered;
      if (open == null || open == hovered) return;
      _links[open]!.controller?.close();
      if (hovered != null) _hover(hovered);
    });
  }

  @override
  Widget build(BuildContext context) {
    final entries = _searching
        ? [for (final match in _matches) match.entry]
        : widget.entries;
    final inset = PopoverMenuSurface.rowInset(context);
    final iconColumn = entries.any(
      (entry) => switch (entry) {
        MenuItem(:final icon, :final iconWidget, :final swatch) =>
          icon != null || iconWidget != null || swatch != null,
        MenuCheckboxItem(:final icon) ||
        MenuSubmenu(:final icon) => icon != null,
        MenuDivider() || MenuHeader() => false,
      },
    );
    Widget list;
    if (!_searching) {
      list = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gap(inset),
          for (var i = 0; i < entries.length; i++)
            if (_nodes[i] != null)
              _MenuRow(
                entry: entries[i],
                tree: widget.tree,
                focusNode: _nodes[i],
                onPointerMove: (position) => _onPointerMove(i, position),
                onPointerExit: (position) => _onPointerExit(i, position),
                submenu: _links[i],
                onSubmenuClick: () => _clickSubmenu(i),
                onSubmenuEntered: _onSubmenuEntered,
                onSubmenuKey: _onSubmenuRowKey,
                iconColumn: iconColumn,
              )
            else
              Menu.entry(context, entries[i], widget.controller),
          Gap(inset),
        ],
      );
    } else if (_matches.isEmpty) {
      list = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: inset + AdminSpacing.md,
          vertical: inset + AdminSpacing.xs,
        ),
        child: Text(
          context.adminL10n.display.nothingMatches(_query),
          style: context.type.body.copyWith(
            color: context.colors.foregroundMuted,
          ),
        ),
      );
    } else {
      final highlighted = _highlight!.highlighted;
      list = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gap(inset),
          for (var i = 0; i < _matches.length; i++)
            _MenuRow(
              key: _matchRows[i],
              entry: _matches[i].entry,
              tree: widget.tree,
              highlighted: i == highlighted,
              path: _matches[i].path.isEmpty
                  ? null
                  : _matches[i].path.join(' › '),
              onPointerMove: (_) => _highlight!.highlight(i),
              iconColumn: iconColumn,
            ),
          Gap(inset),
        ],
      );
    }
    if (entries.isNotEmpty) {
      list = Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.menu,
        child: list,
      );
    }
    if (widget.header case final header?) {
      list = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Its text level with the rows' labels, and as much farther from
          // the top corners as the rows are from the sides.
          Padding(
            padding: EdgeInsets.fromLTRB(
              inset + AdminSpacing.md,
              inset + AdminSpacing.xs,
              inset + AdminSpacing.md,
              AdminSpacing.sm,
            ),
            child: header,
          ),
          if (entries.isNotEmpty) const _MenuDividerRow(),
          list,
        ],
      );
    }
    // A menu capped short of its rows keeps its scrollbar showing, so the
    // rows below the cap are not a secret.
    Widget body = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: SingleChildScrollView(controller: _scroll, child: list),
      ),
    );
    if (_searchText != null) {
      // The box stays put above the rows as they scroll.
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _searchBox(context, inset),
          Flexible(child: body),
        ],
      );
    }
    Widget panel = PopoverMenuSurface(
      width: _width,
      minWidth: widget.tree.minWidth,
      maxWidth: widget.tree.maxWidth,
      fitAvailableHeight: true,
      leastHeight: (_searchText == null ? 3 : 5) * context.sizes.medium,
      child: KeyedSubtree(
        key: _content,
        child: Focus(focusNode: _panelNode, onKeyEvent: _onKey, child: body),
      ),
    );
    if (widget.onPointerEnter case final onEnter?) {
      // Opaque, so the popover's tap region around the panel counts a press
      // on it as inside the menu, and a level it lies over gets no pointer.
      panel = MouseRegion(onEnter: (_) => onEnter(), child: panel);
    }
    return panel;
  }

  /// The search box, as far from the side as the rows' highlights, or
  /// farther where its corners need it.
  Widget _searchBox(BuildContext context, double rowInset) {
    final inset = PopoverMenuSurface.insetFor(
      context,
      context.radii.radiusField,
      min: rowInset,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, inset, inset, 0),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onSearchKey,
        child: KeptSelection(
          builder: (context, _) => TextField(
            controller: _searchText,
            focusNode: _searchNode,
            style: fieldTextStyle(context),
            // Enter is the box's keys' to answer: a submitted field would
            // otherwise let go of focus.
            onEditingComplete: () {},
            decoration: fieldInputDecoration(
              context,
              hint: widget.search?.hint ?? context.adminL10n.searchPlaceholder,
              leadingIcon: context.icons.search,
            ),
            // A letter typed on a row comes to the box, and the keyboard
            // after it: the next letter follows it.
            selectAllOnFocus: false,
          ),
        ),
      ),
    );
  }
}

/// A row that takes focus: a [MenuItem], a [MenuCheckboxItem] or a
/// [MenuSubmenu], whose row also anchors its submenu's popover.
class const _MenuRow({
  super.key,
  required final MenuEntry entry,
  required final _MenuTree tree,

  /// Set on a [Menu.search] match, whose highlight the search box moves:
  /// the row is then a menu item that takes no focus, highlighted while
  /// this is true.
  final bool? highlighted,

  /// A match's way down to it, the labels of the submenus it sits in: shown
  /// in place of its description.
  final String? path,

  /// Set inside a [Menu], whose panel moves focus between rows; the row is
  /// then a menu item, highlighted while it holds focus.
  final FocusNode? focusNode,
  final ValueChanged<Offset>? onPointerMove,
  final ValueChanged<Offset>? onPointerExit,

  /// A [MenuSubmenu] row's link to its panel, which opens and closes the
  /// submenu for the pointer and the keys; outside a [Menu] a tap toggles
  /// it.
  final _SubmenuLink? submenu,
  final VoidCallback? onSubmenuClick,
  final VoidCallback? onSubmenuEntered,
  final FocusOnKeyEventCallback? onSubmenuKey,

  /// Whether a row of the same menu carries an icon or a swatch: a row
  /// without one then keeps its place empty, so every label starts in one
  /// column, as Fluent's and Carbon's menus line them up.
  final bool iconColumn = false,
}) extends StatefulWidget {
  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  /// Rows are this tall at the default text size, as shadcn's, Ant's,
  /// Fluent's and Carbon's compact menus are.
  static const _rowHeight = 32.0;

  bool _focused = false;

  bool get _inMenu => widget.focusNode != null || widget.highlighted != null;

  /// A match's row takes no focus: the search box keeps it.
  FocusNode? _inert;

  /// What a tap on the row does; null on a disabled row.
  VoidCallback? _tap;

  /// Chooses the row, as a tap on it does: Enter on a match.
  void _choose() => _tap?.call();

  @override
  void dispose() {
    _inert?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    Widget child;
    if (entry is MenuSubmenu) {
      child = Popover(
        side: PopoverSide.end,
        align: PopoverAlign.start,
        // The submenu's first row level with this one, past its panel's
        // top inset; its edge on this row's highlight, over the parent's
        // side inset, as Radix's.
        alignOffset: -PopoverMenuSurface.rowInset(context),
        gap: 0,
        autofocus: false,
        anchor: (context, c) {
          widget.submenu?.controller = c;
          final row = _row(
            context,
            onTap: widget.onSubmenuClick ?? c.toggle,
            open: c.isOpen,
          );
          final onKey = widget.onSubmenuKey;
          if (onKey == null) return row;
          return Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onKeyEvent: onKey,
            child: row,
          );
        },
        content: (context, c) => _MenuPanel(
          key: widget.submenu?.panel,
          entries: entry.entries,
          controller: c,
          tree: widget.tree,
          submenu: true,
          onPointerEnter: widget.onSubmenuEntered,
        ),
      );
    } else if (entry case MenuItem(:final uri?, :final target)) {
      // A real anchor (web) so right-click / ⌘-click / middle-click hit the
      // browser; left-click follows the link and closes the menu.
      child = Link(
        uri: uri,
        target: target,
        builder: (context, followLink) => _row(
          context,
          onTap: () {
            followLink?.call();
            widget.tree.close();
          },
        ),
      );
    } else {
      child = _row(context, onTap: _select);
    }
    // A link's row keeps the browser's menu, with its Copy link.
    if (entry is! MenuItem || entry.uri == null) {
      child = MenuPlace(child: child);
    }

    if (widget.onPointerMove != null) {
      // Movement, not entry: a row the list scrolls under a still pointer
      // must not take the highlight from the keyboard.
      child = MouseRegion(
        onHover: (event) => widget.onPointerMove!(event.position),
        onExit: (event) => widget.onPointerExit?.call(event.position),
        child: child,
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: PopoverMenuSurface.rowInset(context),
      ),
      child: child,
    );
  }

  /// Choosing an item or a checkbox: closes the menu, every level of it,
  /// then acts.
  void _select() {
    switch (widget.entry) {
      case MenuItem(:final onSelect?):
        widget.tree.close();
        onSelect();
      case MenuCheckboxItem(:final onChanged?, :final checked, :final keepOpen):
        if (!keepOpen) widget.tree.close();
        onChanged(!checked);
      default:
    }
  }

  Widget _row(
    BuildContext context, {
    required VoidCallback onTap,
    bool open = false,
  }) {
    final entry = widget.entry;
    final enabled = entry._rowEnabled;
    final colors = context.colors;
    final type = context.type;
    final radius = context.radii.radiusSmall;
    final (icon, description, shortcut, danger) = switch (entry) {
      final MenuItem item => (
        item.icon,
        item.description,
        item.shortcut,
        item.danger,
      ),
      final MenuCheckboxItem item => (
        item.icon,
        item.description,
        item.shortcut,
        false,
      ),
      final MenuSubmenu submenu => (
        submenu.icon,
        submenu.description,
        null,
        false,
      ),
      MenuDivider() || MenuHeader() => (null, null, null, false),
    };
    final swatch = entry is MenuItem ? entry.swatch : null;
    final iconWidget = entry is MenuItem ? entry.iconWidget : null;
    final checked = switch (entry) {
      MenuItem(:final checked) => checked,
      MenuCheckboxItem(:final checked) => checked,
      _ => null,
    };

    final fg = !enabled
        ? colors.foregroundSubtle
        : danger
        ? colors.dangerText
        : colors.foreground;
    final highlightFill = danger
        ? Color.alphaBlend(
            colors.danger.withValues(alpha: colors.stateLayer.tintHover),
            colors.surface,
          )
        : colors.listHighlight;
    final muted = colors.readableOn(
      colors.foregroundMuted,
      surfaces: [colors.surface, highlightFill],
    );
    // 32 tall on a one-line row whatever the theme's body line: 6 above and
    // below a 20px line, 5 around Ant's 22.
    final body = type.body;
    final line = (body.fontSize ?? 14) * (body.height ?? 1);
    final inset = ((_rowHeight - line) / 2).clamp(
      AdminSpacing.xxs,
      AdminSpacing.sm,
    );

    _tap = enabled ? onTap : null;
    return Tappable.states(
      key: switch (entry) {
        MenuItem(:final key) ||
        MenuCheckboxItem(:final key) ||
        MenuSubmenu(:final key) => key,
        _ => null,
      },
      onTap: enabled ? onTap : null,
      focusNode:
          widget.focusNode ??
          (widget.highlighted == null
              ? null
              : _inert ??= FocusNode(
                  debugLabel: 'Menu match',
                  canRequestFocus: false,
                  skipTraversal: true,
                )),
      showFocusRing: false,
      role: !_inMenu
          ? null
          : switch (entry) {
              MenuCheckboxItem() => SemanticsRole.menuItemCheckbox,
              MenuItem(checked: _?) => SemanticsRole.menuItemRadio,
              _ => SemanticsRole.menuItem,
            },
      checked: checked,
      inMutuallyExclusiveGroup: entry is MenuItem && entry.checked != null,
      expanded: entry is MenuSubmenu ? open : null,
      onFocusChange: (focused) {
        if (_inMenu) setState(() => _focused = focused);
      },
      builder: (context, states) {
        final highlighted =
            enabled &&
            (open ||
                (widget.highlighted ??
                    (_inMenu
                        ? _focused
                        : states.contains(WidgetState.hovered) ||
                              states.contains(WidgetState.focused))));
        return DecoratedBox(
          decoration: BoxDecoration(
            color: highlighted ? highlightFill : null,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AdminSpacing.md,
              vertical: inset,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 20),
              child: Row(
                children: [
                  if (swatch != null) ...[
                    _Swatch(swatch, enabled: enabled),
                    const Gap(AdminSpacing.md),
                  ] else if (iconWidget != null) ...[
                    IconTheme.merge(
                      data: IconThemeData(
                        size: context.iconSizes.md,
                        color: fg,
                      ),
                      child: SizedBox.square(
                        dimension: context.iconSizes.md,
                        child: iconWidget,
                      ),
                    ),
                    const Gap(AdminSpacing.md),
                  ] else if (icon != null) ...[
                    Icon(icon, size: context.iconSizes.md, color: fg),
                    const Gap(AdminSpacing.md),
                  ] else if (widget.iconColumn)
                    Gap(context.iconSizes.md + AdminSpacing.md),
                  Expanded(
                    child: _label(
                      context,
                      fg,
                      widget.path ?? description,
                      muted,
                      enabled,
                    ),
                  ),
                  if (shortcut != null) ...[
                    const Gap(AdminSpacing.lg),
                    Text(
                      shortcut,
                      // Physical: shortcuts read left to right.
                      textDirection: TextDirection.ltr,
                      style: type.caption.copyWith(color: muted),
                    ),
                  ],
                  if (checked != null) ...[
                    const Gap(AdminSpacing.lg),
                    SizedBox.square(
                      dimension: 16,
                      child: checked
                          ? Icon(
                              context.icons.check,
                              size: context.iconSizes.md,
                              color: fg,
                            )
                          : null,
                    ),
                  ],
                  if (entry is MenuSubmenu) ...[
                    const Gap(AdminSpacing.lg),
                    // Toward the end side, where the submenu opens unless
                    // it has to flip: mirrors in a right-to-left app.
                    Icon(
                      context.icons.chevronForward,
                      size: context.iconSizes.md,
                      color: enabled ? muted : fg,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// The label, and under it the row's description when it has one.
  Widget _label(
    BuildContext context,
    Color fg,
    String? description,
    Color muted,
    bool enabled,
  ) {
    final label = Text(
      widget.entry._rowLabel!,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.body.copyWith(color: fg),
    );
    if (description == null) return label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        label,
        Text(
          description,
          style: context.type.caption.copyWith(color: enabled ? muted : fg),
        ),
      ],
    );
  }
}

/// [MenuItem.swatch], in the box an icon takes.
class const _Swatch(final Color color, {required final bool enabled})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Opacity(
      opacity: enabled ? 1 : colors.stateLayer.disabledContent,
      child: SizedBox.square(
        dimension: context.iconSizes.md,
        child: Padding(
          // token-literal: the margin a glyph keeps inside its own box
          padding: const EdgeInsets.all(1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(context.radii.radiusCheck),
              border: Border.all(
                color: colors.foregroundFaint,
                width: context.stroke.hairline,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class const _MenuDividerRow() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AdminSpacing.xs),
      child: Divider(
        height: context.stroke.hairline,
        thickness: context.stroke.hairline,
        color: context.colors.separator,
      ),
    );
  }
}
