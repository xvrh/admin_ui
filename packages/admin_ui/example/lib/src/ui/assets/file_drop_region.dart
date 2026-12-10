import 'dart:convert';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import '../demo_kit.dart';

/// A drop zone of the app's own on `FileDropRegion`, which takes images only,
/// and a Browse button on `pickFiles`: what arrives is listed by name and
/// size, and by path in a macOS app, where a folder is chosen with
/// `pickFolder` too. `saveFile` saves the list. Files are dropped, picked and
/// saved in a browser and in a macOS app.
class FileDropRegionDemo extends StatefulWidget {
  @Preview(name: 'Files', wrapper: adminUiPreview)
  const FileDropRegionDemo({super.key});

  @override
  State<FileDropRegionDemo> createState() => _FileDropRegionDemoState();
}

class _FileDropRegionDemoState extends State<FileDropRegionDemo> {
  final _files = <WebFile>[];
  String? _folder;
  var _over = false;

  Future<void> _browse() async {
    final files = await pickFiles(multiple: true, accept: const ['image/*']);
    if (mounted) setState(() => _files.addAll(files));
  }

  Future<void> _chooseFolder() async {
    final folder = await pickFolder(initialDirectory: _folder);
    if (folder != null && mounted) setState(() => _folder = folder);
  }

  Future<void> _save() => saveFile(
    'arrived.txt',
    utf8.encode([for (final f in _files) f.name].join('\n')),
    type: 'text/plain',
  );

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
              constraints: const BoxConstraints(minHeight: 140),
              padding: const EdgeInsets.all(AdminSpacing.md),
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
                    filesSupported
                        ? 'Drop images here'
                        : 'Files are dropped in a browser or a macOS app',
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
                      [
                        f.name,
                        context.adminFormats.bytes(f.size),
                        ?f.path,
                      ].join(' · '),
                  ].join('\n'),
            style: context.type.bodySmall,
          ),
        ),
        DemoVariant(
          'A folder and a save, in a macOS app',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AdminSpacing.md,
                runSpacing: AdminSpacing.md,
                children: [
                  Button('Choose a folder', onPressed: _chooseFolder),
                  Button(
                    'Save the list',
                    onPressed: _files.isEmpty ? null : _save,
                  ),
                ],
              ),
              const Gap(AdminSpacing.md),
              Text(_folder ?? 'No folder yet', style: context.type.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
