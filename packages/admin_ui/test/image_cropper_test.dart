import 'dart:async';
import 'dart:math' as math;

import 'package:admin_ui/src/assets/ui/image_cropper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Never resolves — the cropper shows its loading placeholder, so widget tests
/// don't depend on decoding a real bitmap.
class const _PendingImage() extends ImageProvider<_PendingImage> {
  @override
  Future<_PendingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _PendingImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(Completer<ImageInfo>().future);

  @override
  bool operator ==(Object other) => other is _PendingImage;

  @override
  int get hashCode => 0;
}

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 400, height: 320, child: child)),
  ),
);

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// A cropper over an image of 400 by 200 that fills the stage's width, whose
/// app hands each value back with its next build.
class const _Cropper({
  super.key,
  required final CropValue initial,
  final CropMode mode = CropMode.region,
  final double? lockedAspect,
  final Size? maxSize,
}) extends StatefulWidget {
  @override
  State<_Cropper> createState() => _CropperState();
}

class _CropperState extends State<_Cropper> {
  late CropValue value = widget.initial;
  bool readOnly = false;

  /// What the app itself does to the cropper, whatever the pointer does.
  void change(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) => ImageCropper(
    image: const _PendingImage(),
    imageAspect: 2,
    mode: widget.mode,
    lockedAspect: widget.lockedAspect,
    imageSize: const Size(4000, 2000),
    maxSize: widget.maxSize,
    value: value,
    onChanged: readOnly ? null : (v) => setState(() => value = v),
  );
}

/// The crop as it is, in pixels of the 400 by 200 image.
Rect _cropped(WidgetTester tester) => cropToPixels(
  tester.state<_CropperState>(find.byType(_Cropper)).value.rect,
  const Rect.fromLTWH(0, 0, 400, 200),
);

Matcher _rect(double left, double top, double right, double bottom) =>
    within(distance: 0.01, from: Rect.fromLTRB(left, top, right, bottom));

/// Presses a mouse on the image's pixel ([x], [y]).
Future<TestGesture> _press(
  WidgetTester tester,
  double x,
  double y, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  final stage = tester.getCenter(find.byType(CustomPaint).last);
  final gesture = await tester.startGesture(
    stage + Offset(x - 200, y - 100),
    kind: kind,
  );
  if (kind == PointerDeviceKind.mouse) addTearDown(gesture.removePointer);
  return gesture;
}

const _corners = [
  CropHandle.topLeft,
  CropHandle.topRight,
  CropHandle.bottomLeft,
  CropHandle.bottomRight,
];

/// The way out of the crop from [corner], across and down.
(double, double) _outward(CropHandle corner) => (
  corner == CropHandle.topLeft || corner == CropHandle.bottomLeft ? -1 : 1,
  corner == CropHandle.topLeft || corner == CropHandle.topRight ? -1 : 1,
);

void main() {
  group('cropResize — freeform', () {
    const rect = Rect.fromLTRB(0.2, 0.2, 0.8, 0.8);

    test('an edge moves only its own side', () {
      final r = cropResize(
        rect: rect,
        handle: CropHandle.right,
        deltaNorm: const Offset(-0.1, 0.3),
      );
      expect(r.left, 0.2);
      expect(r.top, 0.2);
      expect(r.bottom, 0.8);
      expect(r.right, closeTo(0.7, 1e-9));
    });

    test('a corner moves both its edges', () {
      final r = cropResize(
        rect: rect,
        handle: CropHandle.topLeft,
        deltaNorm: const Offset(-0.1, -0.05),
      );
      expect(r.left, closeTo(0.1, 1e-9));
      expect(r.top, closeTo(0.15, 1e-9));
      expect(r.right, 0.8);
      expect(r.bottom, 0.8);
    });

    test('clamps inside the unit square', () {
      final r = cropResize(
        rect: rect,
        handle: CropHandle.topLeft,
        deltaNorm: const Offset(-1, -1),
      );
      expect(r.left, 0);
      expect(r.top, 0);
    });

    test('cannot shrink past the minimum size', () {
      final r = cropResize(
        rect: rect,
        handle: CropHandle.left,
        deltaNorm: const Offset(1, 0),
        minNorm: 0.1,
      );
      expect(r.right - r.left, closeTo(0.1, 1e-9));
    });
  });

  group('cropResize — size limits', () {
    test('maxNormW caps how far an edge can grow', () {
      final r = cropResize(
        rect: const Rect.fromLTRB(0.2, 0.2, 0.5, 0.5),
        handle: CropHandle.right,
        deltaNorm: const Offset(1, 0),
        maxNormW: 0.2,
      );
      expect(r.right, closeTo(0.4, 1e-9));
    });

    test('minNormW stops an edge from shrinking past it', () {
      final r = cropResize(
        rect: const Rect.fromLTRB(0.2, 0.2, 0.8, 0.8),
        handle: CropHandle.left,
        deltaNorm: const Offset(1, 0),
        minNormW: 0.3,
      );
      expect(r.width, closeTo(0.3, 1e-9));
    });

    test('maxNormH caps vertical growth independently', () {
      final r = cropResize(
        rect: const Rect.fromLTRB(0.2, 0.2, 0.5, 0.5),
        handle: CropHandle.bottom,
        deltaNorm: const Offset(0, 1),
        maxNormH: 0.1,
      );
      expect(r.height, closeTo(0.1, 1e-9));
    });

    test('a per-axis minimum is honoured under aspect lock', () {
      final r = cropResize(
        rect: const Rect.fromLTRB(0.2, 0.2, 0.4, 0.4),
        handle: CropHandle.bottomRight,
        deltaNorm: Offset.zero,
        lockRatio: 1,
        minNormW: 0.3,
        minNormH: 0.3,
      );
      expect(r.width, closeTo(0.3, 1e-9));
      expect(r.height, closeTo(0.3, 1e-9));
    });
  });

  group('cropResize — aspect locked', () {
    const rect = Rect.fromLTRB(0.2, 0.2, 0.6, 0.6);

    test('edge handles are inert when locked', () {
      final r = cropResize(
        rect: rect,
        handle: CropHandle.right,
        deltaNorm: const Offset(0.2, 0),
        lockRatio: 1,
      );
      expect(r, rect);
    });

    test('a corner keeps the ratio and anchors the opposite corner', () {
      final r = cropResize(
        rect: rect,
        handle: CropHandle.bottomRight,
        deltaNorm: const Offset(0.2, 0),
        lockRatio: 1,
      );
      expect(r.left, closeTo(0.2, 1e-9));
      expect(r.top, closeTo(0.2, 1e-9));
      expect(r.width, closeTo(r.height, 1e-9));
      expect(r.width, greaterThan(rect.width));
    });

    test('a corner goes by the larger movement, up and down too', () {
      // Twice as wide as high: 0.1 up or down is 0.2 across.
      const rect = Rect.fromLTRB(0.4, 0.45, 0.6, 0.55);
      for (final handle in _corners) {
        final (x, y) = _outward(handle);
        for (final (across, along, width) in const [
          (0.0, 0.1, 0.4),
          (0.1, 0.0, 0.3),
          (0.1, 0.1, 0.4),
          (0.3, 0.1, 0.5),
          (0.0, -0.02, 0.16),
          (-0.05, 0.0, 0.15),
          (-0.06, -0.02, 0.14),
          (-0.02, -0.02, 0.16),
          // One outward and the other inward.
          (0.1, -0.05, 0.2),
          (-0.1, 0.1, 0.3),
        ]) {
          final r = cropResize(
            rect: rect,
            handle: handle,
            deltaNorm: Offset(across * x, along * y),
            lockRatio: 2,
          );
          final reason = '$handle by $across, $along';
          expect(r.width, closeTo(width, 1e-9), reason: reason);
          expect(r.height, closeTo(width / 2, 1e-9), reason: reason);
          // The opposite corner stays.
          expect(
            x > 0 ? r.left : r.right,
            closeTo(x > 0 ? rect.left : rect.right, 1e-9),
            reason: reason,
          );
          expect(
            y > 0 ? r.top : r.bottom,
            closeTo(y > 0 ? rect.top : rect.bottom, 1e-9),
            reason: reason,
          );
        }
      }
    });

    test('a corner taken up or down stops at the size limits', () {
      Rect resize(double down) => cropResize(
        rect: rect,
        handle: CropHandle.bottomRight,
        deltaNorm: Offset(0, down),
        lockRatio: 2,
        minNormH: 0.15,
        maxNormH: 0.25,
      );
      // As wide as 0.4 at first, and 0.2 more for each 0.1 down.
      expect(resize(0.02).width, closeTo(0.44, 1e-9));
      expect(resize(0.3).height, closeTo(0.25, 1e-9));
      expect(resize(-0.3).height, closeTo(0.15, 1e-9));
    });

    test('a corner taken past the opposite one stays at the minimum', () {
      for (final handle in _corners) {
        final (x, y) = _outward(handle);
        final r = cropResize(
          rect: rect,
          handle: handle,
          deltaNorm: Offset(-x, -y),
          lockRatio: 1,
          minNorm: 0.1,
        );
        expect(r.width, closeTo(0.1, 1e-9), reason: '$handle');
      }
    });

    test('growth is capped by the nearer bound, ratio intact', () {
      final r = cropResize(
        rect: rect,
        handle: CropHandle.bottomRight,
        deltaNorm: const Offset(5, 5),
        lockRatio: 1,
      );
      expect(r.right, lessThanOrEqualTo(1.0));
      expect(r.bottom, lessThanOrEqualTo(1.0));
      expect(r.width, closeTo(r.height, 1e-9));
    });
  });

  group('cropMove', () {
    test('slides within bounds', () {
      final r = cropMove(
        const Rect.fromLTRB(0.2, 0.2, 0.5, 0.5),
        const Offset(0.1, -0.1),
      );
      expect(r.left, closeTo(0.3, 1e-9));
      expect(r.top, closeTo(0.1, 1e-9));
      expect(r.right, closeTo(0.6, 1e-9));
      expect(r.bottom, closeTo(0.4, 1e-9));
    });

    test('clamps so the rect stays fully inside', () {
      final r = cropMove(
        const Rect.fromLTRB(0.7, 0.7, 0.9, 0.9),
        const Offset(0.5, 0.5),
      );
      expect(r.right, closeTo(1.0, 1e-9));
      expect(r.bottom, closeTo(1.0, 1e-9));
      expect(r.width, closeTo(0.2, 1e-9));
    });
  });

  group('cropClampFocal', () {
    const rect = Rect.fromLTRB(0.3, 0.3, 0.7, 0.7);
    test('inside is unchanged', () {
      expect(
        cropClampFocal(const Offset(0.5, 0.5), rect),
        const Offset(0.5, 0.5),
      );
    });
    test('outside is pulled to the edge', () {
      expect(
        cropClampFocal(const Offset(0.1, 0.9), rect),
        const Offset(0.3, 0.7),
      );
    });
  });

  group('focalCrop', () {
    test('a square crop of a wide image fills the height', () {
      final r = focalCrop(
        focal: const Offset(0.5, 0.5),
        imageAspect: 16 / 9,
        targetAspect: 1,
      );
      expect(r.height, closeTo(1.0, 1e-9));
      expect(r.width, lessThan(1.0));
      expect(r.center.dx, closeTo(0.5, 1e-9));
    });

    test('keeps the focal centred until it hits a wall, then clamps', () {
      final r = focalCrop(
        focal: const Offset(0.95, 0.5),
        imageAspect: 16 / 9,
        targetAspect: 1,
      );
      expect(r.right, closeTo(1.0, 1e-9));
      expect(r.left, closeTo(1 - r.width, 1e-9));
    });

    test('output rect has the requested visual aspect', () {
      final r = focalCrop(
        focal: const Offset(0.5, 0.5),
        imageAspect: 16 / 9,
        targetAspect: 4 / 3,
      );
      final visual = (r.width * 16 / 9) / r.height;
      expect(visual, closeTo(4 / 3, 1e-9));
    });
  });

  group('cropRotate', () {
    const v = CropValue(
      rect: Rect.fromLTRB(0.1, 0.2, 0.5, 0.9),
      focal: Offset(0.3, 0.4),
    );

    test('clockwise maps the rect and focal into the turned frame', () {
      final r = cropRotate(v, 1);
      expect(r.quarterTurns, 1);
      expect(r.rect.left, closeTo(0.1, 1e-9));
      expect(r.rect.top, closeTo(0.1, 1e-9));
      expect(r.rect.right, closeTo(0.8, 1e-9));
      expect(r.rect.bottom, closeTo(0.5, 1e-9));
      expect(r.focal!.dx, closeTo(0.6, 1e-9));
      expect(r.focal!.dy, closeTo(0.3, 1e-9));
    });

    test('counter-clockwise wraps quarterTurns to 3', () {
      final r = cropRotate(v, -1);
      expect(r.quarterTurns, 3);
      expect(r.rect, const Rect.fromLTRB(0.2, 0.5, 0.9, 0.9));
    });

    test('four clockwise turns are the identity', () {
      var r = v;
      for (var i = 0; i < 4; i++) {
        r = cropRotate(r, 1);
      }
      expect(r.quarterTurns, 0);
      expect(r.rect.left, closeTo(v.rect.left, 1e-9));
      expect(r.rect.top, closeTo(v.rect.top, 1e-9));
      expect(r.rect.right, closeTo(v.rect.right, 1e-9));
      expect(r.rect.bottom, closeTo(v.rect.bottom, 1e-9));
      expect(r.focal!.dx, closeTo(v.focal!.dx, 1e-9));
    });
  });

  group('cropFlip', () {
    const v = CropValue(
      rect: Rect.fromLTRB(0.1, 0.2, 0.5, 0.9),
      focal: Offset(0.3, 0.4),
    );

    test('horizontal mirrors x and toggles the flag', () {
      final r = cropFlip(v, Axis.horizontal);
      expect(r.flipH, isTrue);
      expect(r.rect, const Rect.fromLTRB(0.5, 0.2, 0.9, 0.9));
      expect(r.focal!.dx, closeTo(0.7, 1e-9));
      expect(r.focal!.dy, closeTo(0.4, 1e-9));
    });

    test('vertical mirrors y and toggles the flag', () {
      final r = cropFlip(v, Axis.vertical);
      expect(r.flipV, isTrue);
      expect(r.rect.left, closeTo(0.1, 1e-9));
      expect(r.rect.top, closeTo(0.1, 1e-9));
      expect(r.rect.right, closeTo(0.5, 1e-9));
      expect(r.rect.bottom, closeTo(0.8, 1e-9));
      expect(r.focal!.dy, closeTo(0.6, 1e-9));
    });

    test('flipping twice restores the original', () {
      final r = cropFlip(cropFlip(v, Axis.horizontal), Axis.horizontal);
      expect(r.flipH, isFalse);
      expect(r.rect.left, closeTo(v.rect.left, 1e-9));
      expect(r.rect.right, closeTo(v.rect.right, 1e-9));
    });
  });

  group('cropNudge', () {
    const v = CropValue(
      rect: Rect.fromLTRB(0.2, 0.2, 0.6, 0.6),
      focal: Offset(0.4, 0.4),
    );

    test('moves the crop and drags the focal along', () {
      final r = cropNudge(v, const Offset(0.1, 0));
      expect(r.rect.left, closeTo(0.3, 1e-9));
      expect(r.rect.right, closeTo(0.7, 1e-9));
      expect(r.focal!.dx, closeTo(0.4, 1e-9));
    });

    test('focal mode moves only the focal, clamped to the crop', () {
      final r = cropNudge(v, const Offset(0.5, 0), focal: true);
      expect(r.rect, v.rect);
      expect(r.focal!.dx, closeTo(0.6, 1e-9));
    });

    test('crop nudge is bounded by the image edge', () {
      final r = cropNudge(v, const Offset(1, 0));
      expect(r.rect.right, closeTo(1.0, 1e-9));
      expect(r.rect.width, closeTo(0.4, 1e-9));
    });
  });

  group('frame mode geometry', () {
    test('maxFramedRect is the largest centred rect of the aspect', () {
      final r = maxFramedRect(0.5625); // square frame over a 16:9 image
      expect(r.height, closeTo(1.0, 1e-9));
      expect(r.width, closeTo(0.5625, 1e-9));
      expect(r.center.dx, closeTo(0.5, 1e-9));
    });

    test('cropZoom shrinks the window toward the centre', () {
      final v = CropValue(rect: maxFramedRect(1));
      final z = cropZoom(v, 2, lockRatio: 1);
      expect(z.rect.width, closeTo(0.5, 1e-9));
      expect(z.rect.center.dx, closeTo(0.5, 1e-9));
      expect(z.rect.center.dy, closeTo(0.5, 1e-9));
    });

    test('cropZoom cannot zoom out past the full window', () {
      final v = const CropValue(rect: Rect.fromLTRB(0.3, 0.3, 0.7, 0.7));
      final z = cropZoom(v, 0.1, lockRatio: 1);
      expect(z.rect, maxFramedRect(1));
    });

    test('cropZoom is bounded by maxZoom', () {
      final v = CropValue(rect: maxFramedRect(1));
      final z = cropZoom(v, 1000, lockRatio: 1, maxZoom: 4);
      expect(z.rect.width, closeTo(0.25, 1e-9));
    });

    test('cropZoom keeps a corner focus in place', () {
      final v = CropValue(rect: maxFramedRect(1));
      final z = cropZoom(v, 2, lockRatio: 1, focus: const Offset(1, 1));
      expect(z.rect.right, closeTo(1.0, 1e-9));
      expect(z.rect.bottom, closeTo(1.0, 1e-9));
    });

    test('framedImageRect scales the image so the rect fills the frame', () {
      final img = framedImageRect(
        const Rect.fromLTRB(0.25, 0.25, 0.75, 0.75),
        const Rect.fromLTWH(0, 0, 100, 100),
      );
      expect(img.width, closeTo(200, 1e-9));
      expect(img.left, closeTo(-50, 1e-9));
    });
  });

  group('straightenCoverScale', () {
    test('is 1 at zero angle', () {
      expect(straightenCoverScale(0, 16 / 9), closeTo(1, 1e-9));
    });

    test('a square needs root-2 at 45 degrees', () {
      expect(straightenCoverScale(45, 1), closeTo(math.sqrt2, 1e-9));
    });

    test('grows with the angle and is symmetric in sign', () {
      expect(
        straightenCoverScale(10, 16 / 9),
        closeTo(straightenCoverScale(-10, 16 / 9), 1e-9),
      );
      expect(
        straightenCoverScale(10, 16 / 9),
        greaterThan(straightenCoverScale(5, 16 / 9)),
      );
    });
  });

  group('CropValue serialization', () {
    test('round-trips a crop with a focal point', () {
      const v = CropValue(
        rect: Rect.fromLTRB(0.1, 0.2, 0.8, 0.9),
        focal: Offset(0.4, 0.6),
      );
      expect(CropValue.fromJson(v.toJson()), v);
    });

    test('omits a null focal and round-trips', () {
      const v = CropValue(rect: Rect.fromLTRB(0, 0, 0.5, 0.5));
      expect(v.toJson().containsKey('focal'), isFalse);
      expect(CropValue.fromJson(v.toJson()), v);
    });

    test('accepts integer numbers from JSON', () {
      final v = CropValue.fromJson(const {
        'rect': [0, 0, 1, 1],
        'focal': [1, 0],
      });
      expect(v.rect, const Rect.fromLTRB(0, 0, 1, 1));
      expect(v.focal, const Offset(1, 0));
    });

    test('round-trips rotation, flip and straighten angle', () {
      const v = CropValue(
        rect: Rect.fromLTRB(0.1, 0.1, 0.6, 0.6),
        quarterTurns: 3,
        flipH: true,
        angle: -7.5,
      );
      final json = v.toJson();
      expect(json['rot'], 3);
      expect(json['flipH'], true);
      expect(json.containsKey('flipV'), isFalse);
      expect(json['angle'], -7.5);
      expect(CropValue.fromJson(json), v);
    });

    test('omits an identity transform and defaults it back on read', () {
      const v = CropValue(rect: Rect.fromLTRB(0, 0, 1, 1));
      final json = v.toJson();
      expect(json.containsKey('rot'), isFalse);
      final back = CropValue.fromJson(json);
      expect(back.quarterTurns, 0);
      expect(back.flipH, isFalse);
      expect(back.flipV, isFalse);
    });
  });

  group('cropHitTest', () {
    const crop = Rect.fromLTRB(100, 100, 300, 300);

    test('corners take priority', () {
      expect(
        cropHitTest(cropPx: crop, point: const Offset(102, 98)),
        CropHandle.topLeft,
      );
    });

    test('edges register between corners when unlocked', () {
      expect(
        cropHitTest(cropPx: crop, point: const Offset(200, 101)),
        CropHandle.top,
      );
    });

    test('edges are suppressed when locked', () {
      expect(
        cropHitTest(cropPx: crop, point: const Offset(200, 101), locked: true),
        CropHandle.move,
      );
    });

    test('interior is a move', () {
      expect(
        cropHitTest(cropPx: crop, point: const Offset(200, 200)),
        CropHandle.move,
      );
    });

    test('focal beats everything when present', () {
      expect(
        cropHitTest(
          cropPx: crop,
          point: const Offset(200, 200),
          focalPx: const Offset(200, 200),
        ),
        CropHandle.focal,
      );
    });

    test('a miss returns null', () {
      expect(cropHitTest(cropPx: crop, point: const Offset(10, 10)), isNull);
    });
  });

  group('widget', () {
    testWidgets('region mode emits a new value on drag', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _host(
          ImageCropper(
            image: const _PendingImage(),
            imageAspect: 16 / 9,
            value: const CropValue(rect: Rect.fromLTRB(0.2, 0.2, 0.8, 0.8)),
            onChanged: (_) => calls++,
          ),
        ),
      );
      await tester.pump();
      await tester.drag(find.byType(ImageCropper), const Offset(15, 0));
      await tester.pump();
      expect(calls, greaterThan(0));
    });

    testWidgets('frame mode builds and pans without resizing', (tester) async {
      final initial = CropValue(rect: maxFramedRect(1 / (16 / 9)));
      CropValue? out;
      await tester.pumpWidget(
        _host(
          ImageCropper(
            image: const _PendingImage(),
            imageAspect: 16 / 9,
            mode: CropMode.frame,
            lockedAspect: 1,
            value: initial,
            onChanged: (v) => out = v,
          ),
        ),
      );
      await tester.pump();
      await tester.drag(find.byType(ImageCropper), const Offset(20, 0));
      await tester.pump();
      expect(out, isNotNull);
      expect(out!.rect.width, closeTo(initial.rect.width, 1e-9));
    });

    testWidgets(
      'a crop outside its limits answers a drag from its first move',
      (tester) async {
        // The whole image, of which each cropper allows a part 200 wide.
        for (final (cropper, at, by, moved) in [
          (
            const _Cropper(initial: CropValue.full, lockedAspect: 1),
            const Offset(399, 199),
            const Offset(-20, -20),
            [_rect(0, 0, 180, 180), _rect(0, 0, 160, 160)],
          ),
          (
            const _Cropper(initial: CropValue.full, lockedAspect: 1),
            Offset.zero,
            const Offset(20, 20),
            [_rect(220, 20, 400, 200), _rect(240, 40, 400, 200)],
          ),
          (
            const _Cropper(initial: CropValue.full, maxSize: Size(2000, 2000)),
            const Offset(399, 100),
            const Offset(-20, 0),
            [_rect(0, 0, 180, 200), _rect(0, 0, 160, 200)],
          ),
        ]) {
          await tester.pumpWidget(
            _host(KeyedSubtree(key: UniqueKey(), child: cropper)),
          );
          final mouse = await _press(tester, at.dx, at.dy);
          for (final expected in moved) {
            await mouse.moveBy(by);
            await tester.pump();
            expect(_cropped(tester), expected);
          }
          // Back to where it was pressed, it is as large as is allowed.
          await mouse.moveBy(by * -2.0);
          await tester.pump();
          expect(_cropped(tester).width, closeTo(200, 0.01));
          await mouse.up();
        }
      },
      variant: _desktops,
    );
  });

  group('a drag stays under the pointer', () {
    const middle = CropValue(rect: Rect.fromLTRB(0.25, 0.25, 0.75, 0.75));

    testWidgets('when several moves come in one frame', (tester) async {
      await tester.pumpWidget(_host(const _Cropper(initial: middle)));
      Future<void> drag(double x, double y, Offset by) async {
        final mouse = await _press(tester, x, y);
        for (var i = 0; i < 4; i++) {
          await mouse.moveBy(by / 4);
        }
        await mouse.up();
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(_cropped(tester), _rect(100, 50, 300, 150));
      // An edge, a corner, then the whole of it.
      await drag(300, 100, const Offset(40, 0));
      expect(_cropped(tester), _rect(100, 50, 340, 150));
      await drag(100, 50, const Offset(20, 40));
      expect(_cropped(tester), _rect(120, 90, 340, 150));
      await drag(230, 120, const Offset(-60, -40));
      expect(_cropped(tester), _rect(60, 50, 280, 110));
    }, variant: _desktops);

    testWidgets('back from past a limit, where it waits for it', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const _Cropper(initial: middle)));
      Future<void> move(TestGesture mouse, double dx, double dy) async {
        await mouse.moveBy(Offset(dx, dy));
        await tester.pump();
      }

      // The right edge, past the image's by 60.
      final edge = await _press(tester, 300, 100);
      await move(edge, 160, 0);
      expect(_cropped(tester).right, closeTo(400, 0.01));
      await move(edge, -50, 0);
      expect(_cropped(tester).right, closeTo(400, 0.01));
      await move(edge, -110, 0);
      expect(_cropped(tester), _rect(100, 50, 300, 150));
      await edge.up();

      // The whole crop, into the top left corner and back.
      final crop = await _press(tester, 200, 100);
      await move(crop, -170, -80);
      expect(_cropped(tester), _rect(0, 0, 200, 100));
      await move(crop, 60, 20);
      expect(_cropped(tester), _rect(0, 0, 200, 100));
      await move(crop, 110, 60);
      expect(_cropped(tester), _rect(100, 50, 300, 150));
      await crop.up();
    }, variant: _desktops);

    testWidgets('with a corner that keeps its ratio', (tester) async {
      // A square of 60 in the middle, with room for 70 more up and down.
      const square = CropValue(rect: Rect.fromLTRB(0.425, 0.35, 0.575, 0.65));
      for (final corner in _corners) {
        await tester.pumpWidget(
          _host(
            _Cropper(key: ValueKey(corner), initial: square, lockedAspect: 1),
          ),
        );
        expect(_cropped(tester), _rect(170, 70, 230, 130));
        final (x, y) = _outward(corner);
        final mouse = await _press(tester, 200 + 30 * x, 100 + 30 * y);
        // Where the mouse is outward of where it pressed, and the crop's side.
        var last = Offset.zero;
        for (final (across, along, side) in const [
          // Straight up or down, straight sideways, then both.
          (0.0, 20.0, 80.0),
          (25.0, 0.0, 85.0),
          (30.0, 40.0, 100.0),
          // Inward: straight up or down, straight sideways, then both.
          (0.0, -20.0, 40.0),
          (-20.0, 0.0, 40.0),
          (-20.0, -10.0, 40.0),
          // One outward and the other inward.
          (30.0, -10.0, 80.0),
          (-20.0, 10.0, 50.0),
          // Past the opposite corner, at the smallest, and back.
          (-90.0, -80.0, 24.0),
          (-50.0, -45.0, 24.0),
          (-30.0, -25.0, 30.0),
          // Past the image's edge, and back.
          (10.0, 120.0, 130.0),
          (150.0, 90.0, 130.0),
          (20.0, 50.0, 110.0),
          (0.0, 0.0, 60.0),
        ]) {
          final to = Offset(across * x, along * y);
          await mouse.moveBy(to - last);
          last = to;
          await tester.pump();
          final opposite = Offset(200 - 30 * x, 100 - 30 * y);
          expect(
            _cropped(tester),
            within(
              distance: 0.01,
              from: Rect.fromPoints(
                opposite,
                opposite + Offset(side * x, side * y),
              ),
            ),
            reason: '$corner by $across, $along',
          );
        }
        await mouse.up();
      }
    }, variant: _desktops);

    testWidgets('with the image under a fixed frame', (tester) async {
      // Zoomed in twice: a pixel of the frame is half one of the image.
      await tester.pumpWidget(
        _host(
          const _Cropper(
            initial: middle,
            mode: CropMode.frame,
            lockedAspect: 2,
          ),
        ),
      );
      final mouse = await _press(tester, 200, 100);
      for (var i = 0; i < 4; i++) {
        await mouse.moveBy(const Offset(20, 10));
      }
      await tester.pump();
      expect(_cropped(tester), _rect(60, 30, 260, 130));

      // To the image's own corner, past it by 60 of the frame's pixels.
      await mouse.moveBy(const Offset(180, 110));
      await tester.pump();
      expect(_cropped(tester), _rect(0, 0, 200, 100));
      await mouse.moveBy(const Offset(-260, -150));
      await tester.pump();
      expect(_cropped(tester), _rect(100, 50, 300, 150));

      // A zoom by the wheel meanwhile is where the drag goes on from.
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byType(CustomPaint).last),
          scrollDelta: const Offset(0, -20),
        ),
      );
      await tester.pump();
      final zoomed = _cropped(tester);
      expect(zoomed.width, closeTo(200 / 1.1, 0.01));
      await mouse.moveBy(const Offset(-44, 0));
      await tester.pump();
      expect(_cropped(tester).left, closeTo(zoomed.left + 20, 0.01));
      expect(_cropped(tester).width, closeTo(zoomed.width, 0.01));
      await mouse.up();
    }, variant: _desktops);

    testWidgets('once it can change again, after the app made it read-only', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const _Cropper(initial: middle)));
      final app = tester.state<_CropperState>(find.byType(_Cropper));
      final mouse = await _press(tester, 200, 100);
      await mouse.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(_cropped(tester), _rect(120, 50, 320, 150));

      app.change(() => app.readOnly = true);
      await tester.pump();
      await mouse.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_cropped(tester), _rect(120, 50, 320, 150));

      app.change(() => app.readOnly = false);
      await tester.pump();
      await mouse.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(_cropped(tester), _rect(150, 50, 350, 150));
      await mouse.up();
    }, variant: _desktops);

    testWidgets('from the new crop, once the app turned or flipped the image', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const _Cropper(initial: middle)));
      final app = tester.state<_CropperState>(find.byType(_Cropper));
      const corner = Rect.fromLTRB(0, 0, 0.5, 0.5);
      for (final (value, across) in const [
        (CropValue(rect: corner, flipH: true), 0.1),
        (CropValue(rect: corner, flipV: true), 0.1),
        // Upright, the image is 160 wide on the stage, where it was 400.
        (CropValue(rect: corner, quarterTurns: 1), 0.25),
      ]) {
        app.change(() => app.value = middle);
        await tester.pump();
        final mouse = await _press(tester, 200, 100);
        await mouse.moveBy(const Offset(20, 0));
        await tester.pump();
        app.change(() => app.value = value);
        await tester.pump();
        await mouse.moveBy(const Offset(40, 0));
        await tester.pump();
        expect(
          app.value.rect,
          within(distance: 1e-9, from: corner.translate(across, 0)),
        );
        expect(app.value.copyWith(rect: corner), value);
        await mouse.up();
      }
    }, variant: _desktops);

    testWidgets('with a finger in a page that scrolls, by what it landed on', (
      tester,
    ) async {
      // What the finger lands on goes with it from there, not from where it
      // had gone far enough to be told from a tap.
      Future<Rect> drag(CropMode mode) async {
        await tester.pumpWidget(
          _host(
            ListView(
              key: ValueKey(mode),
              children: [
                SizedBox(
                  height: 320,
                  child: _Cropper(initial: middle, mode: mode, lockedAspect: 2),
                ),
                const SizedBox(height: 600),
              ],
            ),
          ),
        );
        final finger = await _press(
          tester,
          100,
          50,
          kind: PointerDeviceKind.touch,
        );
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(8, 4));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await finger.up();
        return _cropped(tester);
      }

      // The crop's top left corner, then the image under the frame, where a
      // pixel is half one of the image.
      expect(await drag(CropMode.region), _rect(180, 90, 300, 150));
      expect(await drag(CropMode.frame), _rect(60, 30, 260, 130));
    });
  });

  for (final mode in CropMode.values) {
    testWidgets('dragging the crop by ${mode.name} gives it the keyboard, and '
        'its outline shows at the next key', (tester) async {
      await tester.pumpWidget(
        _host(
          _Cropper(
            initial: const CropValue(rect: Rect.fromLTRB(0.4, 0.4, 0.6, 0.6)),
            mode: mode,
            lockedAspect: 2,
          ),
        ),
      );
      // Drawn round the crop, and seen through.
      final outline = paints
        ..something(
          (method, arguments) =>
              method == #drawRect &&
              (arguments[1] as Paint).style == PaintingStyle.stroke &&
              ((arguments[1] as Paint).color.a - 0.7).abs() < 0.01,
        );
      final crop = find.byType(CustomPaint).last;

      final mouse = await _press(tester, 200, 100);
      await mouse.moveBy(const Offset(20, 0));
      await mouse.up();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'ImageCropper');
      expect(crop, isNot(outline));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(crop, outline);
      await (await _press(tester, 200, 100)).up();
      await tester.pump();
      expect(crop, isNot(outline));
    }, variant: _desktops);
  }
}
