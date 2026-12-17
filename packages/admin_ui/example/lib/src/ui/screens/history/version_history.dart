import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';
import '../../demo_kit.dart';
import 'mock_diff.dart';

/// Full-screen surface: the versions on the side, and the one picked as what
/// it changed or as a whole beside the draft.
class VersionHistoryDemo extends StatefulWidget {
  @Preview(name: 'Version history (full screen)', wrapper: adminUiPreview)
  const VersionHistoryDemo({super.key});

  @override
  State<VersionHistoryDemo> createState() => _VersionHistoryDemoState();
}

class _VersionHistoryDemoState extends State<VersionHistoryDemo> {
  String _picked = 'v4';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 320,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.surfaceMuted,
                border: BorderDirectional(
                  end: BorderSide(color: context.colors.borderSubtle),
                ),
              ),
              child: VersionList(
                versions: versions,
                selectedId: _picked,
                onTap: (v) => setState(() => _picked = v.id),
                header: const _DraftNote(),
              ),
            ),
          ),
          Expanded(child: _VersionPane(versionId: _picked)),
        ],
      ),
    );
  }
}

/// In-editor surface: the same version inside a side sheet over a stand-in
/// editor, shown open here; the button opens the real modal sheet.
class VersionSheetDemo extends StatelessWidget {
  @Preview(name: 'Version in side sheet', wrapper: adminUiPreview)
  const VersionSheetDemo({super.key});

  static const _sheetWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      maxWidth: 1180,
      children: [
        const DemoSection('A version in a side sheet'),
        Text(
          'The version views fill whatever holds them: full screen beside the '
          'list, or slid in over the editor, where the whole version puts '
          'each label above its value.',
          style: context.type.bodyMuted,
        ),
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Button.primary(
            'Open version history',
            icon: Icons.history_rounded,
            onPressed: () => _open(context),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final sheetWidth = constraints.maxWidth < _sheetWidth
                ? constraints.maxWidth
                : _sheetWidth;
            final editor = constraints.maxWidth - sheetWidth >= 240;
            return SizedBox(
              height: 680,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.colors.background,
                  border: Border.all(color: context.colors.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (editor) const Expanded(child: _StandInEditor()),
                    SizedBox(
                      width: sheetWidth,
                      child: SideSheet(
                        title: 'Version history',
                        onDismiss: () {},
                        child: const _VersionPane(versionId: 'v3', whole: true),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  void _open(BuildContext context) {
    showSideSheet(
      context,
      width: _sheetWidth,
      builder: (context) => const SideSheet(
        title: 'Version history',
        child: _VersionPane(versionId: 'v3', whole: true),
      ),
    );
  }
}

/// What the draft holds that is not published yet, atop the versions.
class const _DraftNote() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: AdminSpacing.lg),
      padding: const EdgeInsets.all(AdminSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(context.radii.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(draftRef.label, style: context.type.bodyStrong),
          const Gap(AdminSpacing.xxs),
          Text(
            'Changes in English and Dutch wait to be published.',
            style: context.type.caption.copyWith(
              color: colors.foregroundSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

enum _View { changes, whole }

/// One version, as what it changed or, [whole], as a whole beside the
/// draft.
class const _VersionPane({
  required final String versionId,
  final bool whole = false,
}) extends StatefulWidget {
  @override
  State<_VersionPane> createState() => _VersionPaneState();
}

class _VersionPaneState extends State<_VersionPane> {
  late _View _view = widget.whole ? _View.whole : _View.changes;
  String _language = 'en';

  @override
  Widget build(BuildContext context) {
    final version = versionById(widget.versionId);
    final changes = changesOf(widget.versionId);
    final view = changes == null ? _View.whole : _view;
    final display = context.adminL10n.display;
    final header = _header(context, version, view, first: changes == null);
    if (view == _View.changes) {
      return VersionChanges(
        key: ValueKey((view, version.id)),
        diff: changes!,
        languageName: (code) => languageNameOf(context, code),
        headingAction: (code) => (
          label: code.isEmpty
              ? display.wholeVersion
              : 'Whole version in ${languageNameOf(context, code)}',
          onPressed: () => setState(() {
            _view = _View.whole;
            if (code.isNotEmpty) _language = code;
          }),
        ),
        header: header,
      );
    }
    return VersionSnapshot(
      key: ValueKey((view, version.id)),
      diff: snapshotOf(version.id),
      language: _language,
      changedHere: changes == null ? const {} : changedIn(changes, _language),
      fieldAction: (field) => field.only(_language).changed
          ? (
              label: 'Restore',
              tooltip:
                  'Put this ${field.label.toLowerCase()} back in the draft',
              onPressed: () => _done(context, 'Restored ${field.label}'),
            )
          : null,
      blockAction: (field, block) => block.op == DiffOp.unchanged
          ? null
          : (
              label: block.op == DiffOp.added ? 'Put back' : 'Restore',
              tooltip: null,
              onPressed: () => _done(context, 'Restored a block'),
            ),
      bodyMenu: (field) => (
        label: 'Restore body',
        entries: [
          MenuItem(
            'Restore the whole body',
            onSelect: () => _done(context, 'Restored the body'),
          ),
          MenuItem(
            'Put back only the missing blocks',
            onSelect: () => _done(context, 'Put the missing blocks back'),
          ),
        ],
      ),
      header: header,
    );
  }

  Widget _header(
    BuildContext context,
    VersionRef version,
    _View view, {
    required bool first,
  }) {
    final display = context.adminL10n.display;
    final muted = context.type.caption.copyWith(
      color: context.colors.foregroundMuted,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AdminSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(version.label, style: context.type.heading)),
              if (version.status != VersionStatus.current) ...[
                const Gap(AdminSpacing.md),
                Button(
                  'Restore this version',
                  icon: context.icons.restore,
                  onPressed: () => _restore(context, version),
                ),
              ],
            ],
          ),
          const Gap(AdminSpacing.xs),
          Text('${version.author} · ${version.timestamp}', style: muted),
          const Gap(AdminSpacing.lg),
          Wrap(
            spacing: AdminSpacing.lg,
            runSpacing: AdminSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!first)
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
                  value: _language,
                  onChanged: (code) => setState(() => _language = code),
                  segments: [
                    for (final code in const ['en', 'fr', 'nl'])
                      SegmentOption(code, languageNameOf(context, code)),
                  ],
                ),
            ],
          ),
          if (first) ...[
            const Gap(AdminSpacing.sm),
            Text('The first version: all it held is new.', style: muted),
          ],
        ],
      ),
    );
  }

  Future<void> _restore(BuildContext context, VersionRef version) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Restore this version?',
      message:
          'The working draft will be rewound to “${version.label}”. '
          'Collaborators see the change live.',
      confirmLabel: 'Restore',
    );
    if (ok && context.mounted) _done(context, 'Restored “${version.label}”');
  }

  void _done(BuildContext context, String what) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$what (demo)')));
}

/// The page being edited, under the sheet.
class const _StandInEditor() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget line(double widthFactor) => FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: Container(
        height: 8,
        margin: const EdgeInsets.only(bottom: AdminSpacing.md),
        decoration: BoxDecoration(
          color: colors.border,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(AdminSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Home page', style: context.type.heading),
          const SizedBox(height: AdminSpacing.xl),
          line(0.9),
          line(0.75),
          line(0.82),
          const SizedBox(height: AdminSpacing.lg),
          line(0.6),
          line(0.7),
        ],
      ),
    );
  }
}
