@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:admin_ui/files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// Files dragged over a real page. Run with
// `fvm flutter test --platform chrome test/browser`.

void main() {
  testWidgets('files dropped on another Flutter app on the page are its own', (
    tester,
  ) async {
    final dropped = <String>[];
    var over = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: FileDropRegion(
          onOver: (_) => over++,
          onDrop: (drop) => dropped.addAll(drop.files.map((file) => file.name)),
          child: const ColoredBox(color: Colors.white),
        ),
      ),
    );

    /// Drags a file over [view] and drops it there, and returns what this app
    /// has answered as it was dragged: 'copy' to take it, 'none' to refuse.
    String? drag(web.Element view) {
      final files = web.DataTransfer();
      files.items.add(web.File(<JSAny>[].toJS, 'fern.png'));
      // Chrome only keeps the answer of a drag of its own.
      globalContext
          .getProperty<JSObject>('Object'.toJS)
          .callMethod(
            'defineProperty'.toJS,
            files,
            'dropEffect'.toJS,
            {'writable': true}.jsify(),
          );
      for (final type in ['dragover', 'drop']) {
        view.dispatchEvent(
          web.DragEvent(
            type,
            web.DragEventInit(
              bubbles: true,
              cancelable: true,
              clientX: 100,
              clientY: 100,
              dataTransfer: files,
            ),
          ),
        );
      }
      return files.getProperty<JSString?>('dropEffect'.toJS)?.toDart;
    }

    // The other app numbers its views from 0 as this one does.
    final other = web.document.createElement('flutter-view')
      ..setAttribute('flt-view-id', '0');
    final host = web.document.createElement('div')..append(other);
    web.document.body!.append(host);
    addTearDown(() => host.remove());
    expect(drag(other), isNull, reason: 'the other app answers');
    expect(over, 0);
    expect(dropped, isEmpty);

    expect(drag(web.document.querySelector('flutter-view')!), 'copy');
    expect(over, 1);
    expect(dropped, ['fern.png']);
  });
}
