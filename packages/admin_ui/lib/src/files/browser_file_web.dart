import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'file.dart';

final _held = Expando<_Held>('browser file');

class _Held {
  _Held(this.file);

  final web.File file;
}

/// [file] as a [WebFile] whose browser file stays reachable
/// ([browserFileOf]), for the browser to hash and send itself.
WebFile browserWebFile(web.File file, {bool isDirectory = false}) {
  final webFile = WebFile(
    name: file.name,
    type: file.type,
    size: file.size,
    isDirectory: isDirectory,
    read: () async {
      final buffer = await file.arrayBuffer().toDart;
      return Uint8List.view(buffer.toDart);
    },
  );
  _held[webFile] = _Held(file);
  return webFile;
}

/// The browser's own file behind [file]; null for one made from bytes.
web.File? browserFileOf(WebFile file) => _held[file]?.file;
