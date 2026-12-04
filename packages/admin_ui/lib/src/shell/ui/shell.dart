/// @docImport '../../common/ui/admin_scope.dart';
/// @docImport '../../common/ui/leave_guard.dart';
/// @docImport '../../common/ui/modal_anchor.dart';
/// @docImport 'page_scaffold.dart';
library;

import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/ui/modal_anchor.dart';
import '../../common/ui/web_roles.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/breakpoints.dart';
import '../../theme/shell_style.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'navigation_drawer.dart';
import 'page_header.dart';
import 'save_bar.dart';
import 'sidebar.dart';
import 'top_bar.dart';

/// The app frame: a full-width [topBar] (logo, command palette, user) over a row
/// of the [sidebar] and the page [child]. The pieces ([Sidebar], [TopBar]) are
/// supplied by the Screen.
///
/// The top bar spans the whole width so the logo sits above the sidebar column,
/// not beside it — the modern admin frame. [topBar] is optional; without it the
/// shell is just sidebar + content.
///
/// A theme whose `AdminShellStyle.topBarSpan` is [TopBarSpan.page] turns
/// that around: the sidebar runs the window's height, and the top bar runs
/// over the page alone. The [TopBar]'s `leading` then heads the sidebar, at
/// the bar's height and in the sidebar's palette, the rail's too: it reads
/// [Sidebar.isCollapsed] to fit the rail, as a sidebar's header does. In a
/// compact shell it stays in the bar. A top bar of the app's own keeps its
/// content, and the sidebar has no head. The page keeps its state as a
/// theme moves the bar.
///
/// Shell *is* the page [Scaffold] — it provides the [Material] ancestor that ink,
/// text fields and tooltips need, and the registered scaffold that
/// [ScaffoldMessenger] snackbars target. It's a top-level frame, so don't nest
/// it inside another Scaffold.
///
/// The frame keeps two horizontal insets. The chrome's own, [inset], puts the
/// top bar's leading content over the sidebar's icons. The page's,
/// [PageHeader.gutterOf], insets the page header and body, and ends the top
/// bar and a [SaveBar] too, so their trailing actions line up with the
/// page's.
///
/// Narrower than the theme's medium breakpoint (`context.breakpoints`,
/// measured on the shell's own width), it is compact: the page takes the
/// whole width, and the navigation moves into a drawer, opened by the menu
/// button a [TopBar] then leads with, or by [openDrawer]. The drawer holds
/// [drawer], or else [sidebar], expanded, with [drawerLeading], or else the
/// [TopBar]'s own `leading` (its logo), at its head (see
/// [showNavigationDrawer]). That `leading` is then built twice while the
/// drawer is open, under the scrim and in the drawer, so a logo carrying a
/// `GlobalKey` goes to the head as a [drawerLeading] of its own. A top bar
/// of the app's own, rather than a [TopBar], has no menu button: it opens
/// the drawer from one of its own with [openDrawer], and gives the head its
/// logo as [drawerLeading]. It opens on the [ModalAnchor] above
/// the shell ([AdminScope] mounts one), so its items ask the page's
/// [LeaveGuardScope] before they leave, and it closes as the shell widens
/// again. Between the breakpoints the app keeps its rail
/// ([Sidebar.collapsed]), which opens over the page under the pointer or
/// keyboard focus. Beside that rail the top bar leads with the menu button
/// too, and the same drawer opens from it, for a touch screen.
///
/// On a device with insets, the top bar runs under the status bar in its
/// own colour and keeps its content below it, and the sidebar keeps the
/// bottom inset under its footer in its own colour.
///
/// Without a [sidebar], the page takes the width at every size: a tool of
/// one screen, or an app whose navigation sits in its top bar, a switch or a
/// row of tabs. The top bar keeps its `leading`, in either span, starts its
/// content at the page gutter, in line with the page, and has no menu
/// button, unless the shell has a [drawer]: a compact shell then opens it
/// from that button, as it would a sidebar.
class Shell extends StatefulWidget {
  /// The navigation beside the page, a [Sidebar]; none when null.
  final Widget? sidebar;
  final Widget? topBar;
  final Widget child;

  /// What the compact shell's drawer holds in place of [sidebar]: a sidebar
  /// built apart for it, such as one carrying a key of its own.
  final Widget? drawer;

  /// What the drawer's head shows after its close button, in place of the
  /// [TopBar]'s `leading`: a logo built apart for it, such as one carrying a
  /// key of its own, or the logo of a top bar that is not a [TopBar].
  final Widget? drawerLeading;

  /// Whether the page is the main landmark to assistive technology
  /// ([SemanticsRole.main]), named "Main content": on the web, where a
  /// screen reader jumps to it past the navigation and the top bar. The
  /// other platforms have no such role, and get nothing.
  ///
  /// A main landmark may hold no other and sit in no other, and the
  /// framework throws in a debug build where one does. Pass false in an
  /// app that marks the main landmark itself, inside [child] or around the
  /// shell, or that puts the shell inside a landmark of its own.
  final bool mainLandmark;

  /// Small print that ends every page, such as what the app is not for: a
  /// [PageScaffold] puts it under its body, across the page with a rule
  /// above, at the end of what scrolls, and at the foot of the window when
  /// the page is shorter. Its text takes the caption style in the muted
  /// colour unless it sets its own. None when null.
  final Widget? footer;

  const Shell({
    super.key,
    this.sidebar,
    this.topBar,
    this.drawer,
    this.drawerLeading,
    this.mainLandmark = true,
    this.footer,
    required this.child,
  });

  /// The [footer] of the [Shell] around [context]; null outside a shell.
  /// [context] rebuilds as it changes.
  static Widget? footerOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShellScope>()?.footer;

  /// Where the chrome's content starts from the window's leading edge: the
  /// top bar's leading slot, and the sidebar's icons and section labels.
  static const inset = AdminSpacing.xl;

  /// The navigation drawer's width, narrowed to the window's.
  static const drawerWidth = 320.0;

  /// Whether the [Shell] around [context] is compact, its navigation in a
  /// drawer; true in that drawer too, and false outside a shell. [context]
  /// rebuilds as it changes.
  static bool isCompact(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ShellScope>();
    if (scope != null) return scope.compact;
    return NavigationDrawerScope.maybeOf(context) != null;
  }

  /// Whether the [Shell] around [context] opens its navigation as a drawer
  /// from its top bar's menu button: while it is compact, and between the
  /// breakpoints beside a collapsed rail ([Sidebar.collapsed]). False
  /// outside a shell, and in one with neither a sidebar nor a drawer. [context] rebuilds as it changes. A top bar of the
  /// app's own shows its menu button by it.
  static bool hasDrawer(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ShellScope>();
    return scope != null &&
        scope.hasNavigation &&
        (scope.compact || scope.rail);
  }

  /// Opens the navigation drawer of the [Shell] around [context], resolving
  /// once it has closed. Does nothing while the shell has no drawer
  /// ([hasDrawer]), or outside a shell.
  static Future<void> openDrawer(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ShellScope>()?.state._open() ??
      Future.value();

  /// Closes the navigation drawer [context] is in, or the one the [Shell]
  /// around [context] has open, as a [NavItem] closes it before its `onTap`:
  /// for a widget of the app's own in the drawer, such as a button in the
  /// sidebar's `header` that opens a page, or a menu there whose choice
  /// changes what the page shows. One that leaves the page asks
  /// [LeaveGuardScope.confirmLeave] first, as an item does. Does nothing
  /// while no drawer is open, or outside a shell.
  static void closeDrawer(BuildContext context) {
    if (context.getInheritedWidgetOfExactType<NavigationDrawerScope>()
        case final drawer?) {
      drawer.close();
    } else {
      context.getInheritedWidgetOfExactType<_ShellScope>()?.state._close();
    }
  }

  /// Whether the [TopBar] of the [Shell] around [context] leaves its
  /// `leading` to the head of the sidebar beside the page: the bar spans the
  /// page alone ([TopBarSpan.page]), the shell is not compact, and it has a
  /// sidebar. False outside a shell. [context] rebuilds as it changes.
  @internal
  static bool leadsSidebar(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShellScope>()?.leadsSidebar ??
      false;

  /// Whether the [TopBar] of the [Shell] around [context] starts its content
  /// at the page gutter, in line with the page: it spans the page alone
  /// ([TopBarSpan.page]), or the shell has no sidebar. Outside a shell, by
  /// the span alone. [context] rebuilds as it changes.
  @internal
  static bool barStartsAtPage(BuildContext context) {
    if (context.shellStyle.topBarSpan == TopBarSpan.page) return true;
    final scope = context.dependOnInheritedWidgetOfExactType<_ShellScope>();
    return scope != null && !scope.hasSidebar;
  }

  /// What heads the sidebar beside the page of the [Shell] around
  /// [context]: the [TopBar]'s `leading` while it leaves it there
  /// ([leadsSidebar]), else null. [context] rebuilds as it changes.
  @internal
  static Widget? sidebarLeadingOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ShellScope>();
    return scope != null && scope.leadsSidebar ? scope.leading : null;
  }

  /// Tells the [Shell] around [context] whether its sidebar is a collapsed
  /// rail, which gives the top bar its menu button.
  @internal
  static void reportRail(BuildContext context, {required bool rail}) => context
      .getInheritedWidgetOfExactType<_ShellScope>()
      ?.state
      ._reportRail(rail);

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// What the open drawer shows, following [widget].
  late final _drawer = ValueNotifier<NavigationDrawerContent>(_content);

  /// The anchor the drawer is open on, while it is.
  ModalAnchorController? _anchor;
  bool _compact = false;

  /// Whether the sidebar beside the page is a collapsed rail. It says so
  /// as it builds, after the top bar has, so the top bar reads it a frame
  /// later.
  bool _rail = false;

  /// What the sidebar last said, while it waits for that frame.
  bool _railSaid = false;

  /// Whether the drawer opens beside the rail, between the breakpoints.
  bool _railDrawer = false;

  void _reportRail(bool rail) {
    if (rail == _railSaid) return;
    _railSaid = rail;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rail != _railSaid) setState(() => _rail = _railSaid);
    });
  }

  /// What the drawer holds; null when the shell has nothing to open.
  Widget? get _navigation => widget.drawer ?? widget.sidebar;

  NavigationDrawerContent get _content => (
    sidebar: _navigation ?? const SizedBox.shrink(),
    leading:
        widget.drawerLeading ??
        switch (widget.topBar) {
          TopBar(:final leading) => leading,
          _ => null,
        },
  );

  @override
  void didUpdateWidget(Shell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_anchor == null) return;
    // The drawer is built on the anchor, outside this subtree, which may
    // already be built this frame.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _drawer.value = _content;
    });
  }

  @override
  void dispose() {
    if (_anchor case final anchor?) {
      // The drawer goes with the shell, though the anchor may stay; [_open]
      // lets its content go once it has.
      SchedulerBinding.instance.addPostFrameCallback((_) => anchor.close());
    } else {
      _drawer.dispose();
    }
    super.dispose();
  }

  Future<void> _open() async {
    if (!(_compact || _railDrawer) || _navigation == null || _anchor != null) {
      return;
    }
    _drawer.value = _content;
    final anchor = _anchor = ModalAnchor.of(context);
    try {
      await showShellDrawer(anchor, content: _drawer);
    } finally {
      _anchor = null;
      if (!mounted) _drawer.dispose();
    }
  }

  void _close() => _anchor?.close();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final breakpoint = AdminBreakpoint.forWidth(
          constraints.maxWidth,
          context.breakpoints,
        );
        final compact = breakpoint.isCompact;
        _compact = compact;
        final sidebar = widget.sidebar;
        // An expanded window's rail is the user's choice, with a toggle of
        // the app's own.
        final rail = breakpoint.isMedium && _rail;
        _railDrawer = rail;
        if (!compact && !rail && _anchor != null) {
          // Wide again: the whole sidebar is back beside the page.
          final anchor = _anchor!;
          SchedulerBinding.instance.addPostFrameCallback((_) => anchor.close());
        }
        final topBar = widget.topBar;
        final spansPage =
            topBar != null && context.shellStyle.topBarSpan == TopBarSpan.page;
        final leading = switch (topBar) {
          TopBar(:final leading) => leading,
          _ => null,
        };
        // The page is the last child of the same rows in either span, so it
        // keeps its state as a theme moves the bar.
        final row = Row(
          children: [
            if (!compact && !spansPage) ?sidebar,
            Expanded(
              child: _MainRegion(
                enabled: widget.mainLandmark,
                child: widget.child,
              ),
            ),
          ],
        );
        return _ShellScope(
          state: this,
          compact: compact,
          rail: rail,
          hasSidebar: sidebar != null,
          hasNavigation: _navigation != null,
          leadsSidebar:
              spansPage && topBar is TopBar && !compact && sidebar != null,
          leading: leading,
          footer: widget.footer,
          child: Scaffold(
            backgroundColor: context.colors.background,
            body: Row(
              children: [
                // As tall as the window, it keeps the top inset itself.
                if (!compact && spansPage) ?sidebar,
                Expanded(
                  child: Column(
                    children: [
                      ?topBar,
                      Expanded(
                        child: topBar == null
                            ? row
                            // The top bar takes the top inset. Read below
                            // the Scaffold, which takes the keyboard's out
                            // of the body.
                            : Builder(
                                builder: (context) => MediaQuery.removePadding(
                                  context: context,
                                  removeTop: true,
                                  child: row,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The page as the main landmark ([SemanticsRole.main]), which a screen
/// reader on the web jumps to past the navigation and the top bar.
///
/// Only where the role is read ([webRolesAreRead]): a landmark is a named
/// container, and on a phone a node with a name is a stop of its own, a
/// rectangle the size of the page read before the page's first control. It
/// is named, as the framework asks of a landmark there is more than one of:
/// two shells may share a window, in a gallery of frames. A shell shown
/// inside another's page is part of that page, and no landmark of its own,
/// since a main landmark holds no other.
///
/// The widgets are the same whether the page is a landmark or not, so it
/// keeps its state when [enabled] changes.
class _MainRegion extends StatelessWidget {
  final bool enabled;
  final Widget child;

  const _MainRegion({required this.enabled, required this.child});

  @override
  Widget build(BuildContext context) {
    final inside =
        context.getInheritedWidgetOfExactType<_MainRegionScope>()?.landmark ??
        false;
    final landmark = enabled && webRolesAreRead && !inside;
    return Semantics(
      container: landmark,
      explicitChildNodes: landmark,
      role: landmark ? SemanticsRole.main : SemanticsRole.none,
      label: landmark ? context.adminL10n.shell.mainContent : null,
      child: _MainRegionScope(landmark: landmark || inside, child: child),
    );
  }
}

/// Says whether what is below it is inside a shell's main landmark.
class _MainRegionScope extends InheritedWidget {
  final bool landmark;

  const _MainRegionScope({required this.landmark, required super.child});

  @override
  bool updateShouldNotify(_MainRegionScope old) => landmark != old.landmark;
}

class _ShellScope extends InheritedWidget {
  final _ShellState state;
  final bool compact;

  /// The sidebar beside the page is a collapsed rail.
  final bool rail;

  /// The shell has a sidebar.
  final bool hasSidebar;

  /// The shell has a sidebar or a drawer to open.
  final bool hasNavigation;

  /// The top bar is a [TopBar] that spans the page alone, beside the
  /// sidebar, whose head holds its [leading].
  final bool leadsSidebar;

  /// The [TopBar]'s `leading`.
  final Widget? leading;

  /// The [Shell.footer].
  final Widget? footer;

  const _ShellScope({
    required this.state,
    required this.compact,
    required this.rail,
    required this.hasSidebar,
    required this.hasNavigation,
    required this.leadsSidebar,
    required this.leading,
    required this.footer,
    required super.child,
  });

  @override
  bool updateShouldNotify(_ShellScope old) =>
      compact != old.compact ||
      rail != old.rail ||
      hasSidebar != old.hasSidebar ||
      hasNavigation != old.hasNavigation ||
      leadsSidebar != old.leadsSidebar ||
      leading != old.leading ||
      footer != old.footer ||
      state != old.state;
}
