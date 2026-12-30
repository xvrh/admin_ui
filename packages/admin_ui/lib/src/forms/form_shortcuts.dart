/// @docImport 'form_actions.dart';
/// @docImport 'form_save_bar.dart';
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../common/ui/field_registry.dart';
import '../common/ui/hidden_html.dart';
import '../common/ui/modal_anchor.dart';
import '../common/ui/panel.dart';
import '../common/ui/selected_text.dart';
import '../shell/ui/save_bar.dart';
import 'form_controller.dart';
import 'value_fields.dart';
import 'value_form.dart';

/// Cmd+S / Ctrl+S saves [controller], wherever focus is on the page.
///
/// While this is on screen with nothing modal over it, the shortcut submits
/// the form when it can ([FormController.canSubmit]); a form with unsaved but
/// invalid edits instead brings its first invalid field into view and focuses
/// it ([revealFirstInvalid]). A clean form does nothing, nor does one under a
/// dialog, a sheet or the command palette: a form in there is saved instead. A
/// [ModalAnchor] inside a nested navigator covers that navigator's forms, not
/// those around it. The key is consumed all the same, so a web build never opens the browser's "Save page"
/// dialog over an edit screen. A form on a page that is hidden, in an
/// [IndexedStack] or by [Visibility], takes no part.
///
/// A form under [SaveFlow.publish] (a draft-backed editor, whose submit is a
/// publish) already keeps its edits, so there the shortcut only reveals an
/// invalid field and never publishes.
///
/// [FormSaveBar] and [FormActions] carry one already; wrap a custom editing
/// surface that has neither.
///
/// With several forms on screen, one press saves the one the focus is in: in
/// its [child], in a [ValueForm] or a [FormErrorsScope] of its controller, or
/// in the [Panel] or the pop-up that holds its save control, the innermost of
/// these. Once that one is saved, by the key or not, a press saves one that
/// changed since, never one whose changes were there as the save began.
///
/// With the focus in none of them, the last mounted that has unsaved changes
/// is saved, and a second press from there saves none that had some at the
/// first; one outside every [Panel] comes first when the focus is in a field.
/// A form whose save control is not drawn, on a kept page of a tab view or
/// scrolled out of a list that keeps it, is then saved only when no other is
/// drawn. One whose field has the focus out of sight, with its save control,
/// does not hold it.
///
/// The scope and the [Panel] of a [FormStatus.clean] form that cannot be
/// submitted do not count: the changes to save are elsewhere, and a [Panel]
/// may hold the page's fields as well. Nor does the [Panel] of a form that has
/// such a scope in it. So a card that saves on its own and is no [Panel], or
/// shares one with other fields, needs a [ValueForm] or a [FormErrorsScope] of
/// its own, as does a pop-up that is not the kit's.
class const FormShortcuts({
  super.key,
  required final FormController controller,

  /// The fields to reveal an invalid one among; the ambient [FormFieldScope]
  /// when null.
  final FormFieldRegistry? fields,

  /// Under [SaveFlow.publish] the form keeps its edits itself and its submit
  /// publishes: the shortcut submits nothing.
  final SaveFlow flow = SaveFlow.save,
  required final Widget child,
}) extends StatefulWidget {
  /// Focuses the first field of [fields] that [controller] reports an error
  /// for, in reading order, and brings the whole of it into view, its
  /// message too ([FormFieldEntry.reveal]): a field at the bottom of the
  /// page shows its message above a bottom [FormSaveBar]. Returns whether
  /// there was one to reveal.
  static bool revealFirstInvalid(
    FormController controller,
    FormFieldRegistry? fields,
  ) {
    if (fields == null) return false;
    final errors = controller.errors;
    for (final field in fields.entries) {
      if (errors[field.id] != null) {
        field.reveal();
        return true;
      }
    }
    return false;
  }

  /// Submits [controller] if it can be (unless under [SaveFlow.publish]), or
  /// reveals its first invalid field if its unsaved edits are invalid — what
  /// the shortcut does.
  static void save(
    FormController controller,
    FormFieldRegistry? fields, {
    SaveFlow flow = SaveFlow.save,
  }) {
    final publish = flow == SaveFlow.publish;
    if (controller.canSubmit) {
      if (!publish) controller.requestSubmit();
    } else if (controller.hasUnsavedChanges && !controller.isValid) {
      revealFirstInvalid(controller, fields);
    }
  }

  @override
  State<FormShortcuts> createState() => _FormShortcutsState();
}

class _FormShortcutsState extends State<FormShortcuts> {
  FormFieldRegistry? _scopeFields;
  bool _shown = true;

  /// Whether the form is being saved, or was and has not changed since.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _SaveKey.add(this);
    _listen();
  }

  @override
  void didUpdateWidget(FormShortcuts old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_onForm);
    _listen();
  }

  void _listen() {
    widget.controller.addListener(_onForm);
    _saving = _isSaving;
  }

  bool get _isSaving => switch (widget.controller.status) {
    FormStatus.submitting || FormStatus.submitted => true,
    _ => false,
  };

  void _onForm() {
    final form = widget.controller;
    if (!form.hasUnsavedChanges) _SaveKey.left.remove(form);
    if (_saving == _isSaving) return;
    _saving = !_saving;
    if (_saving) _SaveKey.onSaveBegins(form);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scopeFields = FormFieldScope.maybeOf(context);
    _shown = Visibility.of(context) && TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onForm);
    _SaveKey.remove(this);
    super.dispose();
  }

  /// Whether nothing modal is over this, on any of the navigators around it.
  bool get _onTop {
    // Each route has a focus scope: the way out of a nested navigator.
    FocusScopeNode? scope = FocusScope.of(context, createDependency: false);
    for (; scope != null; scope = scope.enclosingScope) {
      final at = scope.context;
      final route = at == null ? null : ModalRoute.of(at);
      if (route == null) continue;
      if (!route.isCurrent || isUnderPortalModal(context, route)) return false;
    }
    return true;
  }

  FormFieldRegistry? get _fields => widget.fields ?? _scopeFields;

  bool get _isEdited =>
      widget.controller.status != FormStatus.clean ||
      widget.controller.canSubmit;

  /// Whether this was saved and has nothing more to save.
  bool get _isSaved =>
      widget.controller.status == FormStatus.submitted &&
      !widget.controller.hasUnsavedChanges &&
      !widget.controller.canSubmit;

  bool get _inPanel => context.findAncestorWidgetOfExactType<Panel>() != null;

  /// What the focus is in when it is in this form, beside the scopes of its
  /// controller: this, the [Panel] and the pop-up around the save control.
  Set<Element> get _places {
    final places = {context as Element};
    var panel = _isEdited;
    context.visitAncestorElements((element) {
      switch (element.widget) {
        case Panel():
          if (panel && !_hasScopeIn(element)) places.add(element);
          panel = false;
        // Every pop-up of the kit has one, and a popover takes the focus just
        // around it as it opens.
        case PressShield():
          final focus = Focus.maybeOf(element, createDependency: false);
          places.add((focus?.context ?? element) as Element);
          return false;
      }
      return true;
    });
    return places;
  }

  /// Whether [panel] holds a scope of this form: it tells its fields from the
  /// others there, with the save control in it or beside it.
  bool _hasScopeIn(Element panel) {
    var found = false;
    void visit(Element element) {
      if (found) return;
      found = _SaveKey._scopeOf(element) == widget.controller;
      element.visitChildElements(visit);
    }

    visit(panel);
    return found;
  }

  void _save() =>
      FormShortcuts.save(widget.controller, _fields, flow: widget.flow);

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The one [HardwareKeyboard] handler behind every mounted [FormShortcuts],
/// installed while there is at least one.
abstract final class _SaveKey {
  static final _targets = <_FormShortcutsState>[];

  /// The forms that had unsaved changes as another one's save began, and have
  /// them still. By form: a save control can go and come back, or have a
  /// second one.
  static final left = <FormController>{};

  /// Where the focus was at the last press, until a save no press began, and
  /// the form it saves, whose save begins once its checks are done.
  static FocusNode? _pressedFrom;
  static FormController? _pressed;

  static void onSaveBegins(FormController form) {
    if (form != _pressed) _pressedFrom = _pressed = null;
    left
      ..clear()
      ..addAll([
        for (final t in _targets)
          if (t.widget.controller case final other
              when other != form && other.hasUnsavedChanges)
            other,
      ]);
  }

  static void add(_FormShortcutsState target) {
    if (_targets.isEmpty) HardwareKeyboard.instance.addHandler(_handle);
    _targets.add(target);
  }

  static void remove(_FormShortcutsState target) {
    _targets.remove(target);
    if (_targets.isNotEmpty) return;
    HardwareKeyboard.instance.removeHandler(_handle);
    left.clear();
    _pressedFrom = null;
    _pressed = null;
  }

  static bool _handle(KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.keyS) return false;
    final keyboard = HardwareKeyboard.instance;
    if (!(keyboard.isMetaPressed || keyboard.isControlPressed) ||
        keyboard.isShiftPressed ||
        keyboard.isAltPressed) {
      return false;
    }
    final shown = _targets.where((t) => t._shown);
    if (shown.isEmpty) return false;
    if (event is KeyDownEvent) {
      final live = shown.where((t) => t._onTop).toList();
      if (live.isNotEmpty) {
        final focus = FocusManager.instance.primaryFocus;
        final target = _meant(live, focus);
        _pressedFrom = focus;
        _pressed = target?.widget.controller;
        target?._save();
      }
    }
    // The repeat and release of a handled press are consumed with it.
    return true;
  }

  /// The one of [live] that a press saves, as [FormShortcuts] says.
  static _FormShortcutsState? _meant(
    List<_FormShortcutsState> live,
    FocusNode? focus,
  ) {
    var forms = live;
    if (focus?.context case final Element at) {
      final places = {for (final t in live) t: t._places};
      bool isOutside(Element element) {
        final scope = _scopeOf(element);
        final around = live.where(
          (t) =>
              t.widget.controller == scope && t._isEdited ||
              places[t]!.contains(element),
        );
        if (around.isEmpty) return true;
        forms = around.toList();
        return false;
      }

      if (isOutside(at)) at.visitAncestorElements(isOutside);
    }
    // Of a field on a page that is hidden, or scrolled out of its list, only
    // the save control can still tell that its form is on screen.
    final inSight = _isDrawn(focus?.context);
    if (!inSight && !forms.any((t) => _isDrawn(t.context))) forms = live;
    if (forms.every((t) => t._isSaved)) {
      final since = live.where(
        (t) =>
            t.widget.controller.hasUnsavedChanges &&
            !left.contains(t.widget.controller),
      );
      if (since.isNotEmpty) forms = since.toList();
    } else if (identical(forms, live) && focus == _pressedFrom) {
      forms = live.where((t) => !left.contains(t.widget.controller)).toList();
      if (forms.isEmpty) return null;
    }
    forms = _prefer(forms, (t) => _isDrawn(t.context));
    forms = _prefer(forms, (t) => t.widget.controller.hasUnsavedChanges);
    if (inSight && focus is! FocusScopeNode) {
      forms = _prefer(forms, (t) => !t._inPanel);
    }
    // Of its save controls, one that can show an invalid field.
    final form = forms.last.widget.controller;
    forms = live.where((t) => t.widget.controller == form).toList();
    return _prefer(forms, (t) => t._fields != null).last;
  }

  /// The form whose fields are in [element], if it is a form's scope. A row
  /// dragged out of its list has the second alone.
  static FormController? _scopeOf(Element element) => switch (element.widget) {
    FormErrorsScope(:final controller) => controller,
    ValueFormScope(:final controller) => controller,
    _ => null,
  };

  /// Those of [forms] that pass [test], or all of them when none does.
  static List<_FormShortcutsState> _prefer(
    List<_FormShortcutsState> forms,
    bool Function(_FormShortcutsState) test,
  ) {
    final preferred = forms.where(test).toList();
    return preferred.isEmpty ? forms : preferred;
  }

  /// Whether [context] is drawn, not only kept alive.
  static bool _isDrawn(BuildContext? context) =>
      switch (context?.findRenderObject()) {
        final render? => isDrawn(render, kept: false),
        null => false,
      };
}
