import 'dart:typed_data';

/// A file dropped or picked: its name, type and size at once, its bytes when
/// read, so a file refused by its type or size is never read.
class WebFile {
  /// A file read by [read].
  const WebFile({
    required this.name,
    required this.type,
    required this.size,
    required this._read,
    this.isDirectory = false,
  });

  /// A file holding [bytes], for a test or a demo.
  WebFile.fromBytes(this.name, Uint8List bytes, {this.type = ''})
    : size = bytes.length,
      isDirectory = false,
      _read = (() async => bytes);

  /// Its name, extension included.
  final String name;

  /// Its MIME type as the browser reports it; empty when it does not know.
  final String type;

  /// Its size in bytes.
  final int size;

  /// A folder dropped as one item, which the browser hands over as a file it
  /// cannot read.
  final bool isDirectory;

  final Future<Uint8List> Function() _read;

  /// Its contents.
  Future<Uint8List> readAsBytes() => _read();

  @override
  String toString() => 'WebFile($name, $type, $size bytes)';
}
