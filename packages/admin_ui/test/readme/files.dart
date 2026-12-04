// The sample under "Files from the browser" in README.md, verbatim below the
// imports. docs_barrels_readme_test.dart fails when the two differ.

import 'dart:typed_data';

import 'package:admin_ui/files.dart';
import 'package:material_ui/material_ui.dart';

Widget imageDrop(void Function(String name, Uint8List bytes) upload) =>
    FileDropRegion(
      accepts: (drag) => drag.types.every((t) => t.startsWith('image/')),
      onDrop: (drop) async {
        for (final file in drop.files) {
          upload(file.name, await file.readAsBytes());
        }
      },
      child: const Text('Drop images here'),
    );

Future<List<WebFile>> browseImages() =>
    pickFiles(multiple: true, accept: ['image/*', '.heic']);

Future<void> exportTexts(Uint8List bytes) =>
    saveFile('texts.csv', bytes, type: 'text/csv');
