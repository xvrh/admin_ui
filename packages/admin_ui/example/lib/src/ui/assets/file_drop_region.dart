import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import '../demo_kit.dart';

/// A drop zone of the app's own on `FileDropRegion`, which takes images only,
/// and a Browse button on `pickFiles`: what arrives is listed by name and
/// size. Files are dropped and picked in a browser only.
class FileDropRegionDemo extends StatefulWidget {
  @Preview(name: 'Files from the browser', wrapper: adminUiPreview)
  const FileDropRegionDemo({super.key});

  @override
  State<FileDropRegionDemo> createState() => _FileDropRegionDemoState();
}

class _FileDropRegionDemoState extends State<FileDropRegionDemo> {
  final _files = <WebFile>[];
  var _over = false;

  Future<void> _browse() async {
    final files = await pickFiles(multiple: true, accept: const ['image/*']);
    if (mounted) setState(() => _files.addAll(files));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DemoPage(
      children: [
        DemoVariant(
          'Images only; anything else is refused while it is dragged',
          FileDropRegion(
            accepts: (drag) => drag.types.every((t) => t.startsWith('image/')),
            onOver: (_) => setState(() => _over = true),
            onLeave: () => setState(() => _over = false),
            onDrop: (drop) => setState(() {
              _over = false;
              _files.addAll(drop.files);
            }),
            child: Container(
              height: 140,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _over ? colors.primarySubtle : colors.surfaceMuted,
                border: Border.all(
                  color: _over ? colors.primary : colors.border,
                ),
                borderRadius: BorderRadius.circular(context.radii.radius),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    webFilesSupported
                        ? 'Drop images here'
                        : 'Files are dropped in a browser',
                    style: context.type.body.copyWith(
                      color: _over ? colors.primary : colors.foregroundMuted,
                    ),
                  ),
                  const Gap(AdminSpacing.md),
                  Button('Browse', onPressed: _browse),
                ],
              ),
            ),
          ),
        ),
        DemoVariant(
          'What arrived',
          Text(
            _files.isEmpty
                ? 'Nothing yet'
                : [
                    for (final f in _files)
                      '${f.name} · ${context.adminFormats.bytes(f.size)}',
                  ].join('\n'),
            style: context.type.bodySmall,
          ),
        ),
      ],
    );
  }
}
