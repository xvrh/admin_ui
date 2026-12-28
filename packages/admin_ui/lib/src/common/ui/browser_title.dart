/// @docImport '../../shell/ui/page_scaffold.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../browser_tab.dart';

/// Names the browser's tab after the page in [child], while it shows:
/// "Order 1042 · My admin", where the tab of every page says "My admin". The
/// browser's history and a bookmark take the name too.
///
/// A [PageScaffold] does this with its title. Place one around a page that is
/// not in a [PageScaffold], or a side sheet that has an address of its own.
///
/// The app's own name is the `title` of its `MaterialApp`. Without one the
/// tab keeps the name the HTML page gave it, and this widget does nothing.
/// Nor does it in an app that names its tab itself, with Flutter's [Title]
/// around its pages or by any other means.
///
/// Of several mounted at once, the innermost or the last one opened names the
/// tab: a record's page beside its list, or over it. One that is hidden, by
/// [Visibility] or under a route that covers it, does not count.
///
/// Off the web it is [child] alone.
class const BrowserTitle({
  super.key,

  /// The page's name. Null leaves the tab to the page around this one, or to
  /// the app's name, as while a record loads. An empty one is the app's name
  /// alone.
  required final String? title,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<BrowserTitle> createState() => _BrowserTitleState();
}

class _BrowserTitleState extends State<BrowserTitle> {
  bool _showing = false;

  /// The app's own [Title], where it is the only one: an app that puts others
  /// around its pages names the tab itself.
  Element? _app;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) _Tab.pages.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!kIsWeb) return;
    _showing = Visibility.of(context) && TickerMode.valuesOf(context).enabled;
    final titles = <Element>[];
    context.visitAncestorElements((element) {
      if (element.widget is Title) titles.add(element);
      return titles.length < 2;
    });
    _app = titles.length == 1 ? titles.single : null;
    _Tab.changed();
  }

  @override
  void didUpdateWidget(BrowserTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (kIsWeb && widget.title != oldWidget.title) _Tab.changed();
  }

  @override
  void dispose() {
    if (kIsWeb) {
      _Tab.pages.remove(this);
      _Tab.changed();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The browser's tab, one for the whole app.
abstract final class _Tab {
  /// The pages mounted, an outer one before those in it.
  static final pages = <_BrowserTitleState>[];

  /// The app's [Title], kept for when no page is left.
  static Element? _app;

  /// The name last given here, as the browser reads it back.
  static String? _given;

  static bool _due = false;
  static bool _watching = false;

  static void changed() {
    if (_due) return;
    _due = true;
    afterPageChange(() {
      _due = false;
      _name();
    });
    if (_watching) return;
    _watching = true;
    // Flutter's [Title] gives the tab the app's name again when that name or
    // the theme's color changes.
    watchTabName(_name);
  }

  static void _name() {
    final page = pages
        .where((p) => p._showing && p._app != null && p.widget.title != null)
        .lastOrNull;
    final app = _app = page?._app ?? _app;
    if (app == null || !app.mounted) return;
    final appName = (app.widget as Title).title;
    final now = tabName;
    // Someone else's: the app names its tab itself.
    if (now != _given && now != _asRead(appName)) return;
    final name = [
      page?.widget.title ?? '',
      appName,
    ].map(_asRead).where((part) => part.isNotEmpty).toSet().join(' · ');
    if (now != name) tabName = name;
    _given = name;
  }

  /// [name] as the browser reads it back.
  static String _asRead(String name) =>
      name.replaceAll(RegExp(r'[ \t\n\f\r]+'), ' ').trim();
}
