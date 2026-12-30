import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

// What a date field does with text put into it: pasted whole into any of its
// editors, or typed straight through the cells. It takes the date the text
// says, or says it takes none; it never keeps another date.

/// A [DateBody] that keeps its value, as a form's field does.
class _Field extends StatefulWidget {
  final DateTime? initial;
  final DateEditorStyle editor;
  final DateGranularity granularity;
  final String locale;
  final ValueChanged<String?>? onInvalid;

  const _Field({
    super.key,
    this.initial,
    this.editor = DateEditorStyle.segmented,
    this.granularity = DateGranularity.date,
    this.locale = 'en_US',
    this.onInvalid,
  });

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late DateTime? value = widget.initial;

  /// Every value reported, in order.
  final List<DateTime?> reported = [];

  /// Another value from outside the field.
  void put(DateTime? v) => setState(() => value = v);

  @override
  Widget build(BuildContext context) => DateBody(
    value: value,
    editor: widget.editor,
    granularity: widget.granularity,
    locale: widget.locale,
    today: DateTime(2026, 2, 10),
    defaultTime: const TimeOfDay(hour: 9, minute: 0),
    onInvalid: widget.onInvalid,
    onChanged: (v) => setState(() {
      value = v;
      reported.add(v);
    }),
  );
}

_FieldState _state(WidgetTester tester) =>
    tester.state<_FieldState>(find.byType(_Field));

/// Pumps [field] and opens its editor.
Future<void> _open(WidgetTester tester, _Field field) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 360, child: field),
        ),
      ),
    ),
  );
  if (field.editor != DateEditorStyle.inline) {
    await tester.tap(find.byType(DateBody));
    await tester.pumpAndSettle();
  }
}

/// The text field with the keyboard.
EditableTextState _focused(WidgetTester tester) => tester
    .stateList<EditableTextState>(find.byType(EditableText))
    .singleWhere((s) => s.widget.focusNode.hasFocus);

/// Pastes [text] into the editor's [cell]th field over all it holds, as
/// Ctrl+V does after a click selected it.
Future<void> _paste(WidgetTester tester, String text, {int cell = 0}) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => switch (call.method) {
      'Clipboard.getData' => {'text': text},
      'Clipboard.hasStrings' => {'value': true},
      _ => null,
    },
  );
  await tester.tap(find.byType(EditableText).at(cell));
  await tester.pump();
  final state = _focused(tester);
  state.selectAll(SelectionChangedCause.keyboard);
  await state.pasteText(SelectionChangedCause.keyboard);
  await tester.pump();
}

/// Types [text] a key at a time into whichever field has the keyboard.
/// [frames] false draws none between the keys, as when a page is slow.
Future<void> _type(
  WidgetTester tester,
  String text, {
  bool frames = true,
}) async {
  for (final key in text.split('')) {
    final state = _focused(tester);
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
}

Future<void> _leave(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// What the editor shows, a field after the other.
List<String> _shown(WidgetTester tester) => [
  for (final f in tester.widgetList<EditableText>(find.byType(EditableText)))
    f.controller.text,
];

final _march = DateTime(2026, 3, 9);

void main() {
  setUpAll(initializeDateFormatting);

  for (final editor in DateEditorStyle.values) {
    group('${editor.name}: a paste', () {
      for (final (locale, text, day) in [
        ('en_US', '06/18/2026', DateTime(2026, 6, 18)),
        ('en_US', '6/18/2026', DateTime(2026, 6, 18)),
        ('en_US', '6/18/26', DateTime(2026, 6, 18)),
        ('en_US', '6/8/2026', DateTime(2026, 6, 8)),
        ('en_US', 'Jun 18, 2026', DateTime(2026, 6, 18)),
        ('en_US', 'Thursday, June 18, 2026', DateTime(2026, 6, 18)),
        ('en_US', '18 Jun 2026', DateTime(2026, 6, 18)),
        ('en_US', '2026-06-18', DateTime(2026, 6, 18)),
        ('en_US', '2026-6-8', DateTime(2026, 6, 8)),
        ('en_US', '20260618', DateTime(2026, 6, 18)),
        ('en_US', '2026-06-18T14:30:00Z', DateTime(2026, 6, 18)),
        ('en_US', ' 6/18/2026\t', DateTime(2026, 6, 18)),
        ('fr', '18/6/2026', DateTime(2026, 6, 18)),
        ('fr', '18 juin 2026', DateTime(2026, 6, 18)),
        ('de', '18.6.2026', DateTime(2026, 6, 18)),
        ('ja', '2026年6月18日', DateTime(2026, 6, 18)),
      ]) {
        testWidgets('$locale "${text.trim()}" is that day', (tester) async {
          await _open(
            tester,
            _Field(initial: _march, editor: editor, locale: locale),
          );
          await _paste(tester, text);
          expect(_state(tester).reported, [day]);
          await _leave(tester);
          expect(_state(tester).reported, [day]);
          expect(find.byType(FieldMessage), findsNothing);
        });
      }

      for (final text in [
        '02/30/2026',
        '13/13/2026',
        'Jun 18',
        'Jun 18 – 20, 2026',
        '6/18/2026 6/20/2026',
        '1,234.56',
        'tomorrow',
      ]) {
        testWidgets('"$text" is refused, and the field says so', (
          tester,
        ) async {
          final invalid = <String?>[];
          await _open(
            tester,
            _Field(initial: _march, editor: editor, onInvalid: invalid.add),
          );
          final before = _shown(tester);
          await _paste(tester, text);
          expect(_state(tester).reported, isEmpty);
          expect(_shown(tester), before);
          const message = 'Enter a date like 06/18/2026';
          if (editor == DateEditorStyle.inline) {
            expect(invalid, [message]);
          } else {
            expect(find.text(message), findsOneWidget);
            expect(invalid, isEmpty);
          }
          await _leave(tester);
          expect(_state(tester).reported, isEmpty);
          expect(_shown(tester), before);
        });
      }

      testWidgets('then another clears the message', (tester) async {
        final invalid = <String?>[];
        await _open(
          tester,
          _Field(initial: _march, editor: editor, onInvalid: invalid.add),
        );
        await _paste(tester, 'tomorrow');
        await _paste(tester, '6/18/2026');
        expect(_state(tester).value, DateTime(2026, 6, 18));
        expect(find.text('Enter a date like 06/18/2026'), findsNothing);
        if (editor == DateEditorStyle.inline) expect(invalid.last, isNull);
      });

      testWidgets('of a day keeps the time of a date & time', (tester) async {
        await _open(
          tester,
          _Field(
            initial: DateTime(2026, 3, 9, 16, 45),
            editor: editor,
            granularity: DateGranularity.dateTime,
          ),
        );
        await _paste(tester, 'Jun 18, 2026');
        expect(_state(tester).reported, [DateTime(2026, 6, 18, 16, 45)]);
      });

      testWidgets('of a day and a time takes both', (tester) async {
        await _open(
          tester,
          _Field(
            initial: _march,
            editor: editor,
            granularity: DateGranularity.dateTime,
          ),
        );
        await _paste(tester, 'Jun 18, 2026 2:30 PM');
        expect(_state(tester).reported, [DateTime(2026, 6, 18, 14, 30)]);
      });

      testWidgets('of a time into a time takes it', (tester) async {
        await _open(
          tester,
          _Field(
            initial: DateTime(2026, 3, 9, 8),
            editor: editor,
            granularity: DateGranularity.time,
          ),
        );
        await _paste(tester, '2:30 PM');
        expect(_state(tester).reported, [DateTime(2026, 3, 9, 14, 30)]);
        await _paste(tester, 'noon');
        expect(_state(tester).reported, hasLength(1));
        if (editor != DateEditorStyle.inline) {
          expect(find.text('Enter a time like 14:30'), findsOneWidget);
        }
      });
    });
  }

  group('a date & time', () {
    for (final editor in DateEditorStyle.values) {
      testWidgets('${editor.name}: a moment is pasted on the clock of the '
          'value', (tester) async {
        final here = DateTime.utc(2026, 6, 18, 23, 30).toLocal();
        for (final (initial, expected) in [
          (
            DateTime(2026, 3, 9),
            DateTime(here.year, here.month, here.day, here.hour, here.minute),
          ),
          (DateTime.utc(2026, 3, 9), DateTime.utc(2026, 6, 18, 23, 30)),
        ]) {
          await _open(
            tester,
            _Field(
              key: UniqueKey(),
              initial: initial,
              editor: editor,
              granularity: DateGranularity.dateTime,
            ),
          );
          await _paste(tester, '2026-06-18T23:30:00Z');
          expect(_state(tester).reported, [expected], reason: '$initial');
        }
      });
    }

    testWidgets('a day pasted into an empty one has the default time', (
      tester,
    ) async {
      await _open(tester, const _Field(granularity: DateGranularity.dateTime));
      await _paste(tester, '6/18/2026', cell: 3);
      expect(_state(tester).reported, [DateTime(2026, 6, 18, 9)]);
    });

    testWidgets('a day pasted into an empty masked one waits for the time', (
      tester,
    ) async {
      await _open(
        tester,
        const _Field(
          granularity: DateGranularity.dateTime,
          editor: DateEditorStyle.inline,
        ),
      );
      await _paste(tester, '6/18/2026');
      expect(_state(tester).reported, isEmpty);
      await _type(tester, '1430');
      expect(_state(tester).reported, [DateTime(2026, 6, 18, 14, 30)]);
    });

    testWidgets('the message writes both', (tester) async {
      await _open(tester, const _Field(granularity: DateGranularity.dateTime));
      await _paste(tester, 'tomorrow');
      expect(find.text('Enter a date like 06/18/2026 14:30'), findsOneWidget);
    });
  });

  for (final editor in DateEditorStyle.values) {
    testWidgets('${editor.name}: a day is the one written, whatever its zone', (
      tester,
    ) async {
      // The 19th in UTC, the clock of the value.
      await _open(
        tester,
        _Field(initial: DateTime.utc(2026, 3, 9), editor: editor),
      );
      await _paste(tester, '2026-06-18T23:30:00-02:00');
      expect(_state(tester).reported, [DateTime.utc(2026, 6, 18)]);
    });
  }

  testWidgets('a paste that is either of two days is refused', (tester) async {
    await _open(tester, _Field(initial: _march, locale: 'ja'));
    await _paste(tester, '06/08/2026');
    expect(_state(tester).reported, isEmpty);
    expect(find.text('Enter a date like 2026/06/18'), findsOneWidget);
  });

  group('cells: a paste', () {
    testWidgets('into any of them fills them all', (tester) async {
      for (var cell = 0; cell < 3; cell++) {
        await _open(tester, _Field(key: UniqueKey(), initial: _march));
        await _paste(tester, 'Jun 18, 2026', cell: cell);
        expect(_shown(tester), ['06', '18', '2026'], reason: '$cell');
        // The keyboard stays, on what the cell now holds.
        final state = _focused(tester);
        expect(
          state.textEditingValue.selection.textInside(
            state.textEditingValue.text,
          ),
          ['06', '18', '2026'][cell],
        );
      }
    });

    testWidgets('of its own digits goes into it alone', (tester) async {
      await _open(tester, _Field(initial: _march));
      await _paste(tester, '18', cell: 1);
      expect(_state(tester).value, DateTime(2026, 3, 18));
      await _paste(tester, ' 2027 ', cell: 2);
      expect(_state(tester).value, DateTime(2027, 3, 18));
    });

    testWidgets('leaves a refused half-typed cell on the value', (
      tester,
    ) async {
      await _open(tester, _Field(initial: _march));
      await tester.tap(find.byType(EditableText).at(2));
      await tester.pump();
      await _type(tester, '20');
      await _paste(tester, 'tomorrow', cell: 2);
      await _leave(tester);
      expect(_state(tester).reported, isEmpty);
    });
  });

  group('cells: typed straight through', () {
    for (final frames in [true, false]) {
      for (final (locale, text) in [
        ('en_US', '06182026'),
        ('en_US', '6182026'),
        ('en_US', '06/18/2026'),
        ('en_US', '6/18/2026'),
        ('en_US', '6-18-2026'),
        ('en_US', '6/18/26'),
        ('fr', '18062026'),
        ('fr', '18/6/2026'),
        ('de', '18.6.2026'),
        ('ar', '18/6/2026'),
        ('ja', '2026/6/18'),
        ('ja', '20260618'),
      ]) {
        testWidgets('$locale $text${frames ? '' : ', faster than a frame'}', (
          tester,
        ) async {
          await _open(tester, _Field(initial: _march, locale: locale));
          await tester.tap(find.byType(EditableText).first);
          await tester.pump();
          await _type(tester, text, frames: frames);
          await _leave(tester);
          expect(_state(tester).value, DateTime(2026, 6, 18));
          expect(find.byType(FieldMessage), findsNothing);
        });
      }

      testWidgets('a day the month before it lacks'
          '${frames ? '' : ', faster than a frame'}', (tester) async {
        // 31 July over a day in June, and 29 February over a year without.
        await _open(
          tester,
          _Field(initial: DateTime(2026, 6, 9), locale: 'fr'),
        );
        await tester.tap(find.byType(EditableText).first);
        await tester.pump();
        await _type(tester, '31/07/2026', frames: frames);
        expect(_state(tester).value, DateTime(2026, 7, 31));
        await tester.pump();
        expect(_shown(tester), ['31', '07', '2026']);
        await tester.tap(find.byType(EditableText).first);
        await tester.pump();
        await _type(tester, '29/02/2028', frames: frames);
        expect(_state(tester).value, DateTime(2028, 2, 29));
      });
    }

    testWidgets('with the time after it', (tester) async {
      await _open(
        tester,
        _Field(initial: _march, granularity: DateGranularity.dateTime),
      );
      await tester.tap(find.byType(EditableText).first);
      await tester.pump();
      await _type(tester, '6/18/2026 2:30');
      expect(_state(tester).value, DateTime(2026, 6, 18, 2, 30));
      expect(_shown(tester), ['06', '18', '2026', '02', '30']);
    });

    testWidgets('in a script\'s own digits', (tester) async {
      await _open(tester, _Field(initial: _march, locale: 'ar'));
      await tester.tap(find.byType(EditableText).first);
      await tester.pump();
      await _type(tester, '١٨٠٦٢٠٢٦');
      expect(_state(tester).value, DateTime(2026, 6, 18));
    });

    testWidgets('a year is reported once it is whole', (tester) async {
      await _open(tester, _Field(initial: _march));
      await tester.tap(find.byType(EditableText).at(2));
      await tester.pump();
      await _type(tester, '2028');
      expect(_state(tester).reported, [DateTime(2028, 3, 9)]);
    });

    testWidgets('a year of three digits is refused', (tester) async {
      for (final text in ['202', '0000']) {
        await _open(tester, _Field(key: UniqueKey(), initial: _march));
        await tester.tap(find.byType(EditableText).at(2));
        await tester.pump();
        await _type(tester, text);
        await _leave(tester);
        expect(_state(tester).reported, isEmpty, reason: text);
        expect(_shown(tester).last, '2026', reason: text);
        expect(find.text('Enter a date like 06/18/2026'), findsOneWidget);
      }
    });

    testWidgets('a day picked clears the message', (tester) async {
      await _open(tester, _Field(initial: _march));
      await tester.tap(find.byType(EditableText).at(2));
      await tester.pump();
      await _type(tester, '202');
      await _leave(tester);
      expect(find.byType(FieldMessage), findsOneWidget);
      _state(tester).put(DateTime(2026, 6, 18));
      await tester.pump();
      expect(find.byType(FieldMessage), findsNothing);
      expect(_shown(tester), ['06', '18', '2026']);
    });

    testWidgets('typing clears the message', (tester) async {
      await _open(tester, _Field(initial: _march));
      await _paste(tester, 'tomorrow');
      expect(find.byType(FieldMessage), findsOneWidget);
      await _type(tester, '1');
      expect(find.byType(FieldMessage), findsNothing);
    });

    testWidgets('the last cell keeps the keyboard', (tester) async {
      await _open(tester, _Field(initial: _march));
      await tester.tap(find.byType(EditableText).at(2));
      await tester.pump();
      await _type(tester, '2028/');
      expect(_focused(tester).textEditingValue.text, '2028');
    });
  });

  group('cells', () {
    testWidgets('a deletion stays in its cell', (tester) async {
      await _open(tester, _Field(initial: DateTime(2026, 3, 14)));
      await tester.tap(find.byType(EditableText).at(1));
      await tester.pump();
      final state = _focused(tester);
      state.updateEditingValue(
        const TextEditingValue(
          text: '14',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      // The 1 of 14: 4 alone could take no digit more.
      state.updateEditingValue(
        const TextEditingValue(
          text: '4',
          selection: TextSelection.collapsed(offset: 0),
        ),
      );
      await tester.pump();
      expect(_focused(tester), same(state));
      expect(_state(tester).value, DateTime(2026, 3, 4));
    });

    testWidgets('going through them reports nothing', (tester) async {
      await _open(tester, _Field(initial: _march));
      for (var cell = 0; cell < 3; cell++) {
        await tester.tap(find.byType(EditableText).at(cell));
        await tester.pump();
      }
      await _leave(tester);
      expect(_state(tester).reported, isEmpty);
    });

    testWidgets('a day picked shows in the cell with the keyboard', (
      tester,
    ) async {
      await _open(tester, _Field(initial: _march));
      await tester.tap(find.byType(EditableText).at(1));
      await tester.pump();
      _state(tester).put(DateTime(2026, 3, 18));
      await tester.pump();
      expect(_shown(tester), ['03', '18', '2026']);
    });

    testWidgets('an edit is of the value the host kept', (tester) async {
      // It takes no day but its own.
      DateTime? last;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DateBody(
              value: _march,
              locale: 'en_US',
              onChanged: (v) => last = v,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(DateBody));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EditableText).at(1));
      await tester.pump();
      await _type(tester, '18');
      expect(last, DateTime(2026, 3, 18));
      await tester.tap(find.byType(EditableText).at(2));
      await tester.pump();
      await _type(tester, '2028');
      expect(last!.year, 2028);
    });
  });

  group('one field', () {
    Future<List<String?>> open(WidgetTester tester, {DateTime? initial}) async {
      final invalid = <String?>[];
      await _open(
        tester,
        _Field(
          initial: initial,
          editor: DateEditorStyle.inline,
          onInvalid: invalid.add,
        ),
      );
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      _focused(tester).selectAll(SelectionChangedCause.keyboard);
      await tester.pump();
      return invalid;
    }

    const message = 'Enter a date like 06/18/2026';

    testWidgets('a day no calendar has is typed, not kept', (tester) async {
      final invalid = await open(tester, initial: _march);
      await _type(tester, '02/30/2026');
      expect(_state(tester).reported, isEmpty);
      expect(invalid, [message]);
      await _leave(tester);
      expect(_shown(tester), ['02/30/2026']);
      expect(invalid, [message]);
      // Corrected, it is a date again.
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      _focused(tester).selectAll(SelectionChangedCause.keyboard);
      await _type(tester, '02/28/2026');
      expect(_state(tester).reported, [DateTime(2026, 2, 28)]);
      expect(invalid, [message, null]);
    });

    testWidgets('a text left unfinished says so', (tester) async {
      final invalid = await open(tester, initial: _march);
      await _type(tester, '06/1');
      expect(invalid, isEmpty);
      await _leave(tester);
      expect(_shown(tester), ['06/1']);
      expect(invalid, [message]);
      expect(_state(tester).reported, isEmpty);
      // Another value takes its place.
      _state(tester).put(DateTime(2026, 6, 18));
      await tester.pumpAndSettle();
      expect(_shown(tester), ['06/18/2026']);
      expect(invalid, [message, null]);
    });

    testWidgets('a year of two digits is the near one', (tester) async {
      final invalid = await open(tester, initial: _march);
      await _type(tester, '6/18/26');
      expect(_state(tester).reported, isEmpty);
      await _leave(tester);
      expect(_state(tester).reported, [DateTime(2026, 6, 18)]);
      expect(_shown(tester), ['06/18/2026']);
      expect(invalid, isEmpty);
    });

    testWidgets('a caret moved in it reports nothing', (tester) async {
      await open(tester);
      _focused(tester).updateEditingValue(
        const TextEditingValue(selection: TextSelection.collapsed(offset: 0)),
      );
      await _leave(tester);
      expect(_state(tester).reported, isEmpty);
    });

    testWidgets('a refused paste still says so once the field is left', (
      tester,
    ) async {
      for (final edited in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        final invalid = await open(tester, initial: _march);
        if (edited) await _paste(tester, '6/18/2026');
        await _paste(tester, 'tomorrow');
        await _leave(tester);
        expect(invalid, [message], reason: 'edited before: $edited');
        expect(_shown(tester), [edited ? '06/18/2026' : '03/09/2026']);
      }
    });

    testWidgets('a date it holds, pasted, clears the message', (tester) async {
      final invalid = await open(tester, initial: _march);
      await _paste(tester, 'tomorrow');
      await _paste(tester, '3/9/2026');
      expect(invalid, [message, null]);
      expect(_state(tester).reported, isEmpty);
    });

    testWidgets('a part of it takes a paste of its digits', (tester) async {
      await open(tester, initial: _march);
      final state = _focused(tester);
      state.userUpdateTextEditingValue(
        state.textEditingValue.copyWith(
          selection: const TextSelection(baseOffset: 6, extentOffset: 10),
        ),
        SelectionChangedCause.keyboard,
      );
      await Clipboard.setData(const ClipboardData(text: ''));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async =>
            call.method == 'Clipboard.getData' ? {'text': '2028'} : null,
      );
      await state.pasteText(SelectionChangedCause.keyboard);
      expect(_state(tester).reported, [DateTime(2028, 3, 9)]);
    });

    testWidgets('another order of the parts drops what was being typed', (
      tester,
    ) async {
      Widget host(String locale) => MaterialApp(
        home: Scaffold(
          body: _Field(
            initial: DateTime(2026, 6, 18),
            editor: DateEditorStyle.inline,
            locale: locale,
          ),
        ),
      );
      await tester.pumpWidget(host('en_US'));
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      _focused(tester).selectAll(SelectionChangedCause.keyboard);
      await _type(tester, '0708');
      await tester.pumpWidget(host('fr'));
      await tester.pump();
      expect(_shown(tester), ['18/06/2026']);
      // And the mask is the new one's: a day past the twelfth goes first.
      _focused(tester).selectAll(SelectionChangedCause.keyboard);
      await _type(tester, '19/06/2026');
      expect(_state(tester).value, DateTime(2026, 6, 19));
    });
  });
}
