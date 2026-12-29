/// @docImport '../../theme/palette.dart';
/// @docImport 'menu.dart';
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../theme/sizes.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../text_metrics.dart';
import 'field_chrome.dart';
import 'input_decoration.dart';
import 'kept_selection.dart';
import 'popover.dart';
import 'popover_menu.dart';
import 'spinner.dart';
import 'tappable.dart';

/// The keyboard model of a listbox — a select's option list, a mention's
/// suggestions: how many options there are, which one is highlighted (the active
/// option the keyboard acts on) and which one is selected.
///
/// Focus never moves onto the options. Whoever holds it — a text field, a
/// select's filter box, the list itself — passes its key events to
/// [handleKey], and the highlighted [ListboxOption] reads as focused to
/// assistive technology (the active-descendant pattern). A [Listbox] scrolls
/// the highlight into view as the keyboard moves it.
///
/// The keys: ArrowDown/ArrowUp move the highlight and wrap, Home/End jump to
/// the first/last option, PageDown/PageUp move by [pageSize] without
/// wrapping, Enter (and Space, outside a text field) activate the highlighted
/// option through [onActivate], and letters typed within a second of each
/// other jump to the option whose label starts with them — Radix's typeahead,
/// also outside a text field only. Options that [reset]'s `enabledOf` rules
/// out are skipped.
class ListboxController({
  /// Called with the highlighted option's index on Enter, or Space.
  var ValueChanged<int>? onActivate,

  /// How far PageDown and PageUp move the highlight.
  final int pageSize = 10,
}) extends ChangeNotifier {
  static const _typeaheadWindow = Duration(seconds: 1);

  int _count = 0;
  int? _highlighted;
  int? _selected;
  String Function(int index)? _labelOf;
  bool Function(int index)? _enabledOf;

  int? _revealIndex;
  bool _revealCenter = false;
  bool _fromKeyboard = false;

  String _typed = '';
  Timer? _typedReset;

  /// The number of options.
  int get count => _count;

  /// The option the keyboard acts on, or null when there is none.
  int? get highlighted => _highlighted;

  /// The selected option, where the highlight starts; null when none is.
  int? get selected => _selected;

  /// Whether the last highlight move came from a key rather than the pointer.
  bool get highlightFromKeyboard => _fromKeyboard;

  /// Takes a new set of options — on open, or as a query changes them — with
  /// the highlight on [highlight], else on [selected], else on the first
  /// enabled option, scrolled into view. [labelOf] feeds the typeahead.
  void reset(
    int count, {
    int? selected,
    int? highlight,
    String Function(int index)? labelOf,
    bool Function(int index)? enabledOf,
  }) {
    _count = count;
    _selected = _valid(selected);
    _labelOf = labelOf;
    _enabledOf = enabledOf;
    _typed = '';
    final start = _valid(highlight) ?? _selected ?? _step(-1, 1);
    _highlighted = start != null && _enabled(start) ? start : _step(-1, 1);
    _fromKeyboard = false;
    _requestReveal(center: true);
    notifyListeners();
  }

  /// Updates the options in place — a toggled check, a cap reached — keeping
  /// the highlight where it is while it stays valid.
  void update(
    int count, {
    int? selected,
    String Function(int index)? labelOf,
    bool Function(int index)? enabledOf,
  }) {
    _count = count;
    _selected = _valid(selected);
    _labelOf = labelOf;
    _enabledOf = enabledOf;
    final h = _valid(_highlighted);
    _highlighted = h != null && _enabled(h) ? h : _step(-1, 1);
    notifyListeners();
  }

  /// Moves the highlight to [index] — from the pointer unless [keyboard],
  /// which also scrolls it into view.
  void highlight(int? index, {bool keyboard = false}) {
    final next = _valid(index);
    if (next != null && !_enabled(next)) return;
    if (next == _highlighted && !keyboard) return;
    _highlighted = next;
    _fromKeyboard = keyboard;
    if (keyboard) _requestReveal(center: false);
    notifyListeners();
  }

  /// Moves the highlight [delta] enabled options along, wrapping at the ends.
  void moveBy(int delta) {
    if (_count == 0) return;
    var at = _highlighted;
    for (var i = 0; i < delta.abs(); i++) {
      at = _step(at, delta.sign) ?? at;
    }
    if (at != null) highlight(at, keyboard: true);
  }

  /// Highlights the first enabled option.
  void first() => highlight(_step(-1, 1), keyboard: true);

  /// Highlights the last enabled option.
  void last() => highlight(_step(_count, -1), keyboard: true);

  /// Moves the highlight [pages] times [pageSize] options, stopping at the
  /// ends rather than wrapping.
  void page(int pages) {
    if (_count == 0) return;
    final target = ((_highlighted ?? -1) + pages * pageSize).clamp(
      0,
      _count - 1,
    );
    var at = target;
    // The nearest enabled option at or before the target, going the way the
    // page moved.
    while (at >= 0 && at < _count && !_enabled(at)) {
      at -= pages.sign;
    }
    if (at < 0 || at >= _count) {
      at = pages > 0 ? (_step(_count, -1) ?? -1) : (_step(-1, 1) ?? -1);
    }
    if (at >= 0) highlight(at, keyboard: true);
  }

  /// Drives the model from a key event; see [ListboxController]. With
  /// [textInput] focus is in a text field, which keeps Space and letters for
  /// itself.
  KeyEventResult handleKey(KeyEvent event, {bool textInput = false}) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final modified =
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed;
    if (modified) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.arrowDown) {
      moveBy(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      moveBy(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      first();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      last();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      page(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageUp) {
      page(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      return _activate(event);
    }
    if (textInput) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.space && _typed.isEmpty) {
      return _activate(event);
    }
    final char = event.character;
    if (char != null &&
        char.length == 1 &&
        (char.trim().isNotEmpty || _typed.isNotEmpty)) {
      typeahead(char);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Radix's typeahead: characters typed within a second of each other build
  /// a prefix; a repeated single letter cycles through the options starting
  /// with it.
  void typeahead(String char) {
    _typedReset?.cancel();
    _typedReset = Timer(_typeaheadWindow, () => _typed = '');
    _typed += char.toLowerCase();
    final labelOf = _labelOf;
    if (labelOf == null || _count == 0) return;
    final repeated = _typed.split('').every((c) => c == _typed[0]);
    final search = repeated ? _typed[0] : _typed;
    final current = _highlighted;
    final start = current ?? 0;
    for (var k = 0; k < _count; k++) {
      final i = (start + k) % _count;
      // One letter looks past the current option, so repeating it cycles.
      if (search.length == 1 && i == current) continue;
      if (_enabled(i) && labelOf(i).toLowerCase().startsWith(search)) {
        highlight(i, keyboard: true);
        return;
      }
    }
  }

  /// Activates the highlighted option once per press: a held key's repeats
  /// are swallowed.
  KeyEventResult _activate(KeyEvent event) {
    final index = _highlighted;
    final onActivate = this.onActivate;
    if (index == null || onActivate == null) return KeyEventResult.ignored;
    if (event is KeyDownEvent) onActivate(index);
    return KeyEventResult.handled;
  }

  /// The pending scroll target, handed to the [Listbox] once.
  (int, bool)? _takeReveal() {
    final index = _revealIndex;
    if (index == null) return null;
    _revealIndex = null;
    return (index, _revealCenter);
  }

  void _requestReveal({required bool center}) {
    _revealIndex = _highlighted;
    _revealCenter = center;
  }

  int? _valid(int? index) =>
      index != null && index >= 0 && index < _count ? index : null;

  bool _enabled(int index) => _enabledOf?.call(index) ?? true;

  /// The next enabled option after [from] going [direction], wrapping; null
  /// when none is enabled.
  int? _step(int? from, int direction) {
    if (_count == 0) return null;
    var at = from ?? (direction > 0 ? -1 : _count);
    for (var k = 0; k < _count; k++) {
      at = (at + direction) % _count;
      if (at < 0) at += _count;
      if (_enabled(at)) return at;
    }
    return null;
  }

  @override
  void dispose() {
    _typedReset?.cancel();
    super.dispose();
  }
}

/// The scrolling list of a listbox: builds [itemCount] rows lazily (usually
/// [ListboxOption]s) and scrolls the [controller]'s highlight into view —
/// centred when a new set of options opens on it, just into view as the
/// keyboard moves it — keeping the list's [padding] clear at either end.
///
/// With a [focusNode] the list is itself the focus target — a select without
/// a filter box — and drives [controller] from the keys it receives, after
/// [onKeyEvent] passes on them. Without one it takes no focus; the control
/// that holds it calls [ListboxController.handleKey].
///
/// As the keyboard moves the highlight, the new option is announced ("Banana,
/// 2 of 3") while a screen reader is on, since focus stays where it is.
///
/// With [groupOf] the options are listed under headings: see there.
///
/// It takes the width it is given. Its rows are built as they scroll into
/// view, so it cannot say how wide the widest is: on a [PopoverMenuSurface],
/// give the surface a width, the trigger's or the widest row's from
/// [ListboxOption.widthOf], as [ListboxMenu] does. A surface left to size
/// itself to the list is an error, which says so.
class const Listbox({
  super.key,
  required final ListboxController controller,
  required final int itemCount,
  required final IndexedWidgetBuilder itemBuilder,

  /// Around the rows; [PopoverMenuSurface.rowInset] on every side when null,
  /// which keeps them clear of the surface's corners.
  final EdgeInsetsGeometry? padding,

  /// Makes the list the focus target; see [Listbox].
  final FocusNode? focusNode,

  /// Sees the list's keys first, when it has a [focusNode].
  final FocusOnKeyEventCallback? onKeyEvent,

  /// Names the list for assistive technology.
  final String? semanticLabel,

  /// The group option `index` is listed under, or null for none. A heading
  /// with the group's label, styled as a [MenuHeader], is drawn above each
  /// option whose group is not the one before it's. The options stay in the
  /// order given, so list a group's options together, and the ones with no
  /// group first: one listed after a group reads as part of it.
  ///
  /// A heading is not an option. The [controller] counts and moves through
  /// the options only, so the keys, the typeahead and "n of m" never reach
  /// it, and it takes neither the pointer's highlight nor a tap. Screen
  /// readers hear it as a heading.
  final String? Function(int index)? groupOf,
}) extends StatefulWidget {
  @override
  State<Listbox> createState() => _ListboxState();
}

class _ListboxState extends State<Listbox> {
  late final ScrollController _scroll;
  final _rows = <int, GlobalKey>{};
  int? _announced;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController();
    widget.controller.addListener(_onChange);
    _scheduleReveal();
  }

  @override
  void didUpdateWidget(Listbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_onChange);
      widget.controller.addListener(_onChange);
    }
    _rows.removeWhere((index, _) => index >= widget.itemCount);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _scroll.dispose();
    super.dispose();
  }

  void _onChange() {
    _scheduleReveal();
    _announce();
  }

  void _scheduleReveal() {
    final reveal = widget.controller._takeReveal();
    if (reveal == null) return;
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _reveal(reveal.$1, center: reveal.$2),
    );
  }

  /// Scrolls row [index] into view. A row the lazy list has not built yet is
  /// first brought near by an estimate, then aligned once it is.
  void _reveal(int index, {required bool center, int attempt = 0}) {
    if (!mounted || !_scroll.hasClients || index >= widget.itemCount) return;
    final position = _scroll.position;
    // A list whose layout failed has no extent to scroll in, and the failure
    // is already reported.
    if (!position.hasContentDimensions) return;
    final box = _rows[index]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) {
      if (attempt > 3 || widget.itemCount == 0) return;
      final padding = _padding.vertical;
      final extent =
          (position.maxScrollExtent + position.viewportDimension - padding) /
          widget.itemCount;
      position.jumpTo(
        (_padding.top +
                extent * index -
                (position.viewportDimension - extent) / 2)
            .clamp(position.minScrollExtent, position.maxScrollExtent),
      );
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _reveal(index, center: center, attempt: attempt + 1),
      );
      return;
    }
    final viewport = RenderAbstractViewport.of(box);
    final top = viewport.getOffsetToReveal(box, 0).offset - _padding.top;
    final bottom = viewport.getOffsetToReveal(box, 1).offset + _padding.bottom;
    var target = position.pixels;
    if (target > top || target < bottom) {
      target = center
          ? viewport.getOffsetToReveal(box, 0.5).offset
          : (target > top ? top : bottom);
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target != position.pixels) position.jumpTo(target);
  }

  void _announce() {
    final controller = widget.controller;
    final index = controller.highlighted;
    final announce =
        controller.highlightFromKeyboard &&
        index != null &&
        index != _announced &&
        SemanticsBinding.instance.semanticsEnabled;
    _announced = index;
    final label = index == null ? null : controller._labelOf?.call(index);
    if (!announce || label == null) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      context.adminL10n.inputs.optionOf(label, index + 1, controller.count),
      Directionality.of(context),
    );
  }

  GlobalKey _keyFor(int index) => _rows[index] ??= GlobalKey();

  /// The group whose heading opens at option [index], if one does.
  String? _headingAt(int index) {
    final groupOf = widget.groupOf;
    final group = groupOf?.call(index);
    if (group == null || (index > 0 && groupOf!(index - 1) == group)) {
      return null;
    }
    return group;
  }

  /// [Listbox.padding] in the ambient direction.
  EdgeInsets get _padding =>
      (widget.padding ?? EdgeInsets.all(PopoverMenuSurface.rowInset(context)))
          .resolve(Directionality.of(context));

  @override
  Widget build(BuildContext context) {
    Widget list = _WidthIsGiven(
      child: ListView.builder(
        controller: _scroll,
        shrinkWrap: true,
        padding: _padding,
        itemCount: widget.itemCount,
        // A heading shares its first option's row, so revealing the option
        // brings its heading into view with it.
        itemBuilder: (context, index) {
          final option = widget.itemBuilder(context, index);
          final group = _headingAt(index);
          return KeyedSubtree(
            key: _keyFor(index),
            child: group == null
                ? option
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [_GroupHeading(group), option],
                  ),
          );
        },
      ),
    );
    list = Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticLabel,
      child: list,
    );
    final focusNode = widget.focusNode;
    if (focusNode == null) return list;
    return Focus(
      focusNode: focusNode,
      onKeyEvent: (node, event) {
        final own = widget.onKeyEvent?.call(node, event);
        if (own != null && own != KeyEventResult.ignored) return own;
        return widget.controller.handleKey(event);
      },
      child: list,
    );
  }
}

class const _GroupHeading(final String label) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      header: true,
      child: MenuGroupLabel(label, inset: ListboxOption.contentInset(context)),
    );
  }
}

/// Answers whatever asks a [Listbox] how wide it would like to be.
///
/// The viewport under it refuses in words that name neither the [Listbox] nor
/// what asked. This names both, and says what to pass instead.
class const _WidthIsGiven({required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWidthIsGiven();
}

class _RenderWidthIsGiven extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => _refuse();

  @override
  double computeMaxIntrinsicWidth(double height) => _refuse();

  /// Throws where assertions run, as the viewport does, and answers 0 where
  /// they do not. A check of the intrinsic sizes themselves
  /// ([debugCheckIntrinsicSizes]) is answered, not refused.
  double _refuse() {
    assert(() {
      if (RenderObject.debugCheckingIntrinsics) return true;
      throw FlutterError.fromParts([
        // Not user-facing: a debug-build report for the developer.
        ErrorSummary('A Listbox cannot say how wide it would like to be.'),
        ErrorDescription(
          // Not user-facing: a debug-build report for the developer.
          'It builds its rows as they scroll into view, so it has not seen '
          'its widest one. Something above it sizes itself to its content '
          'and asked: a PopoverMenuSurface with no width does.',
        ),
        ErrorHint(
          // Not user-facing: a debug-build report for the developer.
          'Give that surface a width: its trigger\'s, from '
          'PopoverController.anchorWidth, or the widest row\'s, from '
          'ListboxOption.widthOf. A ListboxMenu is the surface and the list '
          'together, and does both.',
        ),
      ]);
    }());
    return 0;
  }
}

/// One row of a [Listbox]: [label] with an optional [description] under it
/// and [leading] glyph, at least the medium control height, on the theme's
/// small radius. The label and the description each take up to two lines
/// before an ellipsis. The [controller]'s highlight fills it with
/// [AdminPalette.listHighlight]; the pointer moving over it moves the highlight
/// there. A [selected] row shows a trailing check — or, with [checkbox] (a
/// multi-select), [leading] is the checkbox and there is none.
///
/// Announced as a button with its selected (or checked) state, "n of m" as
/// its hint, and as focused while highlighted, since focus itself stays in
/// the control that drives the list. A disabled row takes neither the
/// highlight nor taps.
class const ListboxOption({
  super.key,
  required final ListboxController controller,
  required final int index,
  required final String label,
  final String? description,
  final Widget? leading,
  final bool selected = false,
  final bool enabled = true,

  /// A multi-select row: [leading] shows the check, announced as checked.
  final bool checkbox = false,

  /// Replaces [label]'s text — styled content such as a "Create …" row — while
  /// [label] still names the row.
  final Widget? title,
  final VoidCallback? onTap,
}) extends StatelessWidget {
  /// The inset a row's content keeps from its highlight's edge, so under a
  /// [Listbox]'s default padding its text lines up with a field trigger's —
  /// the popover's hairline border, where it has one, is painted over its
  /// content, not around it.
  static double contentInset(BuildContext context) => math.max(
    0,
    context.sizes.fieldPaddingX - PopoverMenuSurface.rowInset(context),
  );

  /// The width a row needs to show [label] and [description] on one line
  /// each, after a [leading] widget that wide (none when 0) and before the
  /// check of a selected row, which a [checkbox] row does not take. The label
  /// is measured in the weight a selected row gives it, so the widest row
  /// holds whichever one is selected.
  static double widthOf(
    BuildContext context, {
    required String label,
    String? description,
    double leading = 0,
    bool checkbox = false,
  }) {
    final sizes = context.sizes;
    final type = context.type;
    final style = checkbox
        ? type.fieldText
        : type.weighted(type.fieldText, type.spec.strong);
    var text = textWidthOf(context, label, style);
    if (description != null) {
      text = math.max(text, textWidthOf(context, description, type.caption));
    }
    return 2 * contentInset(context) +
        (leading > 0
            ? math.max(leading, sizes.fieldIcon) + sizes.fieldIconGap
            : 0) +
        text +
        (checkbox ? 0 : sizes.fieldIconGap + sizes.fieldIcon);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _build(context, controller.highlighted == index),
    );
  }

  Widget _build(BuildContext context, bool highlighted) {
    final colors = context.colors;
    final sizes = context.sizes;
    final type = context.type;
    final live = enabled && onTap != null;
    final fill = highlighted && enabled ? colors.listHighlight : null;
    final labelStyle =
        (selected && !checkbox
                ? type.weighted(type.fieldText, type.spec.strong)
                : type.fieldText)
            .copyWith(
              color: enabled ? colors.foreground : colors.foregroundSubtle,
            );
    final line = (labelStyle.fontSize ?? 13) * (labelStyle.height ?? 1.5);
    final inset = contentInset(context);

    Widget content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[
          SizedBox(
            height: line,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: sizes.fieldIcon),
              child: Center(child: leading),
            ),
          ),
          Gap(sizes.fieldIconGap),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              title ??
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
              if (description != null)
                Text(
                  description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type.caption.copyWith(
                    color: enabled
                        ? colors.readableOn(
                            colors.foregroundMuted,
                            surfaces: [colors.surface, colors.listHighlight],
                          )
                        : colors.foregroundSubtle,
                  ),
                ),
            ],
          ),
        ),
        if (selected && !checkbox) ...[
          Gap(sizes.fieldIconGap),
          SizedBox(
            height: line,
            child: Icon(
              context.icons.check,
              size: sizes.fieldIcon,
              color: enabled ? colors.primaryText : colors.foregroundSubtle,
            ),
          ),
        ],
      ],
    );

    content = Container(
      constraints: BoxConstraints(minHeight: sizes.medium),
      padding: EdgeInsets.symmetric(
        horizontal: inset,
        vertical: AdminSpacing.sm,
      ),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(context.radii.radiusSmall),
      ),
      child: content,
    );

    return Semantics(
      container: true,
      button: checkbox ? null : true,
      selected: checkbox ? null : selected,
      checked: checkbox ? selected : null,
      enabled: live,
      focused: highlighted,
      label: description == null ? label : '$label\n$description',
      hint: context.adminL10n.countOf(index + 1, controller.count),
      onTap: live ? onTap : null,
      excludeSemantics: true,
      child: CursorRegion(
        cursor: live ? SystemMouseCursors.click : SystemMouseCursors.basic,
        // Movement, not entry: a row the list scrolls under a still pointer
        // must not take the highlight from the keyboard.
        onHover: (_) {
          if (enabled && !highlighted) controller.highlight(index);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: live ? onTap : null,
          child: content,
        ),
      ),
    );
  }
}

/// The option of a picker that makes a value of the [text] typed:
/// "Create “text”" ([label] in its place), the text in bold, in the primary
/// ink. While [busy] a spinner leads it and it takes no pick; with [failed]
/// it says "Couldn’t create “text”" over "Retry", in the danger ink, and
/// picking it tries again.
@internal
class const ListboxCreateOption({
  super.key,
  required final ListboxController controller,
  required final int index,
  required final String text,
  final String? label,
  final bool busy = false,
  final bool failed = false,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  /// The row's name for assistive technology and type-ahead.
  static String labelOf(
    BuildContext context,
    String text, {
    String? label,
    bool failed = false,
  }) {
    final messages = context.adminL10n.fields;
    return failed
        ? messages.couldNotCreateOption(text)
        : label ?? messages.createOption(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (failed) {
      return Semantics(
        liveRegion: true,
        child: ListboxOption(
          controller: controller,
          index: index,
          label: labelOf(context, text, failed: true),
          description: context.adminL10n.retry,
          leading: Icon(
            context.icons.error,
            size: context.sizes.fieldIcon,
            color: colors.dangerText,
          ),
          onTap: onTap,
        ),
      );
    }
    final label = labelOf(context, text, label: this.label);
    return ListboxOption(
      controller: controller,
      index: index,
      label: label,
      enabled: !busy,
      leading: busy
          ? Spinner(size: context.sizes.fieldIcon, announce: false)
          : Icon(
              context.icons.add,
              size: context.sizes.fieldIcon,
              color: colors.primaryText,
            ),
      title: title(context, label, text),
      onTap: onTap,
    );
  }

  /// [label] in the primary ink, the quoted [text] in it in bold.
  static Widget title(BuildContext context, String label, String text) {
    final colors = context.colors;
    // The message places the quoted value; it is found again to embolden it.
    final quoted = context.adminL10n.fields.quoted(text);
    final at = label.indexOf(quoted);
    return Text.rich(
      TextSpan(
        children: at < 0
            ? [TextSpan(text: label)]
            : [
                TextSpan(text: label.substring(0, at)),
                TextSpan(
                  text: quoted,
                  style: context.type.weighted(
                    context.type.fieldText.copyWith(color: colors.primaryText),
                    FontWeight.w600,
                  ),
                ),
                TextSpan(text: label.substring(at + quoted.length)),
              ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.fieldText.copyWith(color: colors.primaryText),
    );
  }
}

/// A field dropdown's content — a select's, a multi-select's: a [Listbox]
/// under an optional filter box, with [emptyText] (or [message]) when there
/// are no rows and an optional [footer] line, on a [PopoverMenuSurface] as wide as the
/// trigger ([anchorWidth]) but at least [minWidth], and wider when its
/// options need it ([optionsWidth]) — and the focus model around it.
///
/// As it opens, focus moves into it: onto the filter box when there is one
/// ([onFilterChanged] set), whose ArrowUp/ArrowDown, Home/End,
/// PageUp/PageDown and Enter drive the [controller]; otherwise onto the list
/// itself, which also takes Space and typeahead. Tab closes the popover and
/// moves on from its trigger (Shift+Tab back), and Escape returns focus to
/// the trigger. [onKeyEvent] sees those keys first.
class const ListboxMenu({
  super.key,
  required final ListboxController controller,
  required final int itemCount,
  required final IndexedWidgetBuilder itemBuilder,

  /// The trigger's width, from [PopoverController.anchorWidth].
  required final double? anchorWidth,

  /// Called with the option Enter (or Space) activates. With [closeOnSelect]
  /// the popover then closes and hands focus back to its trigger.
  required final ValueChanged<int> onSelect,
  final bool closeOnSelect = true,
  final double maxHeight = 360,

  /// The width the widest option needs, from [ListboxOption.widthOf]. The
  /// menu grows past its trigger to hold it, up to [maxWidth] and the width
  /// of the screen, and a longer option wraps onto a second line. Asked as
  /// the menu opens, and again when the theme or the text size changes; the
  /// menu stays the trigger's width when null.
  final double Function(BuildContext context)? optionsWidth,

  /// Shows the filter box and reports its text as it changes.
  final ValueChanged<String>? onFilterChanged,

  /// The filter box's text, for a host that clears it itself; the menu keeps
  /// its own, fresh on every open, when null.
  final TextEditingController? filterController,

  /// The filter box's placeholder; the localized "Filter…" when null.
  final String? filterHint,

  /// Shown at the end of the filter box, such as a spinner while a search
  /// runs.
  final Widget? filterSuffix,

  /// Shown in place of the list while [itemCount] is 0; the localized "No
  /// matches" when null.
  final String? emptyText,

  /// Shown in place of the list while [itemCount] is 0, instead of
  /// [emptyText]: a search still running, or one that failed.
  final Widget? message,

  /// Lists the options under headings; see [Listbox.groupOf].
  final String? Function(int index)? groupOf,

  /// Sees each key that reaches the filter box or the list before the
  /// [controller] does; one it handles goes no further.
  final FocusOnKeyEventCallback? onKeyEvent,

  /// A caption line below the list, after a separator — "12 of 500" — with
  /// an optional leading [footerIcon].
  final String? footer,
  final IconData? footerIcon,

  /// Names the list for assistive technology.
  final String? semanticLabel,
}) extends StatefulWidget {
  /// The narrowest the menu gets, beside a narrower trigger.
  static const minWidth = 200.0;

  /// The widest the menu grows to hold its options, beside a narrower
  /// trigger.
  static const maxWidth = 480.0;

  @override
  State<ListboxMenu> createState() => _ListboxMenuState();
}

/// The gap around a [ListboxMenu]'s filter box, and around a picker's search
/// box drawn as one: concentric with the surface's corners, and never under
/// the 6 it keeps under a small menu radius.
@internal
double listboxFilterInset(BuildContext context) => PopoverMenuSurface.insetFor(
  context,
  context.radii.radiusField,
  min: AdminSpacing.sm,
);

class _ListboxMenuState extends State<ListboxMenu> {
  final _ownFilter = TextEditingController();
  TextEditingController get _filter => widget.filterController ?? _ownFilter;
  final _filterNode = FocusNode(debugLabel: 'Listbox filter');
  final _listNode = FocusNode(debugLabel: 'Listbox', skipTraversal: true);

  bool get _filtered => widget.onFilterChanged != null;

  /// [ListboxMenu.optionsWidth] as last asked: measuring every option on
  /// every keystroke in the filter box would cost a long list its typing.
  double? _optionsWidth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _optionsWidth = null;
  }

  /// The trigger's width, at least [ListboxMenu.minWidth], grown to the
  /// options' up to [ListboxMenu.maxWidth] and the room across the screen.
  double _width(BuildContext context) {
    final anchor = widget.anchorWidth;
    final trigger = anchor == null || !anchor.isFinite
        ? ListboxMenu.minWidth
        : math.max(anchor, ListboxMenu.minWidth);
    final measure = widget.optionsWidth;
    if (measure == null) return trigger;
    final screen = Popover.availableSizeOf(context)?.width ?? double.infinity;
    final options =
        (_optionsWidth ??= measure(context)) +
        2 * PopoverMenuSurface.rowInset(context);
    return options.clamp(
      trigger,
      math.max(trigger, math.min(ListboxMenu.maxWidth, screen)),
    );
  }

  @override
  void initState() {
    super.initState();
    widget.controller.onActivate = _select;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      (_filtered ? _filterNode : _listNode).requestFocus();
    });
  }

  @override
  void didUpdateWidget(ListboxMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.controller.onActivate = _select;
  }

  void _select(int index) {
    widget.onSelect(index);
    if (widget.closeOnSelect && mounted) Popover.dismiss(context);
  }

  @override
  void dispose() {
    if (widget.controller.onActivate == _select) {
      widget.controller.onActivate = null;
    }
    _ownFilter.dispose();
    _filterNode.dispose();
    _listNode.dispose();
    super.dispose();
  }

  KeyEventResult _onListKey(FocusNode node, KeyEvent event) {
    final tab = _onTab(event);
    if (tab != KeyEventResult.ignored) return tab;
    return widget.onKeyEvent?.call(node, event) ?? KeyEventResult.ignored;
  }

  /// Tab leaves the menu the way it would have left the trigger.
  KeyEventResult _onTab(KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.tab) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      final forward = !HardwareKeyboard.instance.isShiftPressed;
      Popover.dismiss(context);
      SchedulerBinding.instance.addPostFrameCallback((_) {
        final trigger = FocusManager.instance.primaryFocus;
        forward ? trigger?.nextFocus() : trigger?.previousFocus();
      });
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _onFilterKey(FocusNode node, KeyEvent event) {
    final tab = _onTab(event);
    if (tab != KeyEventResult.ignored) return tab;
    // The keys are an input method's while it composes a word.
    if (_filter.value.isComposingRangeValid) return KeyEventResult.ignored;
    final own = widget.onKeyEvent?.call(node, event);
    if (own != null && own != KeyEventResult.ignored) return own;
    final result = widget.controller.handleKey(event, textInput: true);
    final enter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    // Enter with nothing to pick stays in the box rather than ending editing.
    return enter ? KeyEventResult.handled : result;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final Widget list = widget.itemCount == 0
        ? widget.message ??
              _MenuMessage(widget.emptyText ?? context.adminL10n.noMatches)
        : Listbox(
            controller: widget.controller,
            itemCount: widget.itemCount,
            itemBuilder: widget.itemBuilder,
            focusNode: _filtered ? null : _listNode,
            onKeyEvent: _onListKey,
            semanticLabel: widget.semanticLabel,
            groupOf: widget.groupOf,
          );
    return PopoverMenuSurface(
      width: _width(context),
      maxHeight: widget.maxHeight,
      fitAvailableHeight: true,
      leastHeight: (_filtered ? 5 : 3) * context.sizes.medium,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_filtered) ...[
            Padding(
              padding: EdgeInsets.all(listboxFilterInset(context)),
              // The field's own state — an error, a host that draws its
              // chrome — is not the box's.
              child: FieldStateScope(
                child: ChromelessFieldScope.reset(
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _onFilterKey,
                    child: KeptSelection(
                      builder: (context, _) => TextField(
                        controller: _filter,
                        focusNode: _filterNode,
                        onChanged: widget.onFilterChanged,
                        style: fieldTextStyle(context),
                        decoration: fieldInputDecoration(
                          context,
                          hint:
                              widget.filterHint ??
                              context.adminL10n.filterPlaceholder,
                          size: ControlSize.small,
                          leadingIcon: context.icons.search,
                          suffix: widget.filterSuffix,
                        ),
                        // The box opens on what was typed on the trigger, or
                        // on the name a creation failed on: the next letter
                        // follows it.
                        selectAllOnFocus: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Divider(
              height: context.stroke.hairline,
              thickness: context.stroke.hairline,
              color: colors.separator,
            ),
          ],
          // A menu with no filter box still needs a focus target while empty.
          Flexible(
            child: widget.itemCount == 0 && !_filtered
                ? Focus(
                    focusNode: _listNode,
                    onKeyEvent: _onListKey,
                    child: list,
                  )
                : list,
          ),
          if (widget.footer != null) ...[
            Divider(
              height: context.stroke.hairline,
              thickness: context.stroke.hairline,
              color: colors.separator,
            ),
            _MenuFooter(widget.footer!, icon: widget.footerIcon),
          ],
        ],
      ),
    );
  }
}

class const _MenuMessage(final String text) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AdminSpacing.xl,
        horizontal: AdminSpacing.lg,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: context.type.bodySmall.copyWith(
          color: context.colors.foregroundMuted,
        ),
      ),
    );
  }
}

class const _MenuFooter(final String text, {final IconData? icon})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = context.type.caption.copyWith(color: colors.foregroundMuted);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal:
            PopoverMenuSurface.rowInset(context) +
            ListboxOption.contentInset(context),
        vertical: AdminSpacing.sm,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: style.fontSize, color: colors.foregroundMuted),
            const Gap(AdminSpacing.sm),
          ],
          Expanded(child: Text(text, style: style)),
        ],
      ),
    );
  }
}
