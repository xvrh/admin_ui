// AppKit's open and save panels, from Dart.
//
// A panel slides down from the app's window as a sheet, and calls back once
// closed. Run modally, it would hold Dart inside the call while the panel's
// run loop ran Flutter's tasks, Dart's among them.

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import '../macos/objc.dart';
import 'file.dart';
import 'local_file.dart';

const _modalResponseOk = 1;

final _blocks = IntBlocks(_closed);

/// What each panel shown does once closed, by the address of its block.
final _shown = <int, void Function(bool chosen)>{};

void _closed(Id block, int response) {
  _blocks.reuse(block);
  _shown.remove(block.address)?.call(response == _modalResponseOk);
  wakeFlutter();
}

/// Shows [panel] as a sheet on the app's key window, or as a window of its
/// own when there is none. Answers what [read] reads from it once something
/// is chosen, null once it is closed without.
Future<T?> _show<T>(Id panel, T Function(Id panel) read) {
  final done = Completer<T?>();
  send(panel, 'retain');
  final block = _blocks.take();
  _shown[block.address] = (chosen) {
    try {
      done.complete(chosen ? read(panel) : null);
    } catch (error, stack) {
      done.completeError(error, stack);
    } finally {
      sendVoid(panel, 'release');
    }
  };
  final app = send(cls('NSApplication'), 'sharedApplication');
  var window = send(app, 'keyWindow');
  if (window == nullptr) window = send(app, 'mainWindow');
  if (window == nullptr) {
    sendVoid1(panel, 'beginWithCompletionHandler:', block);
  } else {
    sendVoid2(
      panel,
      'beginSheetModalForWindow:completionHandler:',
      window,
      block,
    );
  }
  return done.future;
}

/// The open panel, for files: one, or several when [multiple], of the
/// content types [accept] names.
Future<List<WebFile>> pickFilesFromMac({
  required bool multiple,
  required List<String> accept,
}) async {
  final panel = send(cls('NSOpenPanel'), 'openPanel');
  sendSetBool(panel, 'setCanChooseFiles:', true);
  sendSetBool(panel, 'setCanChooseDirectories:', false);
  sendSetBool(panel, 'setAllowsMultipleSelection:', multiple);
  if (_contentTypes(accept) case final types?) {
    sendVoid1(panel, 'setAllowedContentTypes:', types);
  }
  final paths = await _show(panel, (panel) => pathsOf(send(panel, 'URLs')));
  return [for (final path in paths ?? const <String>[]) localWebFile(path)];
}

/// The open panel, for one folder, opened at [initialDirectory] when given.
Future<String?> pickFolderFromMac({String? initialDirectory}) async {
  final panel = send(cls('NSOpenPanel'), 'openPanel');
  sendSetBool(panel, 'setCanChooseFiles:', false);
  sendSetBool(panel, 'setCanChooseDirectories:', true);
  sendSetBool(panel, 'setCanCreateDirectories:', true);
  sendSetBool(panel, 'setAllowsMultipleSelection:', false);
  if (initialDirectory != null) {
    sendVoid1(
      panel,
      'setDirectoryURL:',
      fileUrl(initialDirectory, isDirectory: true),
    );
  }
  final paths = await _show(panel, (panel) => pathsOf(send(panel, 'URLs')));
  return paths?.firstOrNull;
}

/// The save panel, offering [name], of MIME [type]; [bytes] are written
/// where the person says, and nowhere when the panel is closed.
Future<void> saveFromMac(String name, Uint8List bytes, String type) async {
  final panel = send(cls('NSSavePanel'), 'savePanel');
  sendVoid1(panel, 'setNameFieldStringValue:', nsString(name));
  sendSetBool(panel, 'setCanCreateDirectories:', true);
  if (_contentType(type) case final contentType?) {
    sendVoid1(panel, 'setAllowedContentTypes:', nsArray([contentType]));
  }
  final path = await _show(panel, (panel) {
    final url = send(panel, 'URL');
    return url == nullptr ? null : pathsOf(nsArray([url])).firstOrNull;
  });
  if (path != null) await File(path).writeAsBytes(bytes, flush: true);
}

/// The families a MIME type ending in `/*` names.
const _families = {
  'image/*': 'public.image',
  'video/*': 'public.movie',
  'audio/*': 'public.audio',
  'text/*': 'public.text',
};

/// The content types [accept] names, an `NSArray` of `UTType`. Null when it
/// names none, or one this Mac does not know: the panel then offers every
/// file rather than hide one that was asked for.
Id? _contentTypes(List<String> accept) {
  if (accept.isEmpty) return null;
  final types = <Id>[];
  for (final entry in accept) {
    final type = _contentType(entry);
    if (type == null) return null;
    types.add(type);
  }
  return nsArray(types);
}

/// The `UTType` of [entry], a MIME type (`image/png`), a family of them
/// (`image/*`) or an extension with its dot (`.heic`); null for one this
/// Mac does not know, and for any data at all.
Id? _contentType(String entry) {
  final utType = cls('UTType');
  if (utType == nullptr) return null;
  final Id type;
  if (entry.startsWith('.')) {
    type = send1(
      utType,
      'typeWithFilenameExtension:',
      nsString(entry.substring(1)),
    );
  } else if (entry.endsWith('/*')) {
    final family = _families[entry];
    if (family == null) return null;
    type = send1(utType, 'typeWithIdentifier:', nsString(family));
  } else {
    type = send1(utType, 'typeWithMIMEType:', nsString(entry));
    if (type != nullptr && sendBool(type, 'isDynamic')) return null;
  }
  if (type == nullptr) return null;
  if (dartString(send(type, 'identifier')) == 'public.data') return null;
  return type;
}
