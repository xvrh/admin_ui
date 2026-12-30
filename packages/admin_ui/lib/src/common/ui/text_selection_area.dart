import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../browser_copy.dart';
import 'browser_menu_hold.dart';
import 'hidden_html.dart';
import 'selected_text.dart';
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
/// Shift and a click selects the text up to it, and on a control only presses
/// that control. Under a [SelectionArea], one held a tenth of a second on a
/// button or a row's checkbox selects all the text before it.
///
/// A right-click waits the same way. One held a tenth of a second on a text
/// field reaches a [SelectionArea] too, which selects the text nearest to it
/// and can close the field's menu.
///
/// What is copied keeps the lines and the columns it has on the screen, with
/// a line break or a tab between two texts, so rows of a table paste into a
/// spreadsheet as rows: a [SelectionArea] puts them end to end. Text that is
/// not drawn is left out. A right-click or a double-click selects the word it
/// lands on, where a [SelectionArea] goes to the nearest one, however far:
/// off any text it selects nothing.
///
/// A press takes the keyboard to the area, as under a [SelectionArea], but
/// not from the widget it lands on: a table whose cell is clicked keeps its
/// arrow keys, and a text field whose own button is pressed its cursor. What
/// is selected there is copied all the same. In a browser, Tab does not stop
/// on the hidden element that a [SelectionArea] lays under its text for the
/// browser's own menu, nor does a click give it the keyboard.
///
/// In an area inside another, such as a `LogView` in a page, a press is the
/// inner one's alone, and text selected there lets go of what was selected
/// around it: one text is selected at a time, the one that is copied.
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

  late final _texts = _AreaTexts(isOverText: _isOverText);

  /// Keeps the content, with what is typed in it, when the region is a new one.
  final _content = GlobalKey();

  /// Counts the regions: the next number makes a new one.
  var _region = 0;

  /// Whether the browser's own menu was on as the region was last built.
  bool? _browserMenu;

  /// Whether the region keeps its content when the browser's menu has come or
  /// gone since it was built: Flutter gives the content a key for that. In
  /// Flutter 3.47 it has none, and the region would build a second one before
  /// the first goes, which breaks both. The area takes a new region there,
  /// where Shift and a click no longer extends an earlier selection.
  bool get _regionKeepsContent =>
      _content.currentContext
              ?.getInheritedWidgetOfExactType<
                SelectableRegionSelectionStatusScope
              >()
              ?.key
          is GlobalKey;

  @override
  void initState() {
    super.initState();
    keepTabsInBrowserCopy();
    browserMenuBackOn.addListener(_onBrowserMenuBack);
    _texts.addListener(_onTexts);
  }

  @override
  void dispose() {
    browserMenuBackOn.removeListener(_onBrowserMenuBack);
    _ownFocus.dispose();
    _texts.dispose();
    super.dispose();
  }

  /// Whether a selection was in the area's texts as of their last change.
  var _selects = false;

  /// Lets go of what is selected in the areas around this one as a selection
  /// starts here. The keyboard's move to this area does not: it stays inside
  /// them, and a region lets go only as the keyboard leaves it.
  void _onTexts() {
    final selects = _texts.value.status != .none;
    if (selects == _selects) return;
    _selects = selects;
    if (selects) letGoOfSelectionAround(context);
  }

  /// Builds the region again for the browser's menu, if a text field held it
  /// off the last time: the browser would find no word to copy.
  void _onBrowserMenuBack() {
    if (_browserMenu == false) setState(() {});
  }

  /// Whether selectable text is drawn at [position], or for a finger, which
  /// is not that precise, as near to it as a tap may stray.
  bool _isOverText(Offset position) {
    final area = context.findRenderObject()! as RenderBox;
    final reach = switch (defaultTargetPlatform) {
      .android || .fuchsia || .iOS => kTouchSlop,
      .linux || .macOS || .windows => 0.0,
    };
    return [
      Offset.zero,
      if (reach > 0) ...[
        Offset(-reach, 0),
        Offset(reach, 0),
        Offset(0, -reach),
        Offset(0, reach),
      ],
    ].any((away) {
      final hit = BoxHitTestResult();
      area.hitTest(hit, position: area.globalToLocal(position + away));
      return hit.path.any(
        (entry) => switch (entry) {
          BoxHitTestEntry(
            target: final RenderParagraph text,
            :final localPosition,
          ) =>
            text.registrar != null &&
                textBoxesOf(text).any((box) => box.contains(localPosition)),
          _ => entry.target is Selectable,
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    _texts.direction = Directionality.of(context);
    final browserMenu = kIsWeb && BrowserContextMenu.enabled;
    if (browserMenu != _browserMenu && !_regionKeepsContent) _region++;
    _browserMenu = browserMenu;
    return _PatientRegion(
      key: ValueKey(_region),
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
        key: _content,
        delegate: _texts,
        // In a browser the region lays its hidden element under the texts,
        // which keeps a press it takes until the release: a drag that starts
        // beside a text, or between two, would wait for it to the end.
        child: MetaData(
          behavior: browserMenu ? .opaque : .deferToChild,
          child: _LineKeys(
            child: adjustTouchTargetsInside(context, widget.child),
          ),
        ),
      ),
    );
  }
}

/// Gives ↑ and ↓, with Shift or without, back to the text field they are
/// pressed in.
///
/// A field inside Flutter's region asks the region about each key that moves
/// its caret, and the region hands the key back. For a move to the next line
/// it reads the field's action as one of another type, and throws: in an app
/// that does not run in a browser, the caret stayed where it was
/// (https://github.com/flutter/flutter/issues/192844).
///
/// This can go once the oldest Flutter the kit admits has mended it, which
/// `test/text_field_arrows_test.dart` tells.
class const _LineKeys({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      ExtendSelectionVerticallyToAdjacentLineIntent: _LineAction(context),
    },
    child: child,
  );
}

/// Passes a move to the next line on to the region, with the action of the
/// field that asks in the type the region reads.
///
/// The region looks for an app's own action above it before it hands the key
/// back, so one set there still counts, as for every other key.
///
/// Typed as the field's action is, which moves by a line and by a page: with
/// the type of the one intent it is registered under, it would throw as the
/// region does.
class _LineAction(
  /// Just inside the region, whose action is the nearest from here.
  final BuildContext inRegion,
) extends ContextAction<DirectionalCaretMovementIntent> {
  Action<Intent> _region(DirectionalCaretMovementIntent intent) =>
      Actions.find<Intent>(inRegion, intent: intent);

  @override
  bool isEnabled(
    DirectionalCaretMovementIntent intent, [
    BuildContext? context,
  ]) =>
      (callingAction?.isEnabled(intent) ?? true) &&
      _region(intent).isEnabled(intent);

  @override
  bool consumesKey(DirectionalCaretMovementIntent intent) =>
      _region(intent).consumesKey(intent);

  @override
  Object? invoke(
    DirectionalCaretMovementIntent intent, [
    BuildContext? context,
  ]) {
    final action = switch (callingAction) {
      null => _region(intent),
      final field =>
        Action<ExtendSelectionVerticallyToAdjacentLineIntent>.overridable(
          context: inRegion,
          defaultAction: CallbackAction(onInvoke: field.invoke),
        ),
    };
    return const ActionDispatcher().invokeAction(
      action,
      intent,
      context ?? inRegion,
    );
  }
}

/// The area's texts, a step between them and Flutter's region, which would
/// copy them end to end, select a word wherever it is asked to, and keep a
/// selection whose text has gone.
class _AreaTexts({
  /// Whether selectable text is drawn at a global position.
  required final bool Function(Offset position) isOverText,
}) extends StaticSelectionContainerDelegate {
  /// Which way the page reads.
  TextDirection direction = .ltr;

  @override
  SelectedContent? getSelectedContent() => joinSelected(selectables, direction);

  /// Flutter answers a right-click, a double-click or a triple one with the
  /// nearest text, wherever that is. On the web it is asked straight from the
  /// browser's event, before any gesture: so here, on the way to the texts.
  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) =>
      switch (event) {
        SelectWordSelectionEvent(:final globalPosition) ||
        SelectParagraphSelectionEvent(
          :final globalPosition,
        ) when !isOverText(globalPosition) => .end,
        _ => super.dispatchSelectionEvent(event),
      };

  // Lets a selection go once its text has all gone, as when a page replaces
  // the one it was made on. Flutter's keeps its place among the texts and
  // the points it was dragged between, and the texts that come there show
  // it.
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

/// Lets go of what is selected in every region around [context].
@internal
void letGoOfSelectionAround(BuildContext context) {
  for (final region in _regionsAround(context)) {
    region.clearSelection();
  }
}

/// The selection regions around [context], the nearest one first.
Iterable<SelectableRegionState> _regionsAround(BuildContext context) sync* {
  var region = context.findAncestorStateOfType<SelectableRegionState>();
  while (region != null) {
    yield region;
    region = region.context.findAncestorStateOfType<SelectableRegionState>();
  }
}

Widget _adaptiveContextMenu(
  BuildContext context,
  SelectableRegionState state,
) =>
    AdaptiveTextSelectionToolbar.selectableRegion(selectableRegionState: state);

class const _PatientRegion({
  super.key,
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
/// moves, or lasts, and whose presses leave the keyboard to the widget they
/// land on.
///
/// Flutter offers no setting for either ([TapAndPanGestureRecognizer]'s
/// `eagerVictoryOnDrag`, which the region leaves on for a mouse, and the
/// focus each press asks for), so this reaches their factories in the
/// [RawGestureDetector] the region builds, under a [TapRegion] and a
/// [CompositedTransformTarget] from Flutter 3.47 to 3.52, and wraps them.
/// Where it finds none, the region is Flutter's own:
/// `test/text_selection_area_test.dart` fails on a Flutter that moved it.
///
/// On the web the region also lays a hidden element under its text, which
/// takes a right-click for the browser's own menu: [quietHiddenHtml] keeps
/// the keyboard off it.
class _PatientRegionState extends SelectableRegionState {
  /// The press an area inside this one took: [_InnermostPress].
  PointerEvent? _inside;

  @override
  Widget build(BuildContext context) {
    final region = super.build(context);
    if (kIsWeb) {
      quietHiddenHtml(
        context,
        isContent: (widget) => widget is SelectableRegionSelectionStatusScope,
      );
    }
    final gestures = _gesturesIn(region);
    final drag = gestures?.remove(TapAndPanGestureRecognizer);
    if (drag != null) {
      gestures![_PatientPan] = _PatientDrag(drag, _mousePress, this);
    }
    final finger = gestures?[TapAndHorizontalDragGestureRecognizer];
    if (finger != null && finger is! _FingerTap) {
      gestures![TapAndHorizontalDragGestureRecognizer] = _FingerTap(
        finger,
        _press,
      );
    }
    final rightClick = gestures?.remove(TapGestureRecognizer);
    if (rightClick != null) {
      gestures![_PatientTap] = _PatientRightClick(
        rightClick,
        _mousePress,
        this,
      );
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

  /// Runs [flutters], the region's own answer to a press at [position], which
  /// takes the keyboard to the region, then hands it back at once to the
  /// widget that had it, or asked for it on that same press, where the press
  /// is on that widget, or on a button of the text field it is.
  void _press(Offset position, VoidCallback flutters) {
    FocusNode? holder = FocusScope.of(context, createDependency: false);
    while (holder is FocusScopeNode) {
      holder = holder.focusedChild;
    }
    flutters();
    if (holder != null &&
        holder != widget.focusNode &&
        _isUnder(position, holder)) {
      holder.requestFocus();
    }
  }

  /// A press of the mouse, which lets go of what is selected around this
  /// region also where it selects nothing here, as below the last line of a
  /// log: the region has the keyboard then, and nothing would be copied. A
  /// finger's may be the start of a scroll, which keeps it.
  void _mousePress(Offset position, VoidCallback flutters) {
    _press(position, flutters);
    letGoOfSelectionAround(context);
  }

  /// Whether [node]'s widget is under [position], in this region, or what
  /// Flutter counts as part of the text field that [node] is: a press there
  /// is not one outside the field, and leaves it its cursor.
  bool _isUnder(Offset position, FocusNode node) {
    final target = node.context?.findRenderObject();
    final field = node.context
        ?.findAncestorWidgetOfExactType<EditableText>()
        ?.groupId;
    final region = context.findRenderObject()! as RenderBox;
    final hit = BoxHitTestResult();
    region.hitTest(hit, position: region.globalToLocal(position));
    return hit.path.any(
      (entry) => switch (entry.target) {
        RenderTapRegion(:final groupId?) when groupId == field => true,
        final under => under == target,
      },
    );
  }
}

/// A mouse gesture of a region that leaves a press to the area inside it that
/// the press lands in.
///
/// Both wait to be the last gesture left. With both waiting, neither ever is:
/// a drag over the text of the inner area selected nothing at all. A press
/// reaches what is inside first, so the inner one can tell those around it.
mixin _InnermostPress on GestureRecognizer {
  late _PatientRegionState region;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      !identical(event.original ?? event, region._inside) &&
      super.isPointerAllowed(event as PointerDownEvent);

  @override
  void addPointer(PointerDownEvent event) {
    // Also a press this gesture is not free for, as while a double-click may
    // still come of the one before: it is no more the page's for that.
    for (final around in _regionsAround(region.context)) {
      if (around is _PatientRegionState) {
        around._inside = event.original ?? event;
      }
    }
    super.addPointer(event);
  }
}

/// Runs what the region does of a press at a global position.
typedef _Press = void Function(Offset position, VoidCallback flutters);

/// Flutter's factory for the region's mouse drag, which then waits to be the
/// last gesture left before it takes a drag.
class const _PatientDrag(
  final GestureRecognizerFactory flutters,
  final _Press press,
  final _PatientRegionState region,
) extends GestureRecognizerFactory<_PatientPan> {
  @override
  _PatientPan constructor() => _PatientPan(supportedDevices: const {.mouse});

  @override
  void initializer(_PatientPan instance) {
    flutters.initializer(instance);
    instance.region = region;
    instance.eagerVictoryOnDrag = false;
    _pressWith(instance, press);
    instance.holdShifted();
  }
}

/// The region's mouse drag, whose press with Shift waits to win before the
/// selection grows to it: Flutter tells of a press held a tenth of a second
/// while a button under it still wants it, and Shift and a click on a row's
/// checkbox would select the text of every row before it.
class _PatientPan({super.supportedDevices})
    extends TapAndPanGestureRecognizer
    with _InnermostPress {
  var _shifted = false;
  var _won = false;
  VoidCallback? _held;

  void holdShifted() {
    final down = onTapDown;
    if (down == null) return;
    onTapDown = (details) {
      if (_shifted && !_won) {
        _held = () => down(details);
      } else {
        down(details);
      }
    };
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _shifted = HardwareKeyboard.instance.isShiftPressed;
    _won = false;
    _held = null;
    super.addAllowedPointer(event);
  }

  @override
  void acceptGesture(int pointer) {
    _won = true;
    _held?.call();
    _held = null;
    super.acceptGesture(pointer);
  }
}

/// Flutter's factory for a finger's tap on the region.
class const _FingerTap(
  final GestureRecognizerFactory flutters,
  final _Press press,
) extends GestureRecognizerFactory<TapAndHorizontalDragGestureRecognizer> {
  @override
  TapAndHorizontalDragGestureRecognizer constructor() =>
      flutters.constructor() as TapAndHorizontalDragGestureRecognizer;

  @override
  void initializer(TapAndHorizontalDragGestureRecognizer instance) {
    flutters.initializer(instance);
    _pressWith(instance, press);
  }
}

void _pressWith(BaseTapAndDragGestureRecognizer tap, _Press press) {
  final flutters = tap.onTapDown;
  if (flutters == null) return;
  tap.onTapDown = (details) =>
      press(details.globalPosition, () => flutters(details));
}

/// Flutter's factory for the region's right-click, which then waits to be the
/// last gesture left: over plain text, at once.
class const _PatientRightClick(
  final GestureRecognizerFactory flutters,
  final _Press press,
  final _PatientRegionState region,
) extends GestureRecognizerFactory<_PatientTap> {
  @override
  _PatientTap constructor() => _PatientTap();

  @override
  void initializer(_PatientTap instance) {
    flutters.initializer(instance);
    instance.region = region;
    final down = instance.onSecondaryTapDown;
    if (down == null) return;
    instance.onSecondaryTapDown = (details) =>
        press(details.globalPosition, () => down(details));
  }
}

/// A tap that does not tell of its press before it has won it.
class _PatientTap extends TapGestureRecognizer with _InnermostPress {
  @override
  void didExceedDeadline() {}
}

/// Whether text is selected around [context]: Shift with an arrow, Home or
/// End then grows the selection, so a widget that moves with those keys
/// leaves them to it.
@internal
bool hasSelectedText(BuildContext context) => switch (context
    .getInheritedWidgetOfExactType<SelectionRegistrarScope>()
    ?.registrar) {
  final SelectionHandler texts => texts.value.status == .uncollapsed,
  _ => false,
};

/// Whether text is selected in a selection region around [context], Flutter's
/// own too: the copy shortcut takes it as long as the keyboard stays there.
@internal
bool textIsSelectedAround(BuildContext context) => _regionsAround(context).any(
  // What a region tells of its selection: a click, which selects nothing,
  // leaves nothing to copy.
  (region) => region.contextMenuButtonItems.any((item) => item.type == .copy),
);

/// What an `AdminScope` chose for the text of its page, for the modals and
/// the popovers opened below it.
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

/// Wraps what a modal shows, or a popover with text to read, in a
/// [TextSelectionArea] of its own where the `AdminScope` around [context]
/// selects text: a modal is built away from the page that opened it and
/// follows the page's choice all the same, in an area apart, so a drag in it
/// never selects the page behind. Read [context] as the modal opens.
@internal
Widget Function(Widget child) carryTextSelection(
  BuildContext context, {
  ValueChanged<SelectedContent?>? onSelectionChanged,
}) {
  final selectable =
      context
          .getInheritedWidgetOfExactType<SelectableTextScope>()
          ?.selectable ??
      false;
  return (child) => selectable
      ? TextSelectionArea(onSelectionChanged: onSelectionChanged, child: child)
      : child;
}
