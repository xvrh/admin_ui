// The clipboard in a macOS app, through AppKit's pasteboards: written as
// other apps read them, read as other apps write them. The last test uses
// the system's clipboard, and leaves it holding what it copied.
// `flutter test integration_test -d macos`, from packages/admin_ui/example.

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:admin_ui/clipboard.dart';
// ignore: implementation_imports
import 'package:admin_ui/src/clipboard/macos_pasteboard.dart';
// ignore: implementation_imports
import 'package:admin_ui/src/macos/objc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// An `NSData` holding [bytes].
Id _nsData(List<int> bytes) {
  final temp = Directory.systemTemp.createTempSync('clipboard');
  try {
    final file = File('${temp.path}/data')..writeAsBytesSync(bytes);
    return send1(cls('NSData'), 'dataWithContentsOfFile:', nsString(file.path));
  } finally {
    temp.deleteSync(recursive: true);
  }
}

/// One pixel, as a PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

const _pngSignature = [0x89, 0x50, 0x4e, 0x47];

/// A pasteboard of the test's own, released at its end.
Id _pasteboard() {
  final pasteboard = send(cls('NSPasteboard'), 'pasteboardWithUniqueName');
  addTearDown(() => sendVoid(pasteboard, 'releaseGlobally'));
  return pasteboard;
}

void _set(Id pasteboard, Id value, String type, {bool data = false}) =>
    sendBool2(
      pasteboard,
      data ? 'setData:forType:' : 'setString:forType:',
      value,
      nsString(type),
    );

String? _string(Id pasteboard, String type) {
  final string = send1(pasteboard, 'stringForType:', nsString(type));
  return string == nullptr ? null : dartString(string);
}

String _real(String path) => File(path).resolveSymbolicLinksSync();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('text and HTML go on as one item, under the types other apps read, '
      'and come back', () {
    final pasteboard = _pasteboard();
    const html = '<h2 data-x="1">Titre é 🚀</h2>';
    writePasteboard(pasteboard, text: 'Titre é 🚀', html: html);

    expect(nsArrayItems(send(pasteboard, 'pasteboardItems')), hasLength(1));
    expect(_string(pasteboard, 'public.utf8-plain-text'), 'Titre é 🚀');
    expect(_string(pasteboard, 'public.html'), html);
    final read = readPasteboard(pasteboard);
    expect((read.text, read.html), ('Titre é 🚀', html));
    expect(read.files, isEmpty);

    writePasteboard(pasteboard, text: 'plain');
    final again = readPasteboard(pasteboard);
    expect((again.text, again.html), ('plain', null), reason: 'replaced');
  });

  test('files copied in Finder come with their paths, and not as their '
      'icons', () {
    final temp = Directory.systemTemp.createTempSync('clipboard');
    addTearDown(() => temp.deleteSync(recursive: true));
    final photo = File('${temp.path}/photo.png')..writeAsBytesSync(_png);
    final notes = File('${temp.path}/notes.txt')..writeAsStringSync('hello');

    // What Finder copies: the files, their names, and an icon.
    final pasteboard = _pasteboard();
    sendInt(pasteboard, 'clearContents');
    sendVoid1(
      pasteboard,
      'writeObjects:',
      nsArray([
        for (final file in [photo, notes])
          fileUrl(file.path, isDirectory: false),
      ]),
    );
    _set(
      pasteboard,
      nsString('photo.png\nnotes.txt'),
      'public.utf8-plain-text',
    );
    _set(pasteboard, _nsData(_png), 'public.png', data: true);

    final read = readPasteboard(pasteboard);
    expect(
      [for (final f in read.files) _real(f.path!)],
      [_real(photo.path), _real(notes.path)],
    );
    expect([for (final f in read.files) f.type], ['image/png', 'text/plain']);
    expect(read.text, 'photo.png\nnotes.txt');
  });

  test('an image copied is a PNG, converted from a TIFF where no PNG was '
      'copied', () async {
    final pasteboard = _pasteboard();
    sendInt(pasteboard, 'clearContents');
    _set(pasteboard, _nsData(_png), 'public.png', data: true);
    var image = readPasteboard(pasteboard).files.single;
    expect((image.name, image.type), ('image.png', 'image/png'));
    expect(await image.readAsBytes(), _png);

    final tiff = send(
      send1(cls('NSBitmapImageRep'), 'imageRepWithData:', _nsData(_png)),
      'TIFFRepresentation',
    );
    sendInt(pasteboard, 'clearContents');
    _set(pasteboard, tiff, 'public.tiff', data: true);
    image = readPasteboard(pasteboard).files.single;
    expect(image.type, 'image/png');
    expect((await image.readAsBytes()).take(4), _pngSignature);

    sendInt(pasteboard, 'clearContents');
    _set(pasteboard, nsString('words'), 'public.utf8-plain-text');
    expect(readPasteboard(pasteboard).files, isEmpty);
  });

  testWidgets("the app's clipboard is the system's, which Flutter's text "
      'fields paste from too', (tester) async {
    await writeClipboard(text: 'Title', html: '<h2>Title</h2>');
    final general = send(cls('NSPasteboard'), 'generalPasteboard');
    expect(_string(general, 'public.html'), '<h2>Title</h2>');
    expect((await Clipboard.getData(Clipboard.kTextPlain))?.text, 'Title');

    await Clipboard.setData(const ClipboardData(text: 'from a field'));
    final read = await readClipboard();
    expect((read.text, read.html), ('from a field', null));
  });
}
