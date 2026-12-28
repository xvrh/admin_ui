import 'package:web/web.dart' as web;

bool _kept = false;

/// Has the Copy of the browser's own menu keep the tabs of what is selected.
///
/// A right-click puts the selected text in a hidden HTML element that Flutter
/// lays under it (`_platform_selectable_region_context_menu_web.dart`), and
/// the browser copies the element's text as it would show it: with each tab
/// drawn as a space, so a table's cells lost their columns.
/// `test/browser/browser_copy_test.dart` fails on a Flutter that names the
/// element otherwise.
void keepTabsInBrowserCopy() {
  if (_kept) return;
  _kept = true;
  final style = web.document.createElement('style') as web.HTMLStyleElement;
  web.document.head!.append(style);
  style.sheet!.insertRule(
    '.web-selectable-region-context-menu { white-space: pre; }',
  );
}
