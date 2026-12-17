import 'package:material_ui/material_ui.dart';

import '../../common/ui/avatar.dart';
import '../../common/ui/severity.dart';
import '../../common/ui/tag.dart';
import '../../common/ui/tappable.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../diff_model.dart';

/// A record's versions, newest first, each a row to pick: its name, Live on
/// the one [VersionStatus.current], its time, who made it and what it
/// covers ([VersionRef.scope]), then what it changed ([VersionRef.summary]).
/// Versions in a row with the same [VersionRef.group] sit under that
/// heading. The row [selectedId] names is drawn picked. A host with no
/// [Material] above it gets the list's own page surface.
class const VersionList({
  super.key,

  /// Newest first.
  required final List<VersionRef> versions,
  final String? selectedId,
  final ValueChanged<VersionRef>? onTap,

  /// Above the versions, scrolling with them: what is not published yet,
  /// say.
  final Widget? header,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final children = <Widget>[?header];
    String? group;
    for (final (i, v) in versions.indexed) {
      if (v.group != null && (i == 0 || v.group != group)) {
        children.add(_GroupHeading(v.group!));
      }
      group = v.group;
      children.add(
        _Row(
          version: v,
          selected: v.id == selectedId,
          onTap: onTap == null ? null : () => onTap!(v),
        ),
      );
    }
    Widget list = ListView(
      padding: const EdgeInsets.fromLTRB(
        AdminSpacing.md,
        AdminSpacing.lg,
        AdminSpacing.md,
        AdminSpacing.xxl,
      ),
      children: children,
    );
    list = DefaultTextStyle.merge(style: context.type.body, child: list);
    if (Material.maybeOf(context) == null) {
      list = Material(color: context.colors.surface, child: list);
    }
    return list;
  }
}

class const _GroupHeading(final String label) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AdminSpacing.lg,
        AdminSpacing.lg,
        AdminSpacing.lg,
        AdminSpacing.sm,
      ),
      child: Text(
        label,
        style: context.type
            .weighted(context.type.caption, FontWeight.w600)
            .copyWith(color: context.colors.foregroundMuted),
      ),
    ),
  );
}

class const _Row({
  required final VersionRef version,
  required final bool selected,
  required final VoidCallback? onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = version;
    final muted = TextStyle(color: c.foregroundMutedOnTint);
    final byline = [
      if (v.author.isNotEmpty) v.author,
      if (v.scope case final scope? when scope.isNotEmpty) scope,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: AdminSpacing.xxs),
      child: Tappable.builder(
        onTap: onTap,
        disabledCursor: MouseCursor.defer,
        selected: selected,
        builder: (context, hover) => Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AdminSpacing.lg,
            vertical: AdminSpacing.md,
          ),
          decoration: BoxDecoration(
            color: selected
                ? c.primary.withValues(alpha: c.stateLayer.selected)
                : (hover ? c.hoverOverlay : null),
            borderRadius: BorderRadius.circular(context.radii.radius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      v.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyStrong,
                    ),
                  ),
                  if (v.status == VersionStatus.current) ...[
                    const Gap(AdminSpacing.sm),
                    Tag(
                      context.adminL10n.display.versionLive,
                      severity: Severity.success,
                    ),
                  ],
                  const Spacer(),
                  const Gap(AdminSpacing.md),
                  Text(v.timestamp, style: context.type.caption.merge(muted)),
                ],
              ),
              if (byline.isNotEmpty) ...[
                const Gap(AdminSpacing.xs),
                Row(
                  children: [
                    if (v.author.isNotEmpty) ...[
                      Avatar(initials: v.initials, color: v.color, size: 18),
                      const Gap(AdminSpacing.sm),
                    ],
                    Flexible(
                      child: Text(
                        byline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.caption.copyWith(
                          color: c.foregroundSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (v.summary case final summary? when summary.isNotEmpty) ...[
                const Gap(AdminSpacing.xxs),
                Text(
                  summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption.merge(muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
