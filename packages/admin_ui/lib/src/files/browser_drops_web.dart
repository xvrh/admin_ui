import 'dart:js_interop';
import 'dart:ui' show Offset;
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

import 'browser_file_web.dart';
import 'drop_region.dart';
import 'file.dart';

/// Files can be dropped, picked and saved in a browser.
const bool platformFilesSupported = true;

var _listening = false;

/// Feeds [drops] from the page's drag events, from the first time they are
/// [wanted] on. Only drags carrying files are looked at, so text or a link
/// dragged within the page behaves as before. Over the app, a file is never
/// left to the browser, which would open it in place of the app; it is
/// dropped on the region under the pointer, or nowhere. Over the view of
/// another Flutter app on the page, it is that app's to take.
void followBrowserDrops(FileDrops drops, {required bool wanted}) {
  if (!wanted || _listening) return;
  _listening = true;
  // dragenter and dragleave fire for every element crossed; the drag has left
  // the page when they balance.
  var depth = 0;

  web.window.addEventListener(
    'dragenter',
    ((web.DragEvent event) {
      if (_carriesFiles(event)) depth++;
    }).toJS,
  );
  web.window.addEventListener(
    'dragleave',
    ((web.DragEvent event) {
      if (!_carriesFiles(event)) return;
      depth--;
      if (depth <= 0) {
        depth = 0;
        drops.leave();
      }
    }).toJS,
  );
  web.window.addEventListener(
    'dragover',
    ((web.DragEvent event) {
      if (!_carriesFiles(event)) return;
      event.preventDefault();
      final view = _viewUnder(event);
      final at = _inView(event, view);
      final taken =
          at != null && drops.over(at.$1, _types(event), viewId: at.$2);
      if (!taken) drops.leave();
      if (view != null && at == null) return;
      event.dataTransfer?.dropEffect = taken ? 'copy' : 'none';
    }).toJS,
  );
  web.window.addEventListener(
    'drop',
    ((web.DragEvent event) {
      if (!_carriesFiles(event)) return;
      event.preventDefault();
      depth = 0;
      final at = _inView(event, _viewUnder(event));
      if (at == null) {
        drops.leave();
        return;
      }
      drops.drop(at.$1, _files(event), viewId: at.$2);
    }).toJS,
  );
}

bool _carriesFiles(web.DragEvent event) {
  final types = event.dataTransfer?.types.toDart;
  return types != null && types.any((t) => t.toDart == 'Files');
}

/// The MIME types of the dragged files; the browser tells them while they
/// are dragged, though not their names.
List<String> _types(web.DragEvent event) {
  final items = event.dataTransfer?.items;
  if (items == null) return const [];
  return [
    for (var i = 0; i < items.length; i++)
      if (items[i].kind == 'file') items[i].type,
  ];
}

/// The dropped files, read now: the browser empties the drop once the event
/// is over.
List<WebFile> _files(web.DragEvent event) {
  final transfer = event.dataTransfer;
  if (transfer == null) return const [];
  final folders = <bool>[];
  final items = transfer.items;
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    if (item.kind != 'file') continue;
    folders.add(item.webkitGetAsEntry()?.isDirectory ?? false);
  }
  final list = transfer.files;
  return [
    for (var i = 0; i < list.length; i++)
      browserWebFile(
        list.item(i)!,
        isDirectory: i < folders.length && folders[i],
      ),
  ];
}

/// The Flutter view the pointer is over; null outside every view.
web.Element? _viewUnder(web.DragEvent event) {
  final target = event.target;
  if (target == null || !target.isA<web.Element>()) return null;
  return (target as web.Element).closest('flutter-view');
}

/// The pointer in the coordinates of [view], and that view's id; null where
/// it is not one of this app's. Another app on the page numbers its views
/// alike.
(Offset, int)? _inView(web.DragEvent event, web.Element? view) {
  if (view == null) return null;
  final id = int.tryParse(view.getAttribute('flt-view-id') ?? '') ?? 0;
  if (view.parentElement != ui_web.views.getHostElement(id)) return null;
  final box = view.getBoundingClientRect();
  return (Offset(event.clientX - box.left, event.clientY - box.top), id);
}
