import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/ar.dart';
import 'package:admin_ui/l10n/de.dart';
import 'package:admin_ui/l10n/es.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:admin_ui/l10n/it.dart';
import 'package:admin_ui/l10n/ja.dart';
import 'package:admin_ui/l10n/ko.dart';
import 'package:admin_ui/l10n/nl.dart';
import 'package:admin_ui/l10n/pl.dart';
import 'package:admin_ui/l10n/pt.dart';
import 'package:admin_ui/l10n/tr.dart';
import 'package:admin_ui/l10n/zh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A date field in an app on a desktop, and what a mouse and a keyboard do to
// it.

const desktop = TargetPlatformVariant({.macOS, .windows});

const languages = AdminLanguages([
  adminEn,
  adminEnGb,
  adminAr,
  adminDe,
  adminEs,
  adminFr,
  adminIt,
  adminJa,
  adminKo,
  adminNl,
  adminPl,
  adminPt,
  adminTr,
  adminZh,
]);

/// A [DateBody] that keeps its value, as a form's field does.
class const DateHost({
  super.key,
  final DateTime? initial,
  final DateTime? min,
  final DateTime? max,
  final DateEditorStyle editor = DateEditorStyle.segmented,
  final DateGranularity granularity = DateGranularity.date,
  final String? locale,

  /// What it keeps of a date it is told; null is that date.
  final DateTime? Function(DateTime? told)? keep,

  /// How long it takes to answer, as one that asks a server first does.
  final Duration? delay,
}) extends StatefulWidget {
  @override
  State<DateHost> createState() => DateHostState();
}

class DateHostState extends State<DateHost> {
  late DateTime? value = widget.initial;
  late DateTime? _min = widget.min;
  late DateTime? _max = widget.max;

  /// Every value reported, in order.
  final List<DateTime?> reported = [];

  /// What `onInvalid` said last.
  String? invalid;

  /// Another value from outside the field.
  void put(DateTime? v) => setState(() => value = v);

  /// Other bounds from outside the field.
  void bound({DateTime? min, DateTime? max}) => setState(() {
    _min = min;
    _max = max;
  });

  @override
  Widget build(BuildContext context) => DateBody(
    value: value,
    editor: widget.editor,
    granularity: widget.granularity,
    min: _min,
    max: _max,
    locale: widget.locale,
    today: DateTime(2026, 6, 12),
    defaultTime: const TimeOfDay(hour: 9, minute: 0),
    onInvalid: (message) => setState(() => invalid = message),
    onChanged: (v) {
      reported.add(v);
      final kept = widget.keep == null ? v : widget.keep!(v);
      if (widget.delay case final delay?) {
        Future.delayed(delay, () => put(kept));
      } else {
        put(kept);
      }
    },
  );
}

DateHostState hostOf(WidgetTester tester) =>
    tester.state<DateHostState>(find.byType(DateHost));

/// Pumps [host] in an app in [app]'s language and opens its editor.
Future<void> openDate(
  WidgetTester tester,
  DateHost host, {
  Locale app = const Locale('en'),
  AdminTokens? tokens,
}) async {
  tester.view
    ..physicalSize = const Size(700, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(tokens ?? defaultTokens),
      locale: app,
      supportedLocales: languages.locales,
      localizationsDelegates: languages.delegates,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: 360, child: host),
        ),
      ),
    ),
  );
  if (host.editor != DateEditorStyle.inline) await openEditor(tester);
}

/// Opens the popover of a closed field, or closes an open one.
Future<void> openEditor(WidgetTester tester) async {
  await tester.tap(find.byType(DateBody), kind: .mouse);
  await tester.pumpAndSettle();
}

/// Opens the calendar of an inline field; that of a popover is there.
Future<void> openCalendar(WidgetTester tester) async {
  if (find.byType(Calendar).evaluate().isNotEmpty) return;
  await tester.tap(find.bySemanticsLabel('Select date'), kind: .mouse);
  await tester.pumpAndSettle();
}

/// Picks [day], such as 'June 18', in the calendar of an English app.
Future<void> pickDay(WidgetTester tester, String day) async {
  await openCalendar(tester);
  await tester.tap(find.bySemanticsLabel(RegExp('$day,')), kind: .mouse);
  await tester.pumpAndSettle();
}

/// The text field with the keyboard.
EditableTextState focusedText(WidgetTester tester) => tester
    .stateList<EditableTextState>(find.byType(EditableText))
    .singleWhere((s) => s.widget.focusNode.hasFocus);

/// Clicks the editor's [cell]th field and selects all it holds.
Future<void> selectCell(WidgetTester tester, [int cell = 0]) async {
  await tester.tap(find.byType(EditableText).at(cell), kind: .mouse);
  await tester.pump();
  focusedText(tester).selectAll(SelectionChangedCause.keyboard);
  await tester.pump();
}

/// Pastes [text] over all of the editor's [cell]th field.
Future<void> pasteDate(WidgetTester tester, String text, {int cell = 0}) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => switch (call.method) {
      'Clipboard.getData' => {'text': text},
      'Clipboard.hasStrings' => {'value': true},
      _ => null,
    },
  );
  await selectCell(tester, cell);
  await focusedText(tester).pasteText(SelectionChangedCause.keyboard);
  await tester.pump();
  await tester.pump();
}

/// Types [text] a key at a time into whichever field has the keyboard.
/// [frames] false draws none between the keys, as when a page is slow.
Future<void> typeKeys(
  WidgetTester tester,
  String text, {
  bool frames = true,
}) async {
  for (final key in text.split('')) {
    final state = focusedText(tester);
    final before = state.textEditingValue;
    final selection = before.selection.isValid
        ? before.selection
        : TextSelection.collapsed(offset: before.text.length);
    state.updateEditingValue(
      TextEditingValue(
        text: before.text.replaceRange(selection.start, selection.end, key),
        selection: TextSelection.collapsed(offset: selection.start + 1),
      ),
    );
    if (frames) {
      await tester.pump();
    } else {
      await tester.idle();
    }
  }
  await tester.pump();
}

/// Types [text] straight through the editor, from its first cell.
Future<void> typeDate(
  WidgetTester tester,
  String text, {
  int cell = 0,
  bool frames = true,
}) async {
  await selectCell(tester, cell);
  await typeKeys(tester, text, frames: frames);
}

/// Empties a field that is one text, as Backspace does over all of it.
Future<void> emptyText(WidgetTester tester) async {
  await selectCell(tester);
  focusedText(tester).updateEditingValue(
    const TextEditingValue(selection: TextSelection.collapsed(offset: 0)),
  );
  await tester.pump();
}

/// Takes the keyboard out of the field; its popover stays.
Future<void> leaveField(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// What the editor shows, a field after the other.
List<String> shownIn(WidgetTester tester) => [
  for (final f in tester.widgetList<EditableText>(find.byType(EditableText)))
    f.controller.text,
];

/// What the field says under the editor, or to `onInvalid` where it has no
/// room for it, and null while it says nothing.
String? messageOf(WidgetTester tester) {
  final host = hostOf(tester);
  if (host.widget.editor == DateEditorStyle.inline) return host.invalid;
  expect(host.invalid, isNull, reason: 'the popover says it itself');
  return tester
      .widgetList<FieldMessage>(find.byType(FieldMessage))
      .singleOrNull
      ?.error;
}
