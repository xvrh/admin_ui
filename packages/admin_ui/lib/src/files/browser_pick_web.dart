import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'browser_file_web.dart';
import 'file.dart';

/// A hidden file input, clicked: the browser's own dialog.
Future<List<WebFile>> pickFromBrowser({
  required bool multiple,
  required List<String> accept,
}) {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..multiple = multiple
    ..accept = accept.join(',');
  input.style.display = 'none';
  web.document.body?.append(input);
  final done = Completer<List<WebFile>>();
  void finish(List<WebFile> files) {
    if (done.isCompleted) return;
    done.complete(files);
    input.remove();
  }

  input.addEventListener(
    'change',
    ((web.Event _) {
      final list = input.files;
      finish([
        if (list != null)
          for (var i = 0; i < list.length; i++) browserWebFile(list.item(i)!),
      ]);
    }).toJS,
  );
  input.addEventListener('cancel', ((web.Event _) => finish(const [])).toJS);
  input.click();
  return done.future;
}

/// A browser has no dialog that answers a folder.
Future<String?> pickFolderFromBrowser({String? initialDirectory}) async => null;
