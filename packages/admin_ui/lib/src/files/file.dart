import 'dart:typed_data';

import 'browser_digest.dart'
    if (dart.library.js_interop) 'browser_digest_web.dart';

/// A file dropped or picked: its name, type and size at once, its bytes when
/// read, so a file refused by its type or size is never read. One the
/// browser dropped or picked can be hashed ([sha256]) and sent
/// (`uploadFile`) by the browser itself, without its bytes passing through
/// the app; one a desktop app dropped or picked has its [path].
class WebFile {
  /// A file read by [read].
  const WebFile({
    required this.name,
    required this.type,
    required this.size,
    required this._read,
    this.isDirectory = false,
    this.path,
  });

  /// A file holding [bytes], for a test or a demo.
  WebFile.fromBytes(this.name, Uint8List bytes, {this.type = ''})
    : size = bytes.length,
      isDirectory = false,
      path = null,
      _read = (() async => bytes);

  /// Its name, extension included.
  final String name;

  /// Its MIME type as the browser reports it, or as its extension says in a
  /// desktop app; empty when neither knows.
  final String type;

  /// Its size in bytes.
  final int size;

  /// A folder dropped as one item, which the browser hands over as a file it
  /// cannot read.
  final bool isDirectory;

  /// Where it is on this machine's disk, in a desktop app; null in a
  /// browser, which does not tell, and for one made from bytes.
  final String? path;

  final Future<Uint8List> Function() _read;

  /// Its contents.
  Future<Uint8List> readAsBytes() => _read();

  /// Its SHA-256 digest, 32 bytes. In a browser, WebCrypto hashes the file
  /// as the browser holds it; elsewhere, and on a page that is not a secure
  /// context (plain `http` other than `localhost`), its bytes are read and
  /// hashed here.
  Future<Uint8List> sha256() => digestOf(this);

  @override
  String toString() => 'WebFile($name, $type, $size bytes)';
}
