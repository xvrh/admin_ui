import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Image extends ImageProvider<_Image> {
  final Future<ImageInfo> info;
  const _Image(this.info);

  @override
  Future<_Image> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Image key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(info);
}

Future<ImageInfo> _decoded(WidgetTester tester, int width, int height) async {
  final image = (await tester.runAsync(
    () => createTestImage(width: width, height: height),
  ))!;
  return ImageInfo(image: image);
}

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: SizedBox(width: 200, height: 100, child: child)),
  ),
);

void main() {
  const box = Size(200, 100);

  test('the whole image covers a box of the crop\'s shape exactly', () {
    expect(
      croppedImageRect(box: box, imageAspect: 2),
      const Rect.fromLTWH(0, 0, 200, 100),
    );
    expect(
      croppedImageRect(
        box: box,
        imageAspect: 2,
        crop: const CropValue(rect: Rect.fromLTRB(0.5, 0, 1, 1)),
        fit: BoxFit.contain,
      ),
      const Rect.fromLTWH(-50, 0, 200, 100),
      reason:
          'the right half, a square, contained: centred 100 wide, the '
          'image twice that and shifted left by half its width',
    );
  });

  test('covering, the crop\'s focal point lands as object-position puts '
      'it', () {
    const crop = CropValue(
      rect: Rect.fromLTRB(0, 0, 1, 1),
      focal: Offset(0.5, 0.75),
    );
    final whole = croppedImageRect(box: box, imageAspect: 1, crop: crop);
    expect(whole.size, const Size(200, 200));
    expect(whole.top, -100 * 0.75);

    final centred = croppedImageRect(
      box: box,
      imageAspect: 1,
      crop: const CropValue(),
    );
    expect(centred.top, -50);
  });

  test('a quarter turn swaps the image\'s shape', () {
    expect(CroppedImage.aspectOf(2, const CropValue(quarterTurns: 1)), 0.5);
    expect(
      CroppedImage.aspectOf(
        2,
        const CropValue(rect: Rect.fromLTRB(0, 0, 1, 0.5), quarterTurns: 3),
      ),
      1,
    );
    expect(
      croppedImageRect(
        box: const Size(100, 200),
        imageAspect: 2,
        crop: const CropValue(quarterTurns: 1),
      ),
      const Rect.fromLTWH(0, 0, 100, 200),
    );
  });

  testWidgets('draws the decoded image turned and mirrored where the crop '
      'puts it', (tester) async {
    final info = await _decoded(tester, 40, 20);
    await _pump(
      tester,
      CroppedImage(
        image: _Image(Future.value(info)),
        crop: const CropValue(
          rect: Rect.fromLTRB(0, 0, 1, 0.5),
          quarterTurns: 1,
          flipH: true,
        ),
        semanticLabel: 'A chair',
      ),
    );
    await tester.pump();

    final raw = find.byType(RawImage);
    expect(raw, findsOneWidget);
    expect(
      find.ancestor(of: raw, matching: find.byType(RotatedBox)),
      findsOneWidget,
    );
    final transforms = tester.widgetList<Transform>(
      find.ancestor(of: raw, matching: find.byType(Transform)),
    );
    expect(
      transforms.last.transform.storage[0],
      -1,
      reason: 'mirrored horizontally',
    );
    // The turned image is 20 × 40; its top half, 20 × 20, covers the 200 × 100
    // box at 200 × 200, centred: the whole image is drawn 200 × 400, 50 up.
    final placed = tester.widget<Positioned>(
      find.ancestor(of: raw, matching: find.byType(Positioned)),
    );
    expect(
      Rect.fromLTWH(placed.left!, placed.top!, placed.width!, placed.height!),
      const Rect.fromLTWH(0, -50, 200, 400),
    );
    expect(tester.getSemantics(find.byType(CroppedImage)).label, 'A chair');
  });

  testWidgets('shows the placeholder while loading and the error after a '
      'failure', (tester) async {
    final pending = Completer<ImageInfo>();
    await _pump(
      tester,
      CroppedImage(
        image: _Image(pending.future),
        placeholder: const Text('loading'),
        errorBuilder: (_) => const Text('failed'),
      ),
    );
    expect(find.text('loading'), findsOneWidget);

    pending.completeError(StateError('no bytes'));
    await tester.pump();
    await tester.pump();
    expect(find.text('failed'), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
  });
}
