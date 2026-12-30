/// @docImport '../../common/ui/tabs.dart';
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../common/ui/browser_title.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'page_header.dart';
import 'shell.dart';

/// The standard layout for a page inside the [Shell]'s content area: a
/// [PageHeader] over a body with the one canonical content gutter.
///
/// This is the single source of a page's title + padding — screens should not
/// add their own outer [Padding] or re-roll a title. The header owns the top
/// padding; the body adds the matching left/right/bottom gutter, which narrows
/// in a compact window ([PageHeader.gutterOf]). The theme sets each
/// (`context.pageStyle`), and how wide a page runs.
///
/// [maxWidth] constrains and centers the content column — the header's title
/// and actions and the body together, so they line up at every width, with
/// the gutter outside it. Use it for forms and detail views (e.g. ~860) so
/// lines stay readable; leave null for tables/collections that want the full
/// width. [headerMaxWidth] sets the header's column apart, e.g.
/// `double.infinity` for a header spanning the page over a narrower body.
///
/// A null [title] leaves the header its [breadcrumb] and [actions] alone, for
/// a page whose body carries the name, such as a record's card headed by it
/// (see [PageHeader]).
///
/// In a browser the [title] names the tab too, before the app's name
/// ([BrowserTitle]); [browserTitle] gives the tab another name.
///
/// [scrollable] wraps the body in a scroll view (the default). Set it false when
/// the [body] manages its own scrolling (e.g. a `Collection`); the body then
/// fills the remaining height inside the gutter.
///
/// [PageScaffold.slivers] takes the body as the page's slivers instead, for
/// a body holding a sliver such as a `SliverCollectionTable`: they scroll in
/// the gutter as a [body] does, under the same header and over the same
/// footer.
///
/// [tabs] puts a tab strip under the header, typically a [Tabs] whose
/// selection picks the [body]. It stays put while the body scrolls.
///
/// [bottomBar] docks a full-width bar under the body (outside the gutter, so it
/// owns its own padding) — for a detail editor's save/publish controls.
///
/// The [Shell]'s `footer` ends the page, across it under a rule: at the end
/// of a scrollable body, at the foot of the window when the body is
/// shorter, and under a body that scrolls itself, above the [bottomBar].
class PageScaffold extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget? breadcrumb;
  final Widget? leading;

  /// Inline widget shown right of the title — e.g. a status pill.
  final Widget? titleTrailing;
  final bool titleLoading;

  /// The page's name in the browser's tab, where it is not [title]: for a
  /// page that greets the user, one of several under the same title, or one
  /// with no title. An empty one leaves the app's name alone there.
  final String? browserTitle;
  final List<Widget> actions;
  final double? maxWidth;

  /// The header's content width, when it should differ from [maxWidth].
  final double? headerMaxWidth;

  /// A tab strip under the header, in the header's column and gutter; the
  /// body starts a gap below it, and scrolls under it.
  final Widget? tabs;

  final bool scrollable;
  final Widget? body;

  /// The body as the page's slivers, in [PageScaffold.slivers]'s place of
  /// [body].
  final List<Widget>? slivers;

  final Widget? bottomBar;

  const PageScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.breadcrumb,
    this.leading,
    this.titleTrailing,
    this.titleLoading = false,
    this.browserTitle,
    this.actions = const [],
    this.maxWidth,
    this.headerMaxWidth,
    this.tabs,
    this.scrollable = true,
    required Widget this.body,
    this.bottomBar,
  }) : slivers = null;

  /// A page whose body is [slivers], laid out one after the other in the
  /// gutter and scrolled together, [maxWidth] narrowing and centering them
  /// as it does a [body].
  ///
  /// The rows of a list or of a table are not painted again as the page
  /// scrolls. A box put between them ([SliverToBoxAdapter]) is, at each
  /// frame it shows in: wrap one that is long to paint, such as a chart, in a
  /// [RepaintBoundary].
  const PageScaffold.slivers({
    super.key,
    required this.title,
    this.subtitle,
    this.breadcrumb,
    this.leading,
    this.titleTrailing,
    this.titleLoading = false,
    this.browserTitle,
    this.actions = const [],
    this.maxWidth,
    this.headerMaxWidth,
    this.tabs,
    required List<Widget> this.slivers,
    this.bottomBar,
  }) : body = null,
       scrollable = true;

  @override
  Widget build(BuildContext context) {
    // The content gutter: [PageHeader]'s side gutter, with no top (the header
    // owns it, or a gap under the tabs) and a bottom breather.
    final page = context.pageStyle;
    final side = PageHeader.gutterOf(context);
    final tabs = this.tabs;
    final gutter = EdgeInsets.fromLTRB(
      side,
      tabs == null ? 0 : page.tabsGap,
      side,
      page.paddingBottom,
    );

    final maxWidth = this.maxWidth;
    final slivers = this.slivers;
    final Widget content;
    if (slivers != null) {
      final group = SliverMainAxisGroup(slivers: slivers);
      content = maxWidth == null
          ? group
          : SliverLayoutBuilder(
              builder: (context, constraints) => SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal:
                      math.max(0, constraints.crossAxisExtent - maxWidth) / 2,
                ),
                sliver: group,
              ),
            );
    } else if (maxWidth != null) {
      content = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: body,
        ),
      );
    } else {
      content = body!;
    }

    final footer = switch (Shell.footerOf(context)) {
      final footer? => PageFooter(child: footer),
      null => null,
    };

    // A body that scrolls has a layer of its own, in both scroll views below:
    // a frame of the scroll then only moves it, where it would paint every
    // card, chart and paragraph of the page again, on the screen or not.
    final Widget bodyArea;
    if (slivers != null || (scrollable && footer != null)) {
      bodyArea = Expanded(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: gutter,
              sliver: slivers != null
                  ? content
                  : SliverToBoxAdapter(child: RepaintBoundary(child: content)),
            ),
            if (footer != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(alignment: Alignment.bottomCenter, child: footer),
              ),
          ],
        ),
      );
    } else if (scrollable) {
      bodyArea = Expanded(
        child: SingleChildScrollView(
          padding: gutter,
          child: RepaintBoundary(child: content),
        ),
      );
    } else {
      bodyArea = Expanded(
        child: Padding(padding: gutter, child: content),
      );
    }

    // The header and the tabs keep their gutter inside their box, so their
    // column is the body's plus a gutter each side.
    final headerWidth = headerMaxWidth ?? maxWidth;
    Widget column(Widget child) => headerWidth == null || !headerWidth.isFinite
        ? child
        : Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: headerWidth + 2 * side),
              child: child,
            ),
          );

    final header = PageHeader(
      title,
      subtitle: subtitle,
      breadcrumb: breadcrumb,
      leading: leading,
      titleTrailing: titleTrailing,
      titleLoading: titleLoading,
      actions: actions,
    );

    Widget scaffold = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        column(header),
        if (tabs != null)
          column(
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: side),
                child: tabs,
              ),
            ),
          ),
        bodyArea,
        if (!scrollable) ?footer,
        ?bottomBar,
      ],
    );
    final pageWidth = page.maxWidth;
    if (pageWidth != null) {
      scaffold = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: pageWidth),
          child: scaffold,
        ),
      );
    }
    return BrowserTitle(
      title: browserTitle ?? (titleLoading ? null : title),
      child: scaffold,
    );
  }
}

/// Small print across the foot of a page, under a rule, in the page's
/// gutter, its text a muted caption unless it sets its own: how a
/// [PageScaffold] draws the [Shell]'s `footer`, and how a screen outside
/// the shell, such as signing in, ends with the same words.
class const PageFooter({super.key, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.symmetric(
      horizontal: PageHeader.gutterOf(context),
      vertical: AdminSpacing.lg,
    ),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.colors.border)),
    ),
    child: DefaultTextStyle.merge(
      style: context.type.caption.copyWith(
        color: context.colors.foregroundMuted,
      ),
      child: child,
    ),
  );
}
