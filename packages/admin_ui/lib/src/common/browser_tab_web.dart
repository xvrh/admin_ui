import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// The name of the browser's tab, which its history and a bookmark take too.
/// Read back, it has its runs of spaces cut to one.
String get tabName => web.document.title;
set tabName(String name) => web.document.title = name;

/// Calls [run] once the frame being drawn has reported its page's address.
/// The browser names an entry of its history after the tab: named sooner, the
/// page left would take the new one's name there.
///
/// The browser's own timer, which a widget test does not wait for.
void afterPageChange(void Function() run) =>
    web.window.setTimeout(run.toJS, 0.toJS);

/// The one [watchTabName] made. It outlives a hot restart, unlike the app.
@JS('adminUiTabNameWatch')
external web.MutationObserver? _watch;

/// Calls [onChange] after every change of [tabName], whoever made it.
void watchTabName(void Function() onChange) {
  _watch?.disconnect();
  _watch =
      web.MutationObserver(
        ((
          JSArray<web.MutationRecord> _,
          web.MutationObserver _,
        ) => onChange()).toJS,
      )..observe(
        web.document.head!,
        web.MutationObserverInit(
          childList: true,
          characterData: true,
          subtree: true,
        ),
      );
}
