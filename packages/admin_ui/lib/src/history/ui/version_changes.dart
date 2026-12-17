import 'package:material_ui/material_ui.dart';

import '../../common/ui/empty_state.dart';
import '../../common/ui/tag.dart';
import '../../common/ui/text_link.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../diff_model.dart';
import 'block_diff.dart';
import 'diff_op_style.dart';
import 'text_diff.dart';

/// An action on a heading of [VersionChanges]: a link such as "Whole version
/// in Dutch".
typedef VersionChangesAction = ({String label, VoidCallback onPressed});

/// What a version changed, language by language: under each language's
/// heading the fields it changed there, then what every language shares.
/// A text reads before over after, a body as the blocks that changed, a list
/// of items as the items. Nothing here acts on the draft: it only tells what
/// happened. A host with no [Material] above it gets the view's own page
/// surface. It fills its height and scrolls, [header] with it.
///
/// A body every language shares ([DiffFieldKind.richText] with a lane per
/// language and one, `''`, for its structure) shows its languages' lanes: the
/// structure's changes show in each of them, so its own lane shows only when
/// none of them changed.
class const VersionChanges({
  super.key,
  required final VersionDiff diff,

  /// A language's name as its heading, from its code; the code in capitals
  /// when null.
  final String Function(String code)? languageName,

  /// The action on a heading: [diff]'s language codes, and `''` for what
  /// every language shares. Null, or a null answer, shows none.
  final VersionChangesAction? Function(String code)? headingAction,

  /// Above the changes, scrolling with them: the version's name, say.
  final Widget? header,

  /// Under the changes.
  final Widget? footer,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final groups = _groups(diff);
    final children = <Widget>[?header];
    if (groups.isEmpty) {
      final strings = context.adminL10n.display;
      children.add(
        EmptyState(
          icon: context.icons.success,
          title: strings.noChanges,
          message: strings.versionsIdentical,
        ),
      );
    }
    for (final group in groups) {
      final name = group.code.isEmpty
          ? context.adminL10n.display.allLanguages
          : (languageName?.call(group.code) ?? group.code.toUpperCase());
      children.add(
        _Heading(name: name, action: headingAction?.call(group.code)),
      );
      for (final entry in group.entries) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AdminSpacing.lg),
            child: _Card(field: entry.field, lane: entry.lane),
          ),
        );
      }
    }
    if (footer case final footer?) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: AdminSpacing.sm),
          child: footer,
        ),
      );
    }
    Widget view = ListView(
      padding: const EdgeInsets.fromLTRB(
        AdminSpacing.xxl,
        AdminSpacing.xl,
        AdminSpacing.xxl,
        AdminSpacing.xxxl,
      ),
      children: children,
    );
    view = DefaultTextStyle.merge(style: context.type.body, child: view);
    if (Material.maybeOf(context) == null) {
      view = Material(color: context.colors.surface, child: view);
    }
    return view;
  }
}

/// A heading's fields: each a field and the lane of it shown there, or no
/// lane for a list of items.
typedef _Entry = ({FieldDiff field, LocaleDiff? lane});

/// [diff]'s changes by language, in its order, then those every language
/// shares.
List<({String code, List<_Entry> entries})> _groups(VersionDiff diff) {
  final byCode = <String, List<_Entry>>{};
  void add(String code, _Entry entry) => (byCode[code] ??= []).add(entry);
  for (final field in diff.fields) {
    if (field.kind == DiffFieldKind.recordList) {
      if (field.changed) add('', (field: field, lane: null));
      continue;
    }
    final languagesChanged = field.locales.any(
      (l) => l.locale.isNotEmpty && l.changed,
    );
    for (final lane in field.locales) {
      if (!lane.changed) continue;
      if (lane.locale.isEmpty &&
          field.kind == DiffFieldKind.richText &&
          languagesChanged) {
        continue;
      }
      add(lane.locale, (field: field, lane: lane));
    }
  }
  return [
    for (final code in {
      for (final code in [...diff.locales, ...byCode.keys])
        if (code.isNotEmpty) code,
      '',
    })
      if (byCode[code] case final entries?) (code: code, entries: entries),
  ];
}

class const _Heading({
  required final String name,
  required final VersionChangesAction? action,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: AdminSpacing.xl,
      bottom: AdminSpacing.md,
    ),
    child: Row(
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            name,
            style: context.type.bodyStrong.copyWith(
              color: context.colors.foregroundSecondary,
            ),
          ),
        ),
        const Gap(AdminSpacing.md),
        Expanded(
          child: Divider(
            height: 1,
            thickness: 1,
            color: context.colors.borderSubtle,
          ),
        ),
        if (action case final action?) ...[
          const Gap(AdminSpacing.md),
          TextLink(action.label, onPressed: action.onPressed),
        ],
      ],
    ),
  );
}

class const _Card({
  required final FieldDiff field,
  required final LocaleDiff? lane,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AdminSpacing.xl,
        AdminSpacing.lg,
        AdminSpacing.xl,
        AdminSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(context.radii.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(field.label, style: context.type.bodyStrong),
          ),
          const Gap(AdminSpacing.md),
          _FieldChange(field: field, lane: lane),
        ],
      ),
    );
  }
}

/// How [field] changed in [lane]: a text before over after, a body's
/// blocks, a list's items.
class const _FieldChange({
  required final FieldDiff field,
  required final LocaleDiff? lane,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final lane = this.lane;
    if (lane == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, record)
              in field.records.where((r) => r.changed).indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : AdminSpacing.lg),
              child: _RecordChange(record: record),
            ),
        ],
      );
    }
    if (field.kind == DiffFieldKind.richText) {
      final unchanged = lane.blocks
          .where((b) => b.op == DiffOp.unchanged)
          .length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (unchanged > 0) ...[
            Text(
              context.adminL10n.display.blocksUnchanged(unchanged),
              style: context.type.caption.copyWith(
                color: context.colors.foregroundMuted,
              ),
            ),
            const Gap(AdminSpacing.md),
          ],
          BlockDiff(blocks: lane.blocks, language: lane.locale),
        ],
      );
    }
    return TextDiff(
      before: lane.before ?? '',
      after: lane.after ?? '',
      layout: DiffLayout.stacked,
      language: lane.locale,
    );
  }
}

/// One item of a list that changed: added, removed or changed, and its
/// fields that changed.
class const _RecordChange({required final RecordChange record})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tone = DiffOpStyle.of(context, record.op);
    final fields = [
      for (final f in record.fields)
        if (f.changed) f,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Tag(tone.label, severity: tone.severity),
            const Gap(AdminSpacing.md),
            Flexible(
              child: Text(
                record.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyStrong,
              ),
            ),
            if (record.shifted) ...[
              const Gap(AdminSpacing.md),
              DiffMoveHint(
                record.fromIndex!,
                record.toIndex!,
                style: context.type.micro.copyWith(
                  color: context.colors.foregroundMuted,
                ),
              ),
            ],
          ],
        ),
        if (record.op == DiffOp.changed)
          for (final f in fields)
            for (final LocaleDiff? lane
                in f.kind == DiffFieldKind.recordList
                    ? const <LocaleDiff?>[null]
                    : f.locales.where((l) => l.changed))
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AdminSpacing.xl,
                  top: AdminSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      lane == null || lane.locale.isEmpty
                          ? f.label
                          : '${f.label} · ${lane.locale.toUpperCase()}',
                      style: context.type.caption.copyWith(
                        color: context.colors.foregroundSecondary,
                      ),
                    ),
                    const Gap(AdminSpacing.xs),
                    _FieldChange(field: f, lane: lane),
                  ],
                ),
              ),
      ],
    );
  }
}
