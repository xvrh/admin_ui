import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import 'browser_swipe_guard.dart';
import 'command_registry.dart';
import 'keyboard_focus.dart';
import 'leave_guard.dart';
import 'modal_anchor.dart';
import 'text_selection_area.dart';
import 'toast.dart';
import 'touch_target_adjustment.dart';

/// The scopes the kit's widgets reach for, mounted in one widget: the kit's
/// theme, a [ToastScope], a [LeaveGuardScope], a [CommandScope], a
/// [ModalAnchor] and a [BrowserSwipeGuard].
///
/// Place it inside the home route, around the shell:
///
/// ```dart
/// MaterialApp(
///   theme: buildAppTheme(tokens),
///   localizationsDelegates: languages.delegates,
///   supportedLocales: languages.locales,
///   home: const AdminScope(child: HomePage()),
/// )
/// ```
///
/// There the anchor sits inside a route, so back closes an open modal before
/// it leaves the page, and a modal sees every scope above the anchor: the
/// compact `Shell`'s navigation drawer opens there too, so its items ask the
/// page's guards before they leave.
///
/// A route pushed on the Navigator is not below the home route, so it sees
/// none of the scopes mounted here. An app with routes keeps one page on its
/// Navigator for the signed-in app, one frame under one scope whose body the
/// route swaps (the README's "Routing"). A page that is pushed all the same
/// is wrapped in an [AdminScope] of its own, passing the same [commands] and
/// [leaveGuards] to share them, and the app is themed with `buildAppTheme`
/// rather than through [tokens]. From the outside in, it mounts:
///
/// - a material_ui [Theme] of `buildAppTheme(tokens)`, only when [tokens] is
///   given, for a material_ui app whose own theme `buildAppTheme` did not
///   build. It themes the subtree below this scope, and the dialogs opened
///   from it, but not a pushed route. It cannot stand in for
///   material_ui's `MaterialApp`: under the `MaterialApp` of
///   package:flutter/material.dart the kit's dialogs find no material_ui
///   `MaterialLocalizations`, so that app is not supported;
/// - a [ToastScope], unless one is above it already. A toast paints over a
///   route's dialog only from a scope above the Navigator, so an app that
///   raises toasts from dialogs mounts its own in `MaterialApp.builder`, and
///   this one is left out;
/// - a [LeaveGuardScope] over [leaveGuards], or over the registry of one
///   above it, or else over a registry of its own, which it disposes. The
///   forms' `UnsavedChangesGuard`s register there, so that while one holds
///   unsaved edits a `Sidebar` item asks before it leaves the page, and on
///   the web so does reloading or closing the tab;
/// - a [CommandScope] over [commands], or over a registry of its own, which
///   it disposes;
/// - a [ModalAnchor] opened through [modals], or through `ModalAnchor.of`;
/// - a [BrowserSwipeGuard], so a two-finger swipe does not take the browser
///   back a page;
/// - a [TouchTargetAdjustment], so a finger's near miss presses the small
///   control it was meant for, unless [adjustTouchTargets] is false;
/// - a [TextSelectionArea] around [child], and one around each modal opened
///   from below it, unless [selectableText] is false.
///
/// Each of those scopes stays public, for an app that mounts them where it
/// wants them.
///
/// It also gives the keyboard back to the page when the window comes back after
/// the control that had it was disabled, or went, while another window was in
/// front. Flutter leaves it above the page then, where neither Tab nor the
/// app's shortcuts are heard, until a control is clicked.
class const AdminScope({
  super.key,

  /// The kit's theme below this scope, as `buildAppTheme(tokens)`. Null keeps
  /// the enclosing theme. Routes pushed above the home route are outside the
  /// scope and keep the app's theme.
  final AdminTokens? tokens,

  /// The registry the [CommandScope] provides. Null gives the scope a
  /// registry of its own.
  final CommandRegistry? commands,

  /// The handle for opening modals on the [ModalAnchor]; see
  /// [ModalAnchor.controller].
  final ModalAnchorController? modals,

  /// The registry the [LeaveGuardScope] provides. Null uses the one of a
  /// scope above, or gives this scope a registry of its own.
  final LeaveGuardRegistry? leaveGuards,

  /// Whether a finger that comes down just beside one of the kit's small
  /// controls presses it, here and in the popovers and modals opened from
  /// here; see [TouchTargetAdjustment]. Nothing is laid out larger. True
  /// by default.
  final bool adjustTouchTargets = true,

  /// Whether a drag over the page's text selects it, and over the text of
  /// the modals opened from it, each modal in a [TextSelectionArea] of its
  /// own, through the anchor or through `showModal`, `showConfirmDialog` and
  /// `showSideSheet`. A click that slides a little on a control is still a
  /// click. A part of the page opts out with `SelectionContainer.disabled`,
  /// as the kit's tap targets do. True by default.
  final bool selectableText = true,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<AdminScope> createState() => _AdminScopeState();
}

class _AdminScopeState extends State<AdminScope> {
  final _page = GlobalKey();
  CommandRegistry? _ownCommands;
  LeaveGuardRegistry? _ownLeaveGuards;

  /// The theme built for [AdminScope.tokens], kept while they stay equal.
  ThemeData? _theme;
  AdminTokens? _themeTokens;

  CommandRegistry get _commands =>
      widget.commands ?? (_ownCommands ??= CommandRegistry());

  late final AppLifecycleListener _window;

  /// Whether the page had the keyboard as the window was left. If not, what is
  /// beside the app may have it.
  bool _taken = false;

  static FocusManager get _focus => FocusManager.instance;

  static bool get _nothingFocused => _focus.primaryFocus == _focus.rootScope;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    // Hears a click on a page that has none of the kit's controls.
    KeyboardFocus.instance.addReader();
    _window = AppLifecycleListener(onResume: _onReturn);
  }

  /// Flutter takes the keyboard from the page while the window is left.
  void _onFocus() {
    final state = SchedulerBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) return;
    if (_nothingFocused) _taken = true;
  }

  /// Flutter gives it back to the control that had it, unless that is disabled
  /// or gone by now. The page then has it, or the last of its controls that
  /// had it before.
  void _onReturn() {
    if (!_taken) return;
    _taken = false;
    scheduleMicrotask(() {
      if (_nothingFocused) _focus.rootScope.requestFocus();
    });
  }

  @override
  void didUpdateWidget(AdminScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.commands != null && _ownCommands != null) {
      _ownCommands!.dispose();
      _ownCommands = null;
    }
    if (widget.leaveGuards != null && _ownLeaveGuards != null) {
      _ownLeaveGuards!.dispose();
      _ownLeaveGuards = null;
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    KeyboardFocus.instance.removeReader();
    _window.dispose();
    _ownCommands?.dispose();
    _ownLeaveGuards?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keyed, so the page keeps its state when [AdminScope.selectableText]
    // changes.
    Widget page = KeyedSubtree(key: _page, child: widget.child);
    // A selection needs an overlay for its handles and menu: a scope placed
    // above the Navigator selects nothing.
    if (widget.selectableText && Overlay.maybeOf(context) != null) {
      page = TextSelectionArea(child: page);
    }
    Widget child = ModalAnchor(controller: widget.modals, child: page);
    // Above the anchor, so the modals opened on it follow the same choices.
    child = SelectableTextScope(
      selectable: widget.selectableText,
      child: child,
    );
    child = TouchTargetAdjustment(
      enabled: widget.adjustTouchTargets,
      child: child,
    );
    child = BrowserSwipeGuard(child: child);
    child = CommandScope(registry: _commands, child: child);
    // Mounted whichever registry it is, so the page keeps its state when
    // [AdminScope.leaveGuards] or a scope above comes or goes. A registry
    // of its own, once made, stays: its guards registered there.
    final leaveGuards =
        widget.leaveGuards ??
        _ownLeaveGuards ??
        LeaveGuardScope.maybeOf(context) ??
        (_ownLeaveGuards = LeaveGuardRegistry());
    child = LeaveGuardScope(registry: leaveGuards, child: child);
    if (ToastScope.maybeOf(context) == null) {
      child = ToastScope(child: child);
    }
    final tokens = widget.tokens;
    if (tokens != null) {
      if (tokens != _themeTokens) {
        _theme = buildAppTheme(tokens);
        _themeTokens = tokens;
      }
      child = Theme(data: _theme!, child: child);
    }
    return child;
  }
}
