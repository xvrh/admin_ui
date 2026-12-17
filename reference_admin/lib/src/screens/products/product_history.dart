import 'package:admin_ui/fields.dart' show languageNameOf;
import 'package:admin_ui/history.dart';
import 'package:admin_ui/l10n.dart';
import 'package:admin_ui/theme.dart';
import 'package:admin_ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/shop_api.dart';
import '../../keys/catalogue_keys.dart';
import '../../l10n/ref_strings.dart';
import 'catalogue_widgets.dart';
import 'product_diff.dart';

/// The History tab: the versions newest first beside the one picked, as
/// what it changed or as a whole beside the current one, restorable whole
/// or field by field.
class const ProductHistoryView({
  super.key,

  /// Newest first; the first is the current version.
  required final List<ProductRevision>? revisions,
  required final Object? error,
  required final VoidCallback onRetry,
  required final CatalogueLookups lookups,

  /// Restores a whole version; null for a role that may not.
  final void Function(ProductRevision version)? onRestore,

  /// Takes one field back from a version into the editor.
  final void Function(ProductRevision version, String fieldKey)? onRestorePart,
}) extends StatefulWidget {
  @override
  State<ProductHistoryView> createState() => _ProductHistoryViewState();
}

enum _View { changes, whole }

class _ProductHistoryViewState extends State<ProductHistoryView> {
  String? _pickedId;
  _View _view = _View.changes;
  String? _language;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings.catalogue;
    if (widget.error case final error?) {
      return ErrorState(
        message: ErrorTextScope.describe(context, error),
        onRetry: widget.onRetry,
      );
    }
    final revisions = widget.revisions;
    if (revisions == null) {
      return const SkeletonGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Skeleton(height: 56),
            Gap(AdminSpacing.md),
            Skeleton(height: 56),
            Gap(AdminSpacing.md),
            Skeleton(height: 56),
          ],
        ),
      );
    }
    if (revisions.length < 2) {
      return EmptyState(icon: Icons.history, title: strings.noHistory);
    }
    final current = revisions.first;
    final pickedIndex = revisions.indexWhere((r) => _id(r) == _pickedId);
    final picked = revisions[pickedIndex < 0 ? 0 : pickedIndex];
    final changes = [
      for (final (i, r) in revisions.indexed)
        i + 1 < revisions.length
            ? productDiff(
                context,
                base: revisions[i + 1],
                compare: r,
                compareIsCurrent: i == 0,
                lookups: widget.lookups,
              )
            : null,
    ];
    final separator = context.adminL10n.assets.listSeparator;
    final list = VersionList(
      key: CatalogueKeys.timeline,
      versions: [
        for (final (i, r) in revisions.indexed)
          versionRef(
            context,
            r,
            current: i == 0,
            summary: changes[i]?.fields
                .where((f) => f.changed)
                .map((f) => f.label)
                .join(separator),
          ),
      ],
      selectedId: _id(picked),
      onTap: (v) => setState(() => _pickedId = v.id),
    );
    final pane = KeyedSubtree(
      key: CatalogueKeys.diff,
      child: _pane(
        context,
        picked: picked,
        current: current,
        changes: changes[revisions.indexOf(picked)],
      ),
    );
    if (AdminBreakpoint.of(context).isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 232, child: Panel(child: list)),
          const Gap(AdminSpacing.md),
          Expanded(child: Panel(child: pane)),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 300, child: Panel(child: list)),
        const Gap(AdminSpacing.lg),
        Expanded(child: Panel(child: pane)),
      ],
    );
  }

  static String _id(ProductRevision revision) => 'v${revision.version}';

  Widget _pane(
    BuildContext context, {
    required ProductRevision picked,
    required ProductRevision current,
    required VersionDiff? changes,
  }) {
    final isCurrent = identical(picked, current);
    // The current version is the one the others are restored into, and the
    // first has nothing before it to have changed.
    final view = isCurrent
        ? _View.changes
        : changes == null
        ? _View.whole
        : _view;
    final page = Localizations.localeOf(context).languageCode;
    final language =
        _language ??
        (shopLanguages.contains(page) ? page : shopLanguages.first);
    final header = _header(
      context,
      picked: picked,
      view: view,
      language: language,
      canSwitch: !isCurrent && changes != null,
      canRestore: !isCurrent,
    );
    if (view == _View.changes) {
      return VersionChanges(
        key: ValueKey((view, picked.version)),
        diff: changes!,
        languageName: (code) => languageNameOf(context, code),
        header: header,
      );
    }
    final onRestorePart = widget.onRestorePart;
    return VersionSnapshot(
      key: ValueKey((view, picked.version)),
      diff: productDiff(
        context,
        base: current,
        compare: picked,
        compareIsCurrent: false,
        lookups: widget.lookups,
      ),
      language: language,
      changedHere: {
        for (final f in changes?.fields ?? const <FieldDiff>[])
          if (f.only(language).changed) f.fieldKey,
      },
      fieldAction: onRestorePart == null
          ? null
          : (field) => field.only(language).changed
                ? (
                    label: context.strings.catalogue.restore,
                    tooltip: null,
                    onPressed: () => onRestorePart(picked, field.fieldKey),
                  )
                : null,
      header: header,
    );
  }

  Widget _header(
    BuildContext context, {
    required ProductRevision picked,
    required _View view,
    required String language,
    required bool canSwitch,
    required bool canRestore,
  }) {
    final strings = context.strings.catalogue;
    final display = context.adminL10n.display;
    final onRestore = widget.onRestore;
    return Padding(
      padding: const EdgeInsets.only(bottom: AdminSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.versionLabel(
                    context.adminFormats.integer(picked.version),
                  ),
                  style: context.type.heading,
                ),
              ),
              if (canRestore && onRestore != null) ...[
                const Gap(AdminSpacing.md),
                Button(
                  strings.restore,
                  icon: context.icons.restore,
                  onPressed: () => onRestore(picked),
                ),
              ],
            ],
          ),
          if (canSwitch || view == _View.whole) ...[
            const Gap(AdminSpacing.md),
            Wrap(
              spacing: AdminSpacing.lg,
              runSpacing: AdminSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (canSwitch)
                  Segmented<_View>(
                    value: view,
                    onChanged: (v) => setState(() => _view = v),
                    segments: [
                      SegmentOption(_View.changes, display.whatChanged),
                      SegmentOption(_View.whole, display.wholeVersion),
                    ],
                  ),
                if (view == _View.whole)
                  Segmented<String>(
                    size: ControlSize.small,
                    semanticLabel: context.adminL10n.fields.languages,
                    value: language,
                    onChanged: (code) => setState(() => _language = code),
                    segments: [
                      for (final code in shopLanguages)
                        SegmentOption(code, languageNameOf(context, code)),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
