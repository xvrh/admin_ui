import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

/// Takes the presses that land on [child] where it opens over an HTML
/// element of the page, an embedded frame say, which would otherwise have
/// them: a [PointerInterceptor] that Tab does not stop on.
@internal
class const PressShield({super.key, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return PointerInterceptor(child: child);
    quietHiddenHtml(context, isContent: (widget) => widget is _Shielded);
    return PointerInterceptor(child: _Shielded(child: child));
  }
}

class const _Shielded({required final Widget child}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}

/// Keeps the keyboard off the hidden [HtmlElementView] that the widget of
/// [context] lays under its content on the web, to catch the browser's own
/// presses. Call it as that widget builds.
///
/// Such an element draws nothing and answers no key, but could have the
/// keyboard as any HTML element of the page: Tab stopped on it before the
/// first control and, with the browser's accessibility tree on, a click on
/// plain text went to it.
///
/// Its focus has no setting, and is there only a few frames later, once the
/// browser has made the element. [isContent] tells the content, where an
/// HTML element is the app's own and is left alone. Where there is no hidden
/// one, nothing is changed.
@internal
void quietHiddenHtml(
  BuildContext context, {
  required bool Function(Widget widget) isContent,
}) {
  SchedulerBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    final view = _firstUnder<HtmlElementView>(context, isContent);
    if (view == null) return;
    final focus = _firstUnder<Focus>(view, isContent)?.widget as Focus?;
    if (focus == null) return quietHiddenHtml(context, isContent: isContent);
    // On the node itself, as an [ExcludeFocus] around it leaves the browser
    // thinking that the element takes the focus.
    focus.focusNode?.canRequestFocus = false;
  });
}

/// The first [T] under [context] and before its content.
Element? _firstUnder<T extends Widget>(
  BuildContext context,
  bool Function(Widget widget) isContent,
) {
  Element? found;
  void look(Element element) {
    if (found != null || isContent(element.widget)) return;
    if (element.widget is T) {
      found = element;
    } else {
      element.visitChildElements(look);
    }
  }

  context.visitChildElements(look);
  return found;
}
