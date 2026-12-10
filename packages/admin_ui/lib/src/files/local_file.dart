import 'dart:io';

import 'package:mime/mime.dart';

import 'file.dart';

/// The file or folder at [path] on this machine, as dropped or picked: its
/// type from its extension, its size read now, its bytes when asked.
WebFile localWebFile(String path) {
  final stat = FileStat.statSync(path);
  final isDirectory = stat.type == FileSystemEntityType.directory;
  return WebFile(
    name: path.substring(path.lastIndexOf('/') + 1),
    type: isDirectory ? '' : lookupMimeType(path) ?? '',
    size: isDirectory || stat.size < 0 ? 0 : stat.size,
    isDirectory: isDirectory,
    path: path,
    read: () => File(path).readAsBytes(),
  );
}
