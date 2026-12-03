import 'package:flutter/widgets.dart';

import '../../history/change_index.dart';
import '../../history/diff_model.dart';

/// How a field shows that it differs from the baseline.
enum ChangeMark {
  /// "Edited" after its label.
  word,

  /// A thin bar beside it, as a block editor marks a changed block.
  bar,
}

/// Ambient "what differs from the baseline" for a form tree: a
/// [FieldChangeIndex] derived from the one draft-vs-baseline diff the editor
/// host maintains. Absent from the tree ⇒ no modified chrome anywhere.
///
/// An [InheritedModel] keyed by cell id, so an index tick only rebuilds the
/// fields whose own change summary actually moved — a keystroke in one field
/// leaves every other field's subtree untouched.
class ChangeScope extends InheritedModel<String> {
  final FieldChangeIndex index;

  /// Ticks when [index] is regenerated. For imperative consumers (heavy body
  /// editors) that re-read via [readOf] and must not take a build dependency.
  final Listenable? revision;

  /// Live view of the current index, for [revision] listeners: a tick fires
  /// before this widget is rebuilt, so reading [index] off the widget then
  /// would see the previous generation.
  final FieldChangeIndex Function()? read;

  /// Writes one top-level field's baseline value back into the draft — the
  /// marker popover's "Restore". Null hides the affordance.
  final void Function(String fieldId)? onRevertField;

  /// The language being edited: a field differs when that language or what
  /// every language shares does, and its diff shows those alone. Null counts
  /// every language.
  final String? language;

  final ChangeMark mark;

  const ChangeScope({
    super.key,
    required this.index,
    this.revision,
    this.read,
    this.onRevertField,
    this.language,
    this.mark = ChangeMark.word,
    required super.child,
  });

  /// The current index, preferring the live [read] view.
  FieldChangeIndex get current => read?.call() ?? index;

  /// [id]'s diff in the current index, as it stands for [language].
  FieldDiff? diffOf(String id) {
    final diff = current.diffOf(id);
    final code = language;
    return diff == null || code == null ? diff : diff.only(code);
  }

  FieldChangeSummary _summaryIn(FieldChangeIndex index, String id) {
    final summary = index.summaryOf(id);
    final code = language;
    return code == null ? summary : summary.only(code);
  }

  /// This cell's change summary, rebuilding the caller when it moves.
  static FieldChangeSummary summaryOf(BuildContext context, String id) {
    final scope = InheritedModel.inheritFrom<ChangeScope>(context, aspect: id);
    return scope?._summaryIn(scope.index, id) ?? FieldChangeSummary.none;
  }

  /// The scope without registering a dependency — pair with [revision] to
  /// track ticks manually.
  static ChangeScope? readOf(BuildContext context) =>
      context.getElementForInheritedWidgetOfExactType<ChangeScope>()?.widget
          as ChangeScope?;

  @override
  bool updateShouldNotify(ChangeScope oldWidget) =>
      !identical(index, oldWidget.index) ||
      language != oldWidget.language ||
      mark != oldWidget.mark;

  @override
  bool updateShouldNotifyDependent(
    ChangeScope oldWidget,
    Set<String> dependencies,
  ) =>
      language != oldWidget.language ||
      mark != oldWidget.mark ||
      dependencies.any(
        (id) =>
            _summaryIn(index, id) != oldWidget._summaryIn(oldWidget.index, id),
      );
}

/// Hosts a [ChangeScope] over [child], republishing [index] whenever [revision]
/// ticks. The child instance is stable, so a tick re-evaluates only dependents
/// whose summaries moved.
class ChangeScopeHost extends StatelessWidget {
  final Listenable revision;
  final FieldChangeIndex Function() index;
  final void Function(String fieldId)? onRevertField;

  /// See [ChangeScope.language] and [ChangeScope.mark].
  final String? language;
  final ChangeMark mark;
  final Widget child;

  const ChangeScopeHost({
    super.key,
    required this.revision,
    required this.index,
    this.onRevertField,
    this.language,
    this.mark = ChangeMark.word,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: revision,
    child: child,
    builder: (context, child) => ChangeScope(
      index: index(),
      read: index,
      revision: revision,
      onRevertField: onRevertField,
      language: language,
      mark: mark,
      child: child!,
    ),
  );
}
