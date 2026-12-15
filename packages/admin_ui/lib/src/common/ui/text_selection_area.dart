import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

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
/// Wrap an app's pages in one where a [SelectionArea] would go; it takes the
/// same arguments. The kit's own selectable views use it.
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
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _PatientRegion(
    selectionControls:
        selectionControls ??
        switch (Theme.of(context).platform) {
          .android || .fuchsia => materialTextSelectionHandleControls,
          .linux || .windows => desktopTextSelectionHandleControls,
          .iOS => cupertinoTextSelectionHandleControls,
          .macOS => cupertinoDesktopTextSelectionHandleControls,
        },
    focusNode: focusNode,
    contextMenuBuilder: contextMenuBuilder,
    magnifierConfiguration:
        magnifierConfiguration ?? TextMagnifier.adaptiveMagnifierConfiguration,
    onSelectionChanged: onSelectionChanged,
    child: child,
  );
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

/// [SelectableRegion]'s own state, whose mouse drag waits for the other
/// gestures to give up instead of taking the press as soon as it moves.
///
/// Flutter offers no setting for that ([TapAndPanGestureRecognizer]'s
/// `eagerVictoryOnDrag`, which the region leaves on for a mouse), so this
/// reaches the drag's factory in the [RawGestureDetector] the region builds,
/// under a [TapRegion] and a [CompositedTransformTarget] from Flutter 3.47 to
/// 3.52, and wraps it. Where it finds none, the region is Flutter's own:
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
