import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../theme/tokens.dart';
import '../motion.dart';
import 'hidden_html.dart';
import 'leave_guard.dart';
import 'pop_up_focus_scope.dart';
import 'side_sheet.dart' show SideSheetSide;
import 'text_selection_area.dart';
import 'touch_target_adjustment.dart';

/// The OverlayPortal-based modal layer: a modal that inherits from its anchor
/// rather than from above the Navigator.
///
/// A route-pushed dialog builds under the navigator overlay, so it only sees
/// InheritedWidgets mounted above MaterialApp. A [ModalAnchor] instead shows
/// its modal as an element child of the anchor: the content paints in the root
/// [Overlay] but inherits from the anchor's position, so every scope above the
/// anchor propagates into the open modal — live, not snapshotted.
///
/// Mount the anchor below the scopes the modal needs, then
/// `controller.show(...)` (or `ModalAnchor.of(context).show(...)`). Scrim,
/// focus trap + restore, Escape, back-button (via the enclosing route's local
/// history) and the return value are handled here. While a modal is open the
/// anchor's child is hidden from assistive technology; what lies outside the
/// anchor is not, so mount it around the whole page (the shell, for a modal
/// that should hide the navigation too). A modal that needs a page's own
/// scopes as well takes them from the page's context: `showAssetDetail`
/// does, through its `context`.
///
/// The modal is laid out above the keyboard, whose inset it reads from the
/// window when a `Scaffold` between the window and the anchor took it out of
/// the [MediaQuery].
class ModalAnchorController {
  _ModalAnchorState? _state;

  bool get isOpen => _state?._completer != null;

  /// Opens [builder] over the app: scrim, focus trap, Escape and tap-outside
  /// dismiss. Resolves with the value passed to [close], or null on dismiss or
  /// when the anchor unmounts. A field in it with `autofocus` has the keyboard
  /// as it opens, or as it comes in later. It moves over [duration], or the
  /// theme's `motion.slow` when null, easing in on `motion.enter` and out on
  /// `motion.exit`; under reduced motion it appears at once. [slideFrom] gives
  /// the side-sheet entrance (e.g. `Offset(1, 0)` with [alignment]
  /// `AlignmentDirectional.centerEnd`); its x runs in the reading direction, so
  /// it is mirrored in right-to-left text. `Offset.zero` fades. [fade] defaults
  /// to fading only when there is no slide; pass `true` to combine both (the ⌘K
  /// drop-in). The scrim is the palette's `scrim` unless [barrierColor]
  /// overrides it.
  ///
  /// With unsaved edits under an `UnsavedChangesGuard` in it, Escape, a tap
  /// outside and back ask first, and so does [maybeClose].
  ///
  /// One modal at a time: shown while the anchor's modal is closing, it
  /// opens once that one has gone, so a drawer or a menu can [close] and
  /// open the next modal in the same turn.
  Future<T?> show<T>({
    required WidgetBuilder builder,
    AlignmentGeometry alignment = Alignment.center,
    Offset slideFrom = Offset.zero,
    bool? fade,
    bool barrierDismissible = true,
    Color? barrierColor,
    Duration? duration,
  }) {
    final state = _state;
    assert(state != null, 'controller is not attached to a ModalAnchor');
    return state!._show<T>(
      builder: builder,
      alignment: alignment,
      slideFrom: slideFrom,
      fade: fade ?? slideFrom == Offset.zero,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor,
      duration: duration,
    );
  }

  /// [show] with the side-sheet geometry: docked to [side], [width] wide
  /// (capped to the screen), sliding in over `motion.slow` like
  /// `showSideSheet`.
  Future<T?> showSheet<T>({
    required WidgetBuilder builder,
    SideSheetSide side = SideSheetSide.end,
    double width = 420,
    bool barrierDismissible = true,
    Color? barrierColor,
  }) {
    final end = side == SideSheetSide.end;
    return show<T>(
      alignment: end
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      slideFrom: end ? const Offset(1, 0) : const Offset(-1, 0),
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor,
      builder: (context) => SizedBox(
        width: math.min(width, MediaQuery.sizeOf(context).width),
        height: double.infinity,
        child: Builder(builder: builder),
      ),
    );
  }

  /// Plays the exit transition and resolves the pending [show] with [result].
  /// It closes at once, whatever is unsaved in the modal: for a Save that is
  /// done. A close or Cancel button calls [maybeClose].
  void close([Object? result]) => _state?._close(result);

  /// Closes the modal as Escape does: once the guards in it let go of their
  /// unsaved edits, asking the user when one holds some. The pending [show]
  /// resolves with null. Resolves true as it closes the modal, and false
  /// when the user stays or none is open.
  Future<bool> maybeClose() => _state?._maybeClose() ?? Future.value(false);
}

/// Hosts portal modals for [child]'s subtree. The modal content sees exactly
/// the InheritedWidgets visible at this widget's position — place the anchor
/// below every scope the modal should consume.
class const ModalAnchor({
  super.key,

  /// The handle for opening modals on this anchor. Omit it when descendants
  /// reach the anchor through [of] instead of holding the controller.
  final ModalAnchorController? controller,
  required final Widget child,
}) extends StatefulWidget {
  /// The nearest enclosing anchor. Note the modal inherits from the *anchor's*
  /// position, not from [context].
  static ModalAnchorController of(BuildContext context) {
    final inherited = context
        .dependOnInheritedWidgetOfExactType<_ModalAnchorInherited>();
    if (inherited == null) {
      throw FlutterError(
        'ModalAnchor.of() was called with a context that has no ModalAnchor '
        'above it.\n'
        'Modal-opening widgets (asset fields, pickers, …) show their modals '
        'on the nearest anchor: mount a ModalAnchor below every scope the '
        'modal content should see.',
      );
    }
    return inherited.controller;
  }

  static final _openOn = Expando<_RouteModals>();

  static _RouteModals _modalsOn(Route<Object?> route) =>
      _openOn[route] ??= _RouteModals();

  /// How many portal modals are open on [route]: shown by an anchor inside
  /// it, each holding the route's back with a [LocalHistoryEntry].
  ///
  /// Pop coordination hook: [ModalRoute.popDisposition] consults [PopScope]
  /// vetoes *before* local history, so a blocking guard on the page (e.g.
  /// `UnsavedChangesGuard`) must stand down while this is non-zero, or back
  /// would prompt instead of closing the modal. A guard inside a modal
  /// stands down too: the modal asks it before it closes. Counted per route,
  /// so a modal in another window or on another route leaves the guard alone.
  static ValueListenable<int> openCountOn(Route<Object?> route) =>
      _modalsOn(route).count;

  @override
  State<ModalAnchor> createState() => _ModalAnchorState();
}

/// Whether a portal modal open on [route] is over [context], which is
/// somewhere on [route]: one that [context] is not in. A modal that is closing
/// is no longer over the page, and what is in it is on its way out.
@internal
bool isUnderPortalModal(BuildContext context, Route<Object?> route) {
  for (final modal in ModalAnchor._modalsOn(route)._open.reversed) {
    if (modal._holds(context)) return modal._closing;
    if (!modal._closing) return true;
  }
  return false;
}

/// The portal modals open on a route, in the order they opened.
class _RouteModals {
  final _open = <_ModalAnchorState>[];
  final count = ValueNotifier<int>(0);

  bool isTop(_ModalAnchorState anchor) =>
      _open.isNotEmpty && identical(_open.last, anchor);

  void add(_ModalAnchorState anchor) {
    _open.add(anchor);
    count.value = _open.length;
  }

  void remove(_ModalAnchorState anchor) {
    _open.remove(anchor);
    // An anchor unmounted with its modal open closes it while the tree is
    // locked, and a guard on the page rebuilds on the count.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => count.value = _open.length,
      );
    } else {
      count.value = _open.length;
    }
  }
}

class _ModalAnchorState extends State<ModalAnchor>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  late final _anim = AnimationController(vsync: this);
  late final _curved = CurvedAnimation(
    parent: _anim,
    curve: context.motion.enter,
    // Flipped: see [AdminMotion.exit].
    reverseCurve: context.motion.exit.flipped,
  );

  Completer<Object?>? _completer;
  WidgetBuilder? _builder;
  AlignmentGeometry _alignment = Alignment.center;
  Offset _slideFrom = Offset.zero;
  bool _fade = true;
  bool _dismissible = true;
  Color? _barrierColor;
  bool _closing = false;
  FocusNode? _restoreTo;
  LocalHistoryEntry? _historyEntry;
  _RouteModals? _onRoute;

  /// The guards in the open modal.
  final _guards = LeaveGuardRegistry();

  ModalAnchorController? _fallback;
  ModalAnchorController get _controller =>
      widget.controller ?? (_fallback ??= ModalAnchorController());

  @override
  void initState() {
    super.initState();
    _controller._state = this;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = context.motion;
    _curved
      ..curve = motion.enter
      ..reverseCurve = motion.exit.flipped;
  }

  @override
  void didUpdateWidget(ModalAnchor old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      (old.controller ?? _fallback)?._state = null;
      _controller._state = this;
    }
  }

  @override
  void dispose() {
    _controller._state = null;
    // A dying anchor takes its modal with it; awaiting callers must not hang.
    // Completing first makes the entry's onRemove re-entry a no-op.
    if (_completer != null) {
      _completer!.complete(null);
      _completer = null;
      _countClosed();
    }
    _removeHistory();
    _guards.dispose();
    _curved.dispose();
    _anim.dispose();
    super.dispose();
  }

  void _removeHistory() {
    final entry = _historyEntry;
    _historyEntry = null;
    entry?.remove();
  }

  void _countOpen(Route<Object?>? route) {
    if (route != null) _onRoute = ModalAnchor._modalsOn(route)..add(this);
  }

  void _countClosed() {
    _onRoute?.remove(this);
    _onRoute = null;
  }

  Future<T?> _show<T>({
    required WidgetBuilder builder,
    required AlignmentGeometry alignment,
    required Offset slideFrom,
    required bool fade,
    required bool barrierDismissible,
    required Color? barrierColor,
    required Duration? duration,
  }) {
    final leaving = _completer;
    if (leaving != null && _closing) {
      return leaving.future.then(
        (_) => mounted
            ? _show<T>(
                builder: builder,
                alignment: alignment,
                slideFrom: slideFrom,
                fade: fade,
                barrierDismissible: barrierDismissible,
                barrierColor: barrierColor,
                duration: duration,
              )
            : null,
      );
    }
    assert(_completer == null, 'this anchor already has an open modal');
    // Release-mode safety: a second show takes over — the first caller's
    // future resolves null instead of leaking.
    if (_completer != null) {
      _completer!.complete(null);
      _completer = null;
      _countClosed();
      _removeHistory();
    }
    final completer = Completer<Object?>();
    _completer = completer;
    _builder = builder;
    _alignment = alignment;
    _slideFrom = slideFrom;
    _fade = fade;
    _dismissible = barrierDismissible;
    _barrierColor = barrierColor;
    _closing = false;
    _restoreTo = FocusManager.instance.primaryFocus;
    _anim.duration = duration == null
        ? context.motion.slow
        : motionDuration(context, duration);
    // Android back (and anything else funnelled through Navigator.maybePop)
    // closes the modal, not the page under it.
    final route = ModalRoute.of(context);
    if (route != null) {
      route.addLocalHistoryEntry(
        _historyEntry = LocalHistoryEntry(
          impliesAppBarDismissal: false,
          onRemove: () {
            _historyEntry = null;
            _close(null);
          },
        ),
      );
    }
    setState(() {});
    _portal.show();
    _anim.forward(from: 0);
    _countOpen(route);
    return completer.future.then((v) => v as T?);
  }

  /// Whether [context] is in the open modal, not in the page around it.
  bool _holds(BuildContext context) {
    var inside = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      inside = widget is PopUpGuardScope && widget.guards == _guards;
      return !inside;
    });
    return inside;
  }

  /// Whether a back press is this modal's to answer by asking its guards: it
  /// is the top one on its route, and one of them blocks.
  bool get _holdsBack => _guards.blocks && (_onRoute?.isTop(this) ?? false);

  Future<bool> _maybeClose() async {
    final completer = _completer;
    if (completer == null || _closing) return false;
    if (_guards.blocks) {
      if (!await _guards.confirmLeave(context)) return false;
      // Closed meanwhile, by its page or by a call to `close`.
      if (!mounted || completer != _completer || _closing) return false;
    }
    unawaited(_close(null));
    return true;
  }

  Future<void> _close(Object? result) async {
    final completer = _completer;
    if (completer == null || _closing) return;
    _closing = true;
    _removeHistory();
    // At once: a control the page gives focus to next keeps it.
    final restore = _restoreTo;
    _restoreTo = null;
    if (restore != null && restore.context != null) restore.requestFocus();
    await _anim.reverse();
    // The anchor may have been disposed mid-exit (dispose resolved the future).
    if (!mounted || completer.isCompleted) return;
    _portal.hide();
    setState(() {
      _completer = null;
      _builder = null;
    });
    completer.complete(result);
    _countClosed();
  }

  Widget _overlay(BuildContext context) {
    final slide = _slideFrom != Offset.zero;
    // The traversal group pins the policy.
    Widget content = PopUpFocusScope(
      onEscape: _maybeClose,
      child: FocusTraversalGroup(
        // Same shim as showModal: keeps the surface clickable when it
        // floats over a web platform view (an embedded iframe, say).
        child: PressShield(
          child: carryTextSelection(context)(Builder(builder: _builder!)),
        ),
      ),
    );
    content = PopUpGuardScope(
      guards: _guards,
      child: ListenableBuilder(
        listenable: Listenable.merge([_guards, _onRoute?.count]),
        // A PopScope is asked before the modal's LocalHistoryEntry goes,
        // which cannot be put back.
        builder: (context, child) => PopScope<Object?>(
          canPop: !_holdsBack,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _holdsBack) _maybeClose();
          },
          child: child!,
        ),
        child: content,
      ),
    );
    content = Align(alignment: _alignment, child: content);
    if (slide) {
      content = SlideTransition(
        position: Tween(begin: _slideFrom, end: Offset.zero).animate(_curved),
        textDirection: Directionality.of(context),
        child: content,
      );
    }
    if (_fade) {
      content = FadeTransition(opacity: _curved, child: content);
    }
    // A route of its own to assistive technology, named by its content (a
    // Modal, a SideSheet). The overlay's semantics join the tree at the
    // anchor, not above the page, so the barrier's blocking must stay inside
    // this container (outside it, it blanks the modal too); build() hides the
    // page instead.
    return Semantics(
      // One modal may follow another in the same frame: it takes over nothing
      // of its state.
      key: ObjectKey(_completer),
      container: true,
      scopesRoute: true,
      explicitChildNodes: true,
      // A finger's near miss reaches the modal's small controls, as on the
      // page under it.
      child: TouchTargetAdjustment(
        child: Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: _curved,
                child: ModalBarrier(
                  dismissible: _dismissible,
                  onDismiss: _maybeClose,
                  color: _barrierColor ?? context.colors.scrim,
                  semanticsLabel: context.adminL10n.dismiss,
                ),
              ),
            ),
            Positioned.fill(child: _AboveKeyboard(child: content)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _ModalAnchorInherited(
      controller: _controller,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: _overlay,
        overlayLocation: OverlayChildLocation.rootOverlay,
        child: ExcludeSemantics(
          excluding: _completer != null,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Lays [child] out above the keyboard, as a `Scaffold` does its body: below
/// it, the [MediaQuery] has no bottom inset left. The inset is the larger of
/// the [MediaQuery]'s and the window's, since a modal covers the window
/// while its anchor may sit under a `Scaffold` that took the inset out.
class const _AboveKeyboard({required final Widget child})
    extends StatefulWidget {
  @override
  State<_AboveKeyboard> createState() => _AboveKeyboardState();
}

class _AboveKeyboardState extends State<_AboveKeyboard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The window's inset changed, which the [MediaQuery] here may not show.
  @override
  void didChangeMetrics() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final view = View.of(context);
    final window = view.viewInsets.bottom / view.devicePixelRatio;
    final keyboard = math.max(MediaQuery.viewInsetsOf(context).bottom, window);
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: widget.child,
      ),
    );
  }
}

class const _ModalAnchorInherited({
  required final ModalAnchorController controller,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_ModalAnchorInherited old) =>
      controller != old.controller;
}
