import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// A link to the bytes, clicked: the browser's own download.
Future<void> saveFromBrowser(String name, Uint8List bytes, String type) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  link.style.display = 'none';
  web.document.body?.append(link);
  link.click();
  link.remove();
  // The download reads the object URL after the click returns, and Safari
  // fails a large file whose URL is revoked before it has read it.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}
