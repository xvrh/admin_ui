import 'package:material_ui/material_ui.dart';

import '../../common/ui/button.dart';
import '../../common/ui/menu.dart';
import '../../common/ui/popover.dart';
import '../../i18n/locale_status.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/sizes.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../diff_model.dart';

/// An action on one value of a [VersionSnapshot]: Restore, Put back.
typedef SnapshotAction = ({
  String label,
  String? tooltip,
  VoidCallback onPressed,
});

/// A menu on a body's heading in a [VersionSnapshot]: Restore body.
typedef SnapshotMenu = ({String label, List<MenuEntry> entries});

/// A version as it was, field by field, in one [language], beside what the
/// draft holds now: each value the version had, marked where the version
/// itself changed it ([changedHere]), and an action where the draft differs
/// from it ([fieldAction], [blockAction]). A body shows the version's
/// blocks in their order; one the draft no longer has says so, and where it
/// would go back. A host with no [Material] above it gets the view's own
/// page surface. It fills its height and scrolls, [header] with it.
///
/// [diff] runs from the draft ([VersionDiff.base]) to the version
/// ([VersionDiff.compare]), so each value shown is a lane's after side, an
/// [DiffOp.added] block is one only the version has, and a
/// [DiffOp.removed] one is the draft's alone, which is not shown.
class const VersionSnapshot({
  super.key,
  required final VersionDiff diff,

  /// The language shown: a field with a lane per language shows this one's,
  /// any other its only lane.
  required final String language,

  /// The keys of the fields the version changed in [language] itself.
  final Set<String> changedHere = const {},

  /// The action on a field whose value differs from the draft's: Restore.
  /// Null, or a null answer, shows none.
  final SnapshotAction? Function(FieldDiff field)? fieldAction,

  /// The action on a body's block that differs from the draft's, or that
  /// the draft no longer has ([DiffOp.added]): Put back.
  final SnapshotAction? Function(FieldDiff field, BlockChange block)?
  blockAction,

  /// A menu on a body's heading: Restore body.
  final SnapshotMenu? Function(FieldDiff field)? bodyMenu,

  /// Above the version, scrolling with it.
  final Widget? header,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final values = <FieldDiff>[];
    final bodies = <FieldDiff>[];
    for (final field in diff.fields) {
      (field.kind == DiffFieldKind.richText ? bodies : values).add(field);
    }
    final c = context.colors;
    final card = Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(context.radii.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, field) in values.indexed)
            _ValueRow(
              field: field,
              lane: _laneOf(field),
              changedHere: changedHere.contains(field.fieldKey),
              action: fieldAction?.call(field),
              last: i == values.length - 1 && bodies.isEmpty,
            ),
          for (final (i, field) in bodies.indexed)
            _Body(
              field: field,
              lane: _laneOf(field),
              language: language,
              changedHere: changedHere.contains(field.fieldKey),
              menu: bodyMenu?.call(field),
              blockAction: blockAction == null
                  ? null
                  : (block) => blockAction!(field, block),
              first: i == 0 && values.isEmpty,
            ),
        ],
      ),
    );
    Widget view = ListView(
      padding: const EdgeInsets.fromLTRB(
        AdminSpacing.xxl,
        AdminSpacing.xl,
        AdminSpacing.xxl,
        AdminSpacing.xxxl,
      ),
      children: [?header, card],
    );
    view = DefaultTextStyle.merge(style: context.type.body, child: view);
    if (Material.maybeOf(context) == null) {
      view = Material(color: c.surface, child: view);
    }
    return view;
  }

  /// [field]'s lane in [language], or its only one.
  LocaleDiff? _laneOf(FieldDiff field) {
    if (field.translatable) {
      return field.locales.where((l) => l.locale == language).firstOrNull;
    }
    return field.locales.firstOrNull;
  }
}

class const _ValueRow({
  required final FieldDiff field,
  required final LocaleDiff? lane,
  required final bool changedHere,
  required final SnapshotAction? action,
  required final bool last,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final strings = context.adminL10n.display;
    final Widget value;
    if (field.kind == DiffFieldKind.recordList) {
      final items = [
        for (final r in field.records)
          if (r.op != DiffOp.removed) r.label,
      ];
      value = items.isEmpty
          ? _empty(context)
          : Text(items.join('\n'), style: context.type.body);
    } else {
      final text = lane?.after ?? '';
      value = text.isEmpty
          ? _empty(context)
          : _inLanguage(
              field.translatable ? lane?.locale : null,
              Text(text, style: context.type.body),
            );
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AdminSpacing.xl,
        vertical: AdminSpacing.md,
      ),
      constraints: const BoxConstraints(minHeight: 44),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: c.borderSubtle)),
            ),
      child: LayoutBuilder(
        builder: (context, box) {
          final label = Text(
            field.label,
            style: context.type.body.copyWith(color: c.foregroundMuted),
          );
          final content = Row(
            children: [
              Expanded(child: value),
              if (changedHere) ...[
                const Gap(AdminSpacing.md),
                _ChangedHere(label: strings.changedInThisVersion),
              ],
              if (action case final action?) ...[
                const Gap(AdminSpacing.md),
                Button(
                  action.label,
                  size: ControlSize.small,
                  tooltip: action.tooltip,
                  onPressed: action.onPressed,
                ),
              ],
            ],
          );
          if (box.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [label, const Gap(AdminSpacing.xs), content],
            );
          }
          return Row(
            children: [
              SizedBox(width: 200, child: label),
              const Gap(AdminSpacing.lg),
              Expanded(child: content),
            ],
          );
        },
      ),
    );
  }
}

class const _Body({
  required final FieldDiff field,
  required final LocaleDiff? lane,
  required final String language,
  required final bool changedHere,
  required final SnapshotMenu? menu,
  required final SnapshotAction? Function(BlockChange block)? blockAction,
  required final bool first,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final strings = context.adminL10n.display;
    final blocks = [
      for (final b in lane?.blocks ?? const <BlockChange>[])
        if (b.op != DiffOp.removed) b,
    ];
    final rows = <Widget>[];
    String? after;
    for (final block in blocks) {
      final gone = block.op == DiffOp.added;
      rows.add(
        _BlockRow(
          block: block,
          language: language,
          gone: gone
              ? (after == null
                    ? strings.goesBackAtTop
                    : strings.goesBackAfter(_short(after)))
              : null,
          action: blockAction?.call(block),
        ),
      );
      if (!gone) after = _text(block);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AdminSpacing.xl,
        AdminSpacing.lg,
        AdminSpacing.xl,
        AdminSpacing.xl,
      ),
      decoration: first
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: c.borderSubtle)),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The menu stays at the heading's end while it fits beside the
          // label, and goes under it where it does not.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AdminSpacing.md,
            runSpacing: AdminSpacing.sm,
            children: [
              Wrap(
                spacing: AdminSpacing.md,
                runSpacing: AdminSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    field.label,
                    style: context.type.body.copyWith(color: c.foregroundMuted),
                  ),
                  if (changedHere)
                    _ChangedHere(label: strings.changedInThisVersion),
                ],
              ),
              if (menu case final menu?)
                Menu(
                  align: PopoverAlign.end,
                  minWidth: 260,
                  entries: menu.entries,
                  builder: (context, controller) => Button(
                    menu.label,
                    size: ControlSize.small,
                    trailingIcon: context.icons.dropdown,
                    expanded: controller.isOpen,
                    onPressed: controller.toggle,
                  ),
                ),
            ],
          ),
          const Gap(AdminSpacing.md),
          if (blocks.every((b) => _text(b).isEmpty))
            _empty(context)
          else
            for (final row in rows) row,
        ],
      ),
    );
  }
}

class const _BlockRow({
  required final BlockChange block,
  required final String language,

  /// Where the block goes back, when the draft no longer has it.
  required final String? gone,
  required final SnapshotAction? action,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = block.type;
    final heading = type.startsWith('heading');
    final item = type.contains('list') || type.contains('bullet');
    final text = _text(block);
    final style = heading
        ? context.type.bodyStrong.copyWith(
            fontSize: context.type.heading.fontSize,
          )
        : context.type.body;
    return Padding(
      padding: EdgeInsets.only(
        top: heading ? AdminSpacing.md : AdminSpacing.xxs,
        bottom: AdminSpacing.xxs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: AdminSpacing.md,
                          ),
                          child: Text('•', style: style),
                        ),
                      Flexible(
                        child: text.isEmpty
                            ? _empty(context)
                            : _inLanguage(language, Text(text, style: style)),
                      ),
                    ],
                  ),
                  if (gone case final gone?) ...[
                    const Gap(AdminSpacing.xxs),
                    Text(
                      '${context.adminL10n.display.notInYourDraft} · $gone',
                      style: context.type
                          .weighted(context.type.caption, FontWeight.w600)
                          .copyWith(color: c.warningText),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (action case final action?) ...[
            const Gap(AdminSpacing.lg),
            Button(
              action.label,
              size: ControlSize.small,
              tooltip: action.tooltip,
              onPressed: action.onPressed,
            ),
          ],
        ],
      ),
    );
  }
}

/// "● Changed in this version".
class const _ChangedHere({required final String label})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text(
    '● $label',
    style: context.type
        .weighted(context.type.caption, FontWeight.w600)
        .copyWith(color: context.colors.warningText),
  );
}

/// A block's text as the version has it, or what stands for it.
String _text(BlockChange block) {
  final after = block.after ?? '';
  return after.isNotEmpty ? after : (block.summary ?? '');
}

/// [text]'s first words, enough to know the block by.
String _short(String text) {
  final line = text.split('\n').first.trim();
  if (line.length <= 32) return line;
  final cut = line.substring(0, 32);
  final space = cut.lastIndexOf(' ');
  return '${space > 12 ? cut.substring(0, space) : cut}…';
}

Widget _empty(BuildContext context) => Text(
  context.adminL10n.display.empty,
  style: context.type.body.copyWith(
    color: context.colors.foregroundMuted,
    fontStyle: FontStyle.italic,
  ),
);

/// [child] as content in [language]; as it is with none.
Widget _inLanguage(String? language, Widget child) =>
    language == null || language.isEmpty
    ? child
    : LaneLanguage(code: language, child: child);
