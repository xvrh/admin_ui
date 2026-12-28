import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/ui/button.dart';
import '../../common/ui/icon_action.dart';
import '../../common/ui/menu.dart';
import '../../common/ui/popover.dart';
import '../../common/ui/tappable.dart';
import '../../common/ui/tip.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'save_bar.dart';

/// The save controls of an edit screen, in one row: the save status, the
/// secondary [actions], a ⋯ overflow menu, and Discard / Save / the commit,
/// the primary action, which reads "Publish" unless given a [commitLabel].
///
/// Everything follows from [state] (with [committing] and [invalidCount]):
/// what the status says, which actions are live, what spins. [SaveBar] draws
/// it inside its strip, and `FormActions` is one bound to a form controller —
/// for a page header's actions.
///
/// - Discard, Save and the commit are shown whenever their callback is set,
///   and disabled rather than hidden when there is nothing to act on, so the
///   row never shifts under the pointer as the state changes.
/// - Save is live only with something to save ([SaveState.unsaved] or
///   [SaveState.error]); the commit while [commitEnabled].
/// - In flight, only the acting button spins, at its resting width and in its
///   own tone; the status reads "Saving…", and the rest of the row waits.
/// - With [invalidCount] fields in error the edits cannot be saved: the status
///   reads [invalidLabel] in the danger text, as a button calling
///   [onShowInvalid] (e.g. to focus the first invalid field), and a disabled
///   Save or commit gives the same reason as its tooltip. A split commit's
///   alternatives wait with it, so it reads as one disabled control. With no
///   edits yet, a new record's empty form say, only the tooltip says it.
///
/// The status is a live region, so a screen reader hears it change.
/// [compact] (a narrow bar) folds Discard into the overflow menu and keeps
/// the status's glyph alone, its message moving to a tooltip; [foldActions]
/// (a phone's) folds the icon actions and the commit's alternatives there
/// too. Given less width than it needs even so, the status's message
/// ellipsises first, down to its glyph, then Save's label (else the
/// commit's), rather than the row overflowing.
class const SaveCluster({
  super.key,
  final SaveState state = SaveState.clean,

  /// A detail after the "Saved" status ("Published" under
  /// [SaveFlow.publish]): `'2m ago'` reads "Saved · 2m ago". It is not the
  /// status's own word, which is the kit's in the app's language: `'Saved'`
  /// here reads "Saved · Saved". Null leaves the status alone. [errorLabel],
  /// by contrast, replaces its message.
  final String? savedLabel,

  /// Overrides the default "Couldn’t save" error message.
  final String? errorLabel,

  /// How many fields are in error. Above zero, unsaved edits are invalid.
  final int invalidCount = 0,

  /// The status (and disabled-action hint) for [invalidCount] invalid fields;
  /// "1 field needs attention", "2 fields need attention" in the app's
  /// language when null.
  final String Function(int count)? invalidLabel,

  /// Called from the invalid status — e.g. to focus the first invalid field.
  final VoidCallback? onShowInvalid,
  final VoidCallback? onDiscard,
  final VoidCallback? onSave,

  /// The primary action: publishes a draft, or saves an explicit-save form
  /// (see [flow]). Shown whenever it is set.
  final VoidCallback? onCommit,

  /// Discard's label; "Discard" in the app's language when null.
  final String? discardLabel,

  /// Save's label; Material's save label when null.
  final String? saveLabel,

  /// The commit's label; "Publish" in the app's language when null, whatever
  /// the [flow].
  final String? commitLabel,

  /// The accessible name and tooltip of a split commit's caret; "More
  /// publish options" in the app's language when null.
  final String? commitMenuLabel,

  /// The accessible name and tooltip of the ⋯ overflow menu; "More actions"
  /// in the app's language when null.
  final String? moreLabel,

  /// The commit in flight — spins its button and disables the rest.
  final bool committing = false,

  /// Whether the commit is actionable. When `false` the button is shown
  /// disabled rather than hidden — presence is declared by [onCommit], its
  /// availability by this flag.
  final bool commitEnabled = true,

  /// Secondary controls between the status and the primary actions: history,
  /// a mode toggle, comments… Separated from the primary actions by a
  /// hairline.
  final List<Widget> actions = const [],

  /// Less-common actions collapsed into a single ⋯ overflow menu, after
  /// [actions]. Disabled entries (null `onPressed`) still show, greyed.
  final List<SaveBarAction> overflowActions = const [],

  /// Alternatives under a split commit button (Schedule, Unpublish…).
  final List<SaveBarAction> commitMenu = const [],

  /// Tooltip shown on a disabled commit (e.g. "No changes to publish").
  final String? commitDisabledHint,

  /// See [SaveBar.flow].
  final SaveFlow flow = SaveFlow.save,

  /// Folds Discard into the overflow menu and shortens the status to its
  /// glyph, for a narrow bar.
  final bool compact = false,

  /// Folds the labelled [IconAction]s among [actions] into the ⋯ menu, ahead
  /// of its other entries, and a split commit's [commitMenu] after Discard,
  /// leaving the commit a plain button: for a phone-width bar. Only
  /// plain commands fold: an [IconAction] that is [IconAction.selected] or
  /// discloses something ([IconAction.expanded] set) stays in the row, where
  /// its state shows and a popup anchored to it has an anchor, as does any
  /// other widget among [actions].
  final bool foldActions = false,

  /// The key of the Save button, to find it by in a test.
  final Key? saveKey,

  /// The key of the commit button, to find it by in a test.
  final Key? commitKey,

  /// The key of the Discard button, or of its row when a narrow bar folds it
  /// into its menu, to find it by in a test.
  final Key? discardKey,
}) extends StatelessWidget {
  bool get _saving => state == SaveState.saving;
  bool get _busy => _saving || committing;
  bool get _dirty => state == SaveState.unsaved || state == SaveState.error;
  bool get _invalid => _dirty && invalidCount > 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.adminL10n;
    final discardLabel = this.discardLabel ?? l10n.shell.discard;
    final invalidHint = _busy || invalidCount == 0
        ? null
        : (invalidLabel ?? l10n.shell.fieldsNeedAttention)(invalidCount);
    final invalidText = _invalid ? invalidHint : null;
    final foldDiscard = compact && onDiscard != null;
    final foldCommitMenu =
        foldActions && onCommit != null && commitMenu.isNotEmpty;
    final discard = _busy || !_dirty ? null : onDiscard;
    final inline = <Widget>[];
    final folded = <SaveBarAction>[];
    for (final action in actions) {
      if (foldActions && action is IconAction && _isCommand(action)) {
        folded.add(
          SaveBarAction(
            key: action.key,
            label: action.label!,
            icon: action.icon,
            onPressed: action.onPressed,
            danger: action.danger,
          ),
        );
      } else {
        inline.add(action);
      }
    }
    final groups = [
      folded,
      if (foldDiscard)
        [
          SaveBarAction(
            key: discardKey,
            label: discardLabel,
            icon: context.icons.undo,
            onPressed: discard,
          ),
        ],
      if (foldCommitMenu)
        [
          for (final a in commitMenu)
            SaveBarAction(
              key: a.key,
              label: a.label,
              icon: a.icon,
              danger: a.danger,
              onPressed: _commitMenuLive ? a.onPressed : null,
            ),
        ],
      overflowActions,
    ].where((group) => group.isNotEmpty);
    final overflow = <SaveBarAction?>[
      for (final (i, group) in groups.indexed) ...[if (i > 0) null, ...group],
    ];
    final secondary = [
      ...inline,
      if (overflow.isNotEmpty)
        _OverflowMenu(
          actions: overflow,
          label: moreLabel ?? l10n.moreActions,
          enabled: !_busy,
        ),
    ];
    final save = onSave == null ? null : _save(context, invalidHint);
    final commit = onCommit == null
        ? null
        : _commit(context, invalidHint, split: !foldCommitMenu);
    final primary = [
      if (onDiscard != null && !foldDiscard)
        Button.ghost(discardLabel, key: discardKey, onPressed: discard),
      ?save,
      ?commit,
    ];
    final status = _SaveStatus(
      state: state,
      savedLabel: savedLabel,
      errorLabel: errorLabel,
      invalidLabel: invalidText,
      onShowInvalid: onShowInvalid,
      flow: flow,
      compact: compact,
    );
    // The last resort of a row still too wide with no message left.
    final yielding = save ?? commit;

    return _StatusRow(
      statusFloor: status.floor(context),
      textDirection: Directionality.of(context),
      children: [
        // Kept in the row while clean (at no size), so the live region is
        // there to announce the first change.
        status,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (state != SaveState.clean &&
                (secondary.isNotEmpty || primary.isNotEmpty))
              Gap(secondary.isEmpty ? AdminSpacing.lg : AdminSpacing.md),
            for (var i = 0; i < secondary.length; i++) ...[
              if (i > 0) const Gap(AdminSpacing.md),
              secondary[i],
            ],
            if (secondary.isNotEmpty && primary.isNotEmpty) const _Divider(),
            for (var i = 0; i < primary.length; i++) ...[
              if (i > 0) const Gap(AdminSpacing.sm),
              if (identical(primary[i], yielding))
                Flexible(child: primary[i])
              else
                primary[i],
            ],
          ],
        ),
      ],
    );
  }

  /// Whether [action] is a plain labelled command, which reads the same as a
  /// menu entry; see [foldActions].
  static bool _isCommand(IconAction action) =>
      action.label != null && !action.selected && action.expanded == null;

  /// A split commit's alternatives wait while anything is in flight or the
  /// edits are invalid.
  bool get _commitMenuLive => !_busy && !_invalid;

  Widget _save(BuildContext context, String? invalidHint) {
    // Spinning, Save keeps its callback so it keeps its tone; the spinner
    // blocks the tap.
    final live = _saving || (!_busy && _dirty && !_invalid);
    return Button(
      saveLabel ?? context.adminL10n.save,
      key: saveKey,
      onPressed: live ? onSave : null,
      loading: _saving,
      disabledHint: invalidHint,
    );
  }

  /// The commit, split when [split] and it has a [commitMenu].
  Widget _commit(
    BuildContext context,
    String? invalidHint, {
    required bool split,
  }) {
    final shell = context.adminL10n.shell;
    final commitLabel = this.commitLabel ?? shell.publish;
    final live = committing || (!_busy && commitEnabled && !_invalid);
    final onPressed = live ? onCommit : null;
    final hint = live
        ? null
        : (invalidHint ?? (commitEnabled ? null : commitDisabledHint));
    if (split && commitMenu.isNotEmpty) {
      return SplitButton(
        key: commitKey,
        label: commitLabel,
        onPressed: onPressed,
        loading: committing,
        disabledHint: hint,
        menuSemanticLabel: commitMenuLabel ?? shell.morePublishOptions,
        entries: [
          for (final a in commitMenu)
            MenuItem(
              a.label,
              key: a.key,
              icon: a.icon,
              danger: a.danger,
              onSelect: _commitMenuLive ? a.onPressed : null,
            ),
        ],
      );
    }
    return Button.primary(
      commitLabel,
      key: commitKey,
      onPressed: onPressed,
      loading: committing,
      disabledHint: hint,
    );
  }
}

/// The status, then the controls, on one line. The controls take their width
/// first and the status what they leave, but never less than [statusFloor].
/// Two flexible children of a [Row] would share what is missing instead, and
/// cut the button's label while the status still has some to give.
class const _StatusRow({
  required final double statusFloor,
  required final TextDirection textDirection,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  _RenderStatusRow createRenderObject(BuildContext context) =>
      _RenderStatusRow(statusFloor: statusFloor, textDirection: textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderStatusRow renderObject) {
    renderObject
      ..statusFloor = statusFloor
      ..textDirection = textDirection;
  }
}

class _StatusRowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderStatusRow({
  required var double _statusFloor,
  required var TextDirection _textDirection,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _StatusRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _StatusRowParentData> {
  set statusFloor(double value) {
    if (value == _statusFloor) return;
    _statusFloor = value;
    markNeedsLayout();
  }

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _status => firstChild!;
  RenderBox get _controls => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _StatusRowParentData) {
      child.parentData = _StatusRowParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _status.getMinIntrinsicWidth(height) +
      _controls.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _status.getMaxIntrinsicWidth(height) +
      _controls.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _plan(
    BoxConstraints(maxWidth: width),
    ChildLayoutHelper.dryLayoutChild,
  ).size.height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final plan = _plan(constraints, ChildLayoutHelper.dryLayoutChild);
    var highest = BaselineOffset.noBaseline;
    for (final (child, childConstraints, offset) in plan.children) {
      highest = highest.minOf(
        BaselineOffset(child.getDryBaseline(childConstraints, baseline)) +
            offset.dy,
      );
    }
    return highest.offset;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _plan(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final plan = _plan(constraints, ChildLayoutHelper.layoutChild);
    size = plan.size;
    for (final (child, _, offset) in plan.children) {
      (child.parentData! as BoxParentData).offset = offset;
    }
  }

  ({Size size, List<(RenderBox, BoxConstraints, Offset)> children}) _plan(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    BoxConstraints upTo(double width) => BoxConstraints(
      maxWidth: math.max(0, width),
      maxHeight: constraints.maxHeight,
    );
    final forControls = upTo(constraints.maxWidth - _statusFloor);
    final controls = layoutChild(_controls, forControls);
    final forStatus = upTo(constraints.maxWidth - controls.width);
    final status = layoutChild(_status, forStatus);
    final size = constraints.constrain(
      Size(
        status.width + controls.width,
        math.max(status.height, controls.height),
      ),
    );
    final rtl = _textDirection == TextDirection.rtl;
    Offset at(double start, Size child) => Offset(
      rtl ? size.width - start - child.width : start,
      (size.height - child.height) / 2,
    );
    return (
      size: size,
      children: [
        (_status, forStatus, at(0, status)),
        (_controls, forControls, at(status.width, controls)),
      ],
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// A ⋯ menu collapsing the cluster's overflow actions; a null entry draws a
/// divider.
class const _OverflowMenu({
  required final List<SaveBarAction?> actions,
  required final String label,
  required final bool enabled,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Menu(
      side: PopoverSide.bottom,
      align: PopoverAlign.end,
      entries: [
        for (final a in actions)
          if (a == null)
            const MenuDivider()
          else
            MenuItem(
              a.label,
              key: a.key,
              icon: a.icon,
              danger: a.danger,
              onSelect: a.onPressed,
            ),
      ],
      builder: (context, controller) => IconAction(
        context.icons.more,
        label: label,
        expanded: controller.isOpen,
        onPressed: enabled ? controller.toggle : null,
      ),
    );
  }
}

/// The save status: a glyph and a short message, derived from the state, in
/// a live region. A long message ellipsises (an error's tooltip keeps it
/// whole); [compact] keeps the glyph alone, with the message as its tooltip.
/// With [invalidLabel] the status is that, and a button when [onShowInvalid]
/// is set.
class const _SaveStatus({
  required final SaveState state,
  required final String? savedLabel,
  required final String? errorLabel,
  required final String? invalidLabel,
  required final VoidCallback? onShowInvalid,
  required final SaveFlow flow,
  required final bool compact,
}) extends StatelessWidget {
  static const _maxWidth = 240.0;

  /// The glyph's box, in a compact status.
  static final _glyphBox = IconActionSize.inline.box;

  /// The width left once the message has given all of its own: the glyph's.
  double floor(BuildContext context) => switch (state) {
    SaveState.clean => 0,
    _ when compact => _glyphBox,
    SaveState.saving => 0,
    SaveState.saved => context.iconSizes.sm + AdminSpacing.xs,
    SaveState.unsaved || SaveState.error => _Dot.size + AdminSpacing.xs,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.adminL10n;
    final shell = l10n.shell;
    final publish = flow == SaveFlow.publish;
    final saved = publish ? shell.published : shell.saved;
    final savedLabel = this.savedLabel;
    final invalid = invalidLabel;
    final (Widget? glyph, String text, Color textColor) = invalid != null
        ? (_Dot(colors.danger), invalid, colors.dangerText)
        : switch (state) {
            SaveState.clean => (null, '', colors.foregroundMuted),
            SaveState.unsaved =>
              publish
                  ? (_Dot(colors.warning), l10n.edited, colors.foregroundMuted)
                  : (
                      _Dot(colors.foregroundSubtle),
                      l10n.unsavedChanges,
                      colors.foregroundMuted,
                    ),
            // The acting button carries the spinner; the status just says
            // so.
            SaveState.saving => (
              null,
              publish ? shell.publishing : l10n.saving,
              colors.foregroundMuted,
            ),
            SaveState.saved => (
              Icon(
                context.icons.check,
                size: context.iconSizes.sm,
                color: colors.successText,
              ),
              savedLabel == null
                  ? saved
                  : shell.statusWithDetail(saved, savedLabel),
              colors.foregroundMuted,
            ),
            SaveState.error => (
              _Dot(colors.danger),
              errorLabel ??
                  (publish ? shell.couldNotPublish : shell.couldNotSave),
              colors.dangerText,
            ),
          };

    final Widget content;
    if (text.isEmpty) {
      content = const SizedBox.shrink();
    } else if (compact) {
      content = Tip(
        message: text,
        excludeFromSemantics: true,
        child: SizedBox.square(
          dimension: _glyphBox,
          child: Center(child: glyph),
        ),
      );
    } else {
      content = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (glyph != null) ...[glyph, const Gap(AdminSpacing.xs)],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(color: textColor),
              ),
            ),
          ],
        ),
      );
    }

    final onTap = invalid == null ? null : onShowInvalid;
    if (onTap != null) {
      // One node: the button, named by its text, is the live region.
      return Tappable.builder(
        onTap: onTap,
        semanticLabel: compact ? text : null,
        focusRadius: context.radii.radiusSmall,
        builder: (context, hovered) => Semantics(
          liveRegion: true,
          child: compact ? content : _underlined(content, hovered),
        ),
      );
    }
    return Semantics(
      container: true,
      liveRegion: true,
      label: compact ? text : null,
      child: state == SaveState.error && !compact
          // A server's message may run past the status's width.
          ? Tip(message: text, excludeFromSemantics: true, child: content)
          : content,
    );
  }

  /// The invalid status underlines its text under the pointer, like a link.
  Widget _underlined(Widget content, bool hovered) {
    if (!hovered) return content;
    return DefaultTextStyle.merge(
      style: const TextStyle(decoration: TextDecoration.underline),
      child: content,
    );
  }
}

/// A short vertical hairline separating the secondary controls from the
/// primary actions.
class const _Divider() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: context.stroke.hairline,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: AdminSpacing.md),
      color: context.colors.border,
    );
  }
}

class const _Dot(final Color color) extends StatelessWidget {
  static const size = 8.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
