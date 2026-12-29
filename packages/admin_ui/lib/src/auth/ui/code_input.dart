/// @docImport 'authenticator_setup_view.dart';
/// @docImport 'one_time_code_form.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/ui/input_field.dart';
import '../../l10n/admin_ui_localizations.dart';

/// The code field of [OneTimeCodeForm] and [AuthenticatorSetupView]: a
/// one-time code of [length] digits, or of [length] characters of
/// [alphabet], or a recovery code of any length when [length] is null.
///
/// It owns its text and checks only that it is whole: a submit with the
/// field empty marks it required, one short of [length] digits says how
/// many a code has, and the mark follows the typing until it is met. The
/// code reads left to right in the theme's monospace font, whatever the
/// page's direction.
///
/// [errorText] is about the code the field held when it came: it shows
/// while that is unchanged, and goes while a submit runs, so the one that
/// ends with it, the same one again included, takes focus back to the
/// field with the code selected, for the next one to replace it.
@internal
class const CodeInput({
  super.key,

  /// The characters of a code; null for a recovery code, any text.
  required final int? length,

  /// The characters a code is made of; null for digits. See
  /// [OneTimeCodeForm.alphabet].
  final String? alphabet,

  /// Shows the code in groups of this many characters, a dash between
  /// them. See [OneTimeCodeForm.groupSize].
  final int? groupSize,

  /// Submits once [length] characters are in, typed or pasted.
  final bool autoSubmit = false,
  required final String label,
  final String? description,
  final String? errorText,
  final bool submitting = false,
  final bool autofocus = false,

  /// Called with the trimmed code once it is whole.
  required final ValueChanged<String> onSubmit,

  /// The key of the input, to find it by in a test.
  final Key? fieldKey,
}) extends StatefulWidget {
  @override
  State<CodeInput> createState() => CodeInputState();
}

/// The state of a [CodeInput]: [submit] checks the code and hands it on,
/// [focus] moves focus to the field.
@internal
class CodeInputState extends State<CodeInput> {
  final _controller = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Code');

  /// Set by a submit with the code not whole; from then on the field says
  /// what is missing.
  bool _attempted = false;

  /// The code [CodeInput.errorText] is about.
  late String? _refused = _shownError(widget) == null ? null : '';

  /// The last whole code [CodeInput.autoSubmit] submitted, so that moving
  /// the cursor through it does not submit it again.
  String? _autoSubmitted;

  static String? _shownError(CodeInput input) =>
      input.submitting ? null : input.errorText;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(CodeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    final error = _shownError(widget);
    if (error != _shownError(oldWidget)) {
      _refused = error == null ? null : _controller.text;
    }
    if (error == null || !oldWidget.submitting || widget.submitting) return;
    // Once the field is enabled again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// The code the field holds, without the dashes between its groups.
  String get _code => _ungrouped(_controller.text);

  String _ungrouped(String text) =>
      widget.groupSize == null ? text : text.replaceAll(_groupSeparator, '');

  void _onChanged() {
    if (_attempted || _refused != null) setState(() {});
    final text = _code;
    if (text == _autoSubmitted) return;
    _autoSubmitted = null;
    final length = widget.length;
    if (widget.autoSubmit && length != null && text.length == length) {
      _autoSubmitted = text;
      submit();
    }
  }

  /// Moves focus to the field.
  void focus() => _focus.requestFocus();

  /// Hands the code to [CodeInput.onSubmit] when it is whole, and otherwise
  /// marks what is missing and focuses the field.
  void submit() {
    if (widget.submitting) return;
    final code = _code.trim();
    if (_missing(code) != null) {
      setState(() => _attempted = true);
      _focus.requestFocus();
      return;
    }
    widget.onSubmit(code);
  }

  /// What a submit of [code] would be refused for here, if anything.
  String? _missing(String code) {
    final length = widget.length;
    final shell = context.adminL10n.shell;
    if (code.isEmpty) return shell.isRequired(widget.label);
    if (length != null && code.length < length) {
      return widget.alphabet == null
          ? shell.codeIncomplete(length)
          : shell.codeIncompleteCharacters(length);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final length = widget.length;
    final text = _controller.text;
    final letters = widget.alphabet != null;
    return InputField(
      key: widget.fieldKey,
      label: widget.label,
      description: widget.description,
      controller: _controller,
      focusNode: _focus,
      errorText:
          (_attempted ? _missing(_ungrouped(text).trim()) : null) ??
          (text == _refused ? _shownError(widget) : null),
      enabled: !widget.submitting,
      autofocus: widget.autofocus,
      monospace: true,
      // Physical: a code reads left to right in every language.
      textDirection: TextDirection.ltr,
      // A visible password's keyboard has letters and digits and offers no
      // words, which would put a word in place of a code.
      keyboardType: switch ((length, letters)) {
        (null, _) => TextInputType.text,
        (_, true) => TextInputType.visiblePassword,
        _ => TextInputType.number,
      },
      textInputAction: TextInputAction.done,
      autofillHints: length == null || letters
          ? null
          : const [AutofillHints.oneTimeCode],
      inputFormatters: length == null
          ? null
          : [
              CodeFormatter(
                alphabet: widget.alphabet ?? _digits,
                length: length,
                groupSize: widget.groupSize,
              ),
            ],
      onSubmitted: (_) => submit(),
    );
  }
}

const _digits = '0123456789';

const _groupSeparator = '-';

/// Keeps a code's characters as they are typed or pasted: those of
/// [alphabet], a lower-case letter in upper case when only its upper case
/// is in it, [length] of them at most, in groups of [groupSize] with a dash
/// between them when [groupSize] is given.
///
/// The caret stays after the same character of the code. A code already
/// whole takes no more characters, as a [LengthLimitingTextInputFormatter]
/// does; a longer paste into the field is cut to [length]. Characters that
/// are none of the code's leave what is selected as it was. Deleting a dash
/// deletes the character beside it, so that backspace and delete move
/// through the end of a group rather than stopping at its dash.
@internal
class CodeFormatter extends TextInputFormatter {
  final String alphabet;
  final int length;
  final int? groupSize;

  CodeFormatter({required this.alphabet, required this.length, this.groupSize})
    : assert(groupSize == null || groupSize > 0, 'A group has a character');

  /// The characters of [text] that are the code's, and how many of them
  /// come before [caret].
  (String, int) _read(String text, int caret) {
    final code = StringBuffer();
    var before = 0;
    var offset = 0;
    for (final character in text.characters) {
      final kept = alphabet.contains(character)
          ? character
          : character.toUpperCase();
      if (kept.length == 1 && alphabet.contains(kept)) {
        code.write(kept);
        if (offset < caret) before++;
      }
      offset += character.length;
    }
    return (code.toString(), before);
  }

  static int _caret(TextEditingValue value) => value.selection.isValid
      ? value.selection.extentOffset
      : value.text.length;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final caret = _caret(newValue);
    var (code, before) = _read(newValue.text, caret);
    final (oldCode, _) = _read(oldValue.text, 0);
    final TextSelection(:start, :end, :isValid, :isCollapsed) =
        oldValue.selection;
    if (isValid && !isCollapsed) {
      final rest = oldValue.text.replaceRange(start, end, '');
      if (newValue.text.length > rest.length && code == _read(rest, 0).$1) {
        return oldValue;
      }
    }
    if (code.length > length) {
      if (oldCode.length == length && oldValue.selection.isCollapsed) {
        return oldValue;
      }
      code = code.substring(0, length);
      if (before > length) before = length;
    }
    final group = groupSize;
    if (group != null &&
        code == oldCode &&
        newValue.text.length < oldValue.text.length) {
      final forward =
          oldValue.selection.isCollapsed && _caret(oldValue) == caret;
      if (forward && before < code.length) {
        code = code.substring(0, before) + code.substring(before + 1);
      } else if (!forward && before > 0) {
        code = code.substring(0, before - 1) + code.substring(before);
        before--;
      }
    }
    if (group == null) {
      return TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: before),
      );
    }
    final grouped = StringBuffer();
    for (var i = 0; i < code.length; i++) {
      if (i > 0 && i % group == 0) grouped.write(_groupSeparator);
      grouped.write(code[i]);
    }
    return TextEditingValue(
      text: grouped.toString(),
      selection: TextSelection.collapsed(
        offset: before == 0 ? 0 : before + (before - 1) ~/ group,
      ),
    );
  }
}
