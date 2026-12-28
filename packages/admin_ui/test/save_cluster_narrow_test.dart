import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _commit = Key('commit');
const _long = 'Save the changes to this record';

/// A cluster over a Cancel button in [width], beside nothing: not compact, as
/// `FormActions` draws it in a dialog.
Future<void> _pump(
  WidgetTester tester, {
  required double width,
  SaveState state = SaveState.clean,
  int invalidCount = 0,
  bool discard = false,
  double textScale = 1,
  TextDirection direction = TextDirection.ltr,
}) {
  tester.view.physicalSize = const Size(3000, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(
              width: width,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: SaveCluster(
                  state: state,
                  invalidCount: invalidCount,
                  onShowInvalid: () {},
                  actions: [Button.ghost('Cancel', onPressed: () {})],
                  onDiscard: discard ? () {} : null,
                  onCommit: () {},
                  commitLabel: _long,
                  commitKey: _commit,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Whether [text] is drawn with an ellipsis.
bool _cut(WidgetTester tester, String text) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    )
    .didExceedMaxLines;

void main() {
  const states = [
    (SaveState.clean, 0, null),
    (SaveState.unsaved, 0, 'Unsaved changes'),
    (SaveState.unsaved, 2, '2 fields need attention'),
    (SaveState.saving, 0, 'Saving…'),
    (SaveState.saved, 0, 'Saved'),
    (SaveState.error, 0, 'Couldn’t save'),
  ];

  for (final (state, invalidCount, message) in states) {
    final name = message ?? 'no status';
    for (final direction in TextDirection.values) {
      testWidgets('$name in a narrow row, ${direction.name}: its message '
          'gives way, then the commit’s label', (tester) async {
        for (final textScale in [1.0, 2.0]) {
          await _pump(
            tester,
            width: 2900,
            state: state,
            invalidCount: invalidCount,
            textScale: textScale,
            direction: direction,
          );
          final whole = tester.getSize(find.byKey(_commit)).width;
          final row = tester.getSize(find.byType(SaveCluster)).width;
          final controls = tester
              .getRect(find.byKey(_commit))
              .expandToInclude(
                tester.getRect(find.widgetWithText(Button, 'Cancel')),
              );
          expect(_cut(tester, _long), isFalse);

          for (var width = row + 20; width > controls.width - 80; width -= 10) {
            await _pump(
              tester,
              width: width,
              state: state,
              invalidCount: invalidCount,
              textScale: textScale,
              direction: direction,
            );
            expect(tester.takeException(), isNull, reason: 'at $width');
            final commit = tester.getSize(find.byKey(_commit)).width;
            expect(
              tester.getSize(find.byType(SaveCluster)).width,
              lessThanOrEqualTo(width),
            );
            if (commit < whole && message != null) {
              expect(_cut(tester, message), isTrue, reason: 'at $width');
            }
          }
          expect(_cut(tester, _long), isTrue);
        }
      });
    }
  }

  testWidgets('a dialog’s Discard keeps its label, and the commit’s is cut', (
    tester,
  ) async {
    await _pump(
      tester,
      width: 420,
      state: SaveState.unsaved,
      discard: true,
      textScale: 1.5,
    );
    expect(tester.takeException(), isNull);
    expect(_cut(tester, 'Discard'), isFalse);
    expect(_cut(tester, 'Cancel'), isFalse);
    expect(_cut(tester, _long), isTrue);
  });
}
