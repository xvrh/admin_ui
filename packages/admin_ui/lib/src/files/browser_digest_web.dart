import 'dart:js_interop';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:web/web.dart' as web;

import 'browser_file_web.dart';
import 'file.dart';

/// WebCrypto over the file as the browser holds it. A page that is not a
/// secure context has no WebCrypto: there the bytes are hashed here.
Future<Uint8List> digestOf(WebFile file) async {
  if (!web.window.isSecureContext) {
    return Uint8List.fromList(
      crypto.sha256.convert(await file.readAsBytes()).bytes,
    );
  }
  final JSObject data = switch (browserFileOf(file)) {
    final browserFile? => await browserFile.arrayBuffer().toDart,
    null => (await file.readAsBytes()).toJS,
  };
  final digest = await web.window.crypto.subtle
      .digest('SHA-256'.toJS, data)
      .toDart;
  return (digest as JSArrayBuffer).toDart.asUint8List();
}
