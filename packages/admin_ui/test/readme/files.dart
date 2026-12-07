// The sample under "Files from the browser" in README.md, verbatim below the
// imports. docs_barrels_readme_test.dart fails when the two differ.

import 'dart:typed_data';

import 'package:admin_ui/files.dart';
import 'package:material_ui/material_ui.dart';

Widget imageDrop(void Function(WebFile file) upload) => FileDropRegion(
  accepts: (drag) => drag.types.every((t) => t.startsWith('image/')),
  onDrop: (drop) => drop.files.forEach(upload),
  child: const Text('Drop images here'),
);

/// Sends [file] to the address [urlFor] gives its digest, as the browser
/// holds it: [onProgress] follows the share sent, [cancel] stops it.
Future<FileUploadResponse> send(
  WebFile file,
  Future<Uri> Function(String sha256) urlFor, {
  required ValueChanged<double> onProgress,
  Future<void>? cancel,
}) async {
  final digest = await file.sha256();
  final hex = [
    for (final byte in digest) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
  return uploadFile(
    file,
    await urlFor(hex),
    headers: {'content-type': file.type},
    onProgress: (sent, total) => onProgress(total == 0 ? 1 : sent / total),
    cancelled: cancel,
  );
}

Future<List<WebFile>> browseImages() =>
    pickFiles(multiple: true, accept: ['image/*', '.heic']);

Future<void> exportTexts(Uint8List bytes) =>
    saveFile('texts.csv', bytes, type: 'text/csv');
