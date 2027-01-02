import 'package:admin_ui/src/common/text_metrics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A box sized by textWidthOf is as wide as the Text it is for.

void main() {
  testWidgets('a text is measured as it is laid out, the text scale and the '
      'reader\'s own spacing included', (tester) async {
    const text = 'Market stall, 1,275';
    const style = TextStyle(fontSize: 12, letterSpacing: 0.5);
    for (final (scale, letters, words) in [
      (1.0, null, null),
      (2.0, null, null),
      (1.0, 1.44, 1.92),
      (1.5, 1.44, null),
      (1.5, null, 1.92),
    ]) {
      late double measured;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: MediaQuery.applyTextStyleOverrides(
              letterSpacingOverride: letters,
              wordSpacingOverride: words,
              lineHeightScaleFactorOverride: null,
              paragraphSpacingOverride: null,
              child: Center(
                child: Builder(
                  builder: (context) {
                    measured = textWidthOf(context, text, style, exact: true);
                    return const Text(text, style: style, maxLines: 1);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.text(text)).width,
        closeTo(measured, 0.01),
        reason: '$scale $letters $words',
      );
    }
  });
}
