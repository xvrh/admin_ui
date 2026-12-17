// The system's pasteboard in a macOS app, from Dart: the one every app
// copies to and pastes from.

import 'dart:ffi';
import 'dart:typed_data';

import '../files/file.dart';
import '../files/local_file.dart';
import '../macos/objc.dart';
import 'clipboard.dart';

const _text = 'public.utf8-plain-text';
const _html = 'public.html';
const _png = 'public.png';
const _tiff = 'public.tiff';

/// `NSBitmapImageFileTypePNG`.
const _pngFileType = 4;

/// The pasteboard every app copies to and pastes from.
Id get generalPasteboard => send(cls('NSPasteboard'), 'generalPasteboard');

/// Puts [text] and [html] on [pasteboard], as one item, in place of what it
/// held.
void writePasteboard(Id pasteboard, {String? text, String? html}) {
  sendInt(pasteboard, 'clearContents');
  for (final (value, type) in [(text, _text), (html, _html)]) {
    if (value == null) continue;
    sendBool2(
      pasteboard,
      'setString:forType:',
      nsString(value),
      nsString(type),
    );
  }
}

/// What [pasteboard] holds: its text, its HTML, and its files: those
/// copied in Finder, or else an image.
ClipboardContent readPasteboard(Id pasteboard) {
  final paths = pathsOf(
    send2(
      pasteboard,
      'readObjectsForClasses:options:',
      nsArray([cls('NSURL')]),
      nullptr,
    ),
  );
  return ClipboardContent(
    text: _string(pasteboard, _text),
    html: _string(pasteboard, _html),
    // Finder puts its files' icons beside them, as images.
    files: paths.isNotEmpty
        ? [for (final path in paths) localWebFile(path)]
        : [?_image(pasteboard)],
  );
}

String? _string(Id pasteboard, String type) {
  final string = send1(pasteboard, 'stringForType:', nsString(type));
  return string == nullptr ? null : dartString(string);
}

/// The image on [pasteboard], as a PNG: as copied, or converted from the
/// TIFF an app that copies no PNG puts there.
WebFile? _image(Id pasteboard) {
  final Uint8List bytes;
  final png = send1(pasteboard, 'dataForType:', nsString(_png));
  if (png != nullptr) {
    bytes = dartBytes(png);
  } else {
    final tiff = send1(pasteboard, 'dataForType:', nsString(_tiff));
    if (tiff == nullptr) return null;
    final image = send1(cls('NSBitmapImageRep'), 'imageRepWithData:', tiff);
    if (image == nullptr) return null;
    final converted = sendUint2(
      image,
      'representationUsingType:properties:',
      _pngFileType,
      send(cls('NSDictionary'), 'dictionary'),
    );
    if (converted == nullptr) return null;
    bytes = dartBytes(converted);
  }
  return WebFile.fromBytes('image.png', bytes, type: 'image/png');
}
