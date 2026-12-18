import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'touch_target_adjustment.dart';

/// Lets a mouse drag select the text under it, as a [SelectionArea] does, and
/// leaves a click on a control under it a click.
///
/// Under a [SelectionArea], a mouse press that moves two pixels starts a
/// selection, and the selection takes the press from the button, checkbox or
/// row it began on: a click whose pointer slides a little on the way is lost.
/// Here the selection waits until nothing else under the pointer wants the
/// press, so a click keeps the distance a tap may travel everywhere else
/// ([kTouchSlop]), and a drag over text selects as it does under a
/// [SelectionArea]. A drag that starts on a control becomes a selection once
/// it has gone that far.
///
/// A right-click waits the same way. One held a tenth of a second on a text
/// field reaches a [SelectionArea] too, which selects the text nearest to it
/// and can close the field's menu.
///
/// An `AdminScope` puts its page in one, and each modal opened from it in
/// one of its own. Text outside an `AdminScope` takes one where a
/// [SelectionArea] would go: it takes the same arguments. The kit's own
/// selectable views use it.
class const TextSelectionArea({
  super.key,

  /// As [SelectionArea.focusNode].
  final FocusNode? focusNode,

  /// As [SelectionArea.selectionControls].
  final TextSelectionControls? selectionControls,

  /// As [SelectionArea.contextMenuBuilder].
  final SelectableRegionContextMenuBuilder? contextMenuBuilder =
      _adaptiveContextMenu,

  /// As [SelectionArea.magnifierConfiguration].
  final TextMagnifierConfiguration? magnifierConfiguration,

  /// As [SelectionArea.onSelectionChanged].
  final ValueChanged<SelectedContent?>? onSelectionChanged,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<TextSelectionArea> createState() => _TextSelectionAreaState();
}

class _TextSelectionAreaState extends State<TextSelectionArea> {
  /// Out of the Tab order, unlike a [SelectionArea]'s: the area is no
  /// control, and Tab goes from one control to the next.
  final _ownFocus = FocusNode(
    debugLabel: 'TextSelectionArea',
    skipTraversal: true,
  );

  final _forgetful = _ForgetfulSelection();

  @override
  void dispose() {
    _ownFocus.dispose();
    _forgetful.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PatientRegion(
    selectionControls:
        widget.selectionControls ??
        switch (Theme.of(context).platform) {
          .android || .fuchsia => materialTextSelectionHandleControls,
          .linux || .windows => desktopTextSelectionHandleControls,
          .iOS => cupertinoTextSelectionHandleControls,
          .macOS => cupertinoDesktopTextSelectionHandleControls,
        },
    focusNode: widget.focusNode ?? _ownFocus,
    contextMenuBuilder: widget.contextMenuBuilder,
    magnifierConfiguration:
        widget.magnifierConfiguration ??
        TextMagnifier.adaptiveMagnifierConfiguration,
    onSelectionChanged: widget.onSelectionChanged,
    // The area takes a finger's tap too, to clear the selection: a near
    // miss goes to its control before the area sees it.
    child: SelectionContainer(
      delegate: _forgetful,
      child: adjustTouchTargetsInside(context, widget.child),
    ),
  );
}

/// Lets a selection go once its text has all gone, as when a page replaces
/// the one it was made on. Flutter's keeps its place among the texts and
/// the points it was dragged between, and the texts that come there show
/// it.
class _ForgetfulSelection extends StaticSelectionContainerDelegate {
  var _forget = false;

  @override
  void add(Selectable selectable) {
    super.add(selectable);
    // Text that arrives between frames joins at the next one, and this area
    // is a step between it and the region's: without a frame asked for, a
    // page that draws nothing more would wait to select its text.
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void remove(Selectable selectable) {
    final held = selectable.value.status != SelectionStatus.none;
    super.remove(selectable);
    if (held && selectables.every((s) => s.value.status == .none)) {
      // Before the texts that come are merged in, which takes them into a
      // selection whose place they fall in.
      currentSelectionStartIndex = -1;
      currentSelectionEndIndex = -1;
      _forget = true;
    }
  }

  @override
  void didChangeSelectables() {
    if (_forget) {
      _forget = false;
      handleClearSelection(const ClearSelectionEvent());
    }
    super.didChangeSelectables();
  }
}

Widget _adaptiveContextMenu(
  BuildContext context,
  SelectableRegionState state,
) =>
    AdaptiveTextSelectionToolbar.selectableRegion(selectableRegionState: state);

class const _PatientRegion({
  required super.selectionControls,
  super.focusNode,
  super.contextMenuBuilder,
  super.magnifierConfiguration,
  super.onSelectionChanged,
  required super.child,
}) extends SelectableRegion {
  @override
  State<StatefulWidget> createState() => _PatientRegionState();
}

/// [SelectableRegion]'s own state, whose mouse drag and right-click wait for
/// the other gestures to give up instead of taking the press as soon as it
/// moves, or lasts.
///
/// Flutter offers no setting for that ([TapAndPanGestureRecognizer]'s
/// `eagerVictoryOnDrag`, which the region leaves on for a mouse), so this
/// reaches their factories in the [RawGestureDetector] the region builds,
/// under a [TapRegion] and a [CompositedTransformTarget] from Flutter 3.47 to
/// 3.52, and wraps them. Where it finds none, the region is Flutter's own:
/// `test/text_selection_area_test.dart` fails on a Flutter that moved it.
class _PatientRegionState extends SelectableRegionState {
  @override
  Widget build(BuildContext context) {
    final region = super.build(context);
    final gestures = _gesturesIn(region);
    final drag = gestures?[TapAndPanGestureRecognizer];
    if (drag != null && drag is! _PatientDrag) {
      gestures![TapAndPanGestureRecognizer] = _PatientDrag(drag);
    }
    final rightClick = gestures?.remove(TapGestureRecognizer);
    if (rightClick != null) {
      gestures![_PatientTap] = _PatientRightClick(rightClick);
    }
    return region;
  }

  static Map<Type, GestureRecognizerFactory>? _gesturesIn(Widget? widget) =>
      switch (widget) {
        RawGestureDetector(:final gestures) => gestures,
        SingleChildRenderObjectWidget(:final child) => _gesturesIn(child),
        ProxyWidget(:final child) => _gesturesIn(child),
        _ => null,
      };
}

/// Flutter's factory for the region's mouse drag, which then waits to be the
/// last gesture left before it takes a drag.
class const _PatientDrag(final GestureRecognizerFactory flutters)
    extends GestureRecognizerFactory<TapAndPanGestureRecognizer> {
  @override
  TapAndPanGestureRecognizer constructor() =>
      flutters.constructor() as TapAndPanGestureRecognizer;

  @override
  void initializer(TapAndPanGestureRecognizer instance) {
    flutters.initializer(instance);
    instance.eagerVictoryOnDrag = false;
  }
}

/// Flutter's factory for the region's right-click, which then waits to be the
/// last gesture left: over plain text, at once.
class const _PatientRightClick(final GestureRecognizerFactory flutters)
    extends GestureRecognizerFactory<_PatientTap> {
  @override
  _PatientTap constructor() => _PatientTap();

  @override
  void initializer(_PatientTap instance) => flutters.initializer(instance);
}

/// A tap that does not tell of its press before it has won it.
class _PatientTap extends TapGestureRecognizer {
  @override
  void didExceedDeadline() {}
}

/// What an `AdminScope` chose for the text of its page, for the modals opened
/// below it.
@internal
class const SelectableTextScope({
  super.key,
  required final bool selectable,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(SelectableTextScope old) =>
      old.selectable != selectable;
}

/// Wraps what a modal shows in a [TextSelectionArea] of its own where the
/// `AdminScope` around [context] selects text: a modal is built away from
/// the page that opened it and follows the page's choice all the same, in
/// an area apart, so a drag in it never selects the page behind. Read
/// [context] as the modal opens.
@internal
Widget Function(Widget child) carryTextSelection(BuildContext context) {
  final selectable =
      context
          .getInheritedWidgetOfExactType<SelectableTextScope>()
          ?.selectable ??
      false;
  return (child) => selectable ? TextSelectionArea(child: child) : child;
}
