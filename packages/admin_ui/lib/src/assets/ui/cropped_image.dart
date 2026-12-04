import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'image_cropper.dart';

/// [image] drawn through [crop] as the cropper shows it: turned, mirrored,
/// straightened and cut to its rect. An app shows a chosen crop with it
/// wherever the image appears, so what the person cropped is what they see.
///
/// [fit] says how the crop meets the box it is given:
/// - [BoxFit.cover] fills the box, cutting the crop further to the box's
///   shape. The crop's focal point stays in frame, placed as CSS
///   `object-position` places it: the focal at 30 % across the crop lands
///   30 % across the box's overflow. Without a focal point, the crop's
///   centre.
/// - [BoxFit.contain] draws the whole crop, centred in the box. Give the box
///   the crop's shape ([aspectOf]) to fill it.
///
/// While it loads, [placeholder] shows; if it fails, [errorBuilder] does.
class CroppedImage extends StatefulWidget {
  final ImageProvider image;
  final CropValue? crop;
  final BoxFit fit;
  final String? semanticLabel;
  final Widget? placeholder;
  final WidgetBuilder? errorBuilder;

  const CroppedImage({
    super.key,
    required this.image,
    this.crop,
    this.fit = BoxFit.cover,
    this.semanticLabel,
    this.placeholder,
    this.errorBuilder,
  }) : assert(
         fit == BoxFit.cover || fit == BoxFit.contain,
         'CroppedImage covers or contains its box',
       );

  /// The width / height of [crop] as drawn from an image of [imageAspect]:
  /// the shape to give a box that shows the whole crop and nothing else.
  static double aspectOf(double imageAspect, CropValue? crop) {
    final c = crop ?? CropValue.full;
    final turned = c.quarterTurns.isOdd ? 1 / imageAspect : imageAspect;
    return turned * c.rect.width / c.rect.height;
  }

  @override
  State<CroppedImage> createState() => _CroppedImageState();
}

/// Where the whole turned image goes, in a box of [box], so that [crop]'s
/// rect lands as [fit] places it (see [CroppedImage]).
Rect croppedImageRect({
  required Size box,
  required double imageAspect,
  CropValue? crop,
  BoxFit fit = BoxFit.cover,
}) {
  final c = crop ?? CropValue.full;
  final aspect = CroppedImage.aspectOf(imageAspect, c);
  final wider = box.width / box.height > aspect;
  final covers = fit == BoxFit.cover;
  final Size shown = wider == covers
      ? Size(box.width, box.width / aspect)
      : Size(box.height * aspect, box.height);
  final focal = c.focal;
  final fx = focal == null
      ? 0.5
      : ((focal.dx - c.rect.left) / c.rect.width).clamp(0.0, 1.0);
  final fy = focal == null
      ? 0.5
      : ((focal.dy - c.rect.top) / c.rect.height).clamp(0.0, 1.0);
  final frame = covers
      ? Rect.fromLTWH(
          (box.width - shown.width) * fx,
          (box.height - shown.height) * fy,
          shown.width,
          shown.height,
        )
      : Alignment.center.inscribe(shown, Offset.zero & box);
  return framedImageRect(c.rect, frame);
}

class _CroppedImageState extends State<CroppedImage> {
  ImageStream? _stream;
  ImageInfo? _info;
  bool _failed = false;
  late final _listener = ImageStreamListener(
    _onImage,
    onError: (_, _) {
      if (mounted) setState(() => _failed = true);
    },
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(CroppedImage old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) _resolve();
  }

  void _resolve() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _failed = false;
    _stream = stream..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool _) {
    if (!mounted) {
      info.dispose();
      return;
    }
    setState(() {
      _info?.dispose();
      _info = info;
      _failed = false;
    });
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _info?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final Widget child;
    if (_failed) {
      child = widget.errorBuilder?.call(context) ?? _empty;
    } else if (info == null) {
      child = widget.placeholder ?? _empty;
    } else {
      child = LayoutBuilder(
        builder: (context, constraints) {
          final aspect = info.image.width / info.image.height;
          final c = widget.crop ?? CropValue.full;
          final whole = croppedImageRect(
            box: constraints.biggest,
            imageAspect: aspect,
            crop: c,
            fit: widget.fit,
          );
          return ClipRect(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fromRect(
                  rect: whole,
                  child: Transform.flip(
                    flipX: c.flipH,
                    flipY: c.flipV,
                    child: Transform.rotate(
                      angle: c.angle * math.pi / 180,
                      child: Transform.scale(
                        scale: straightenCoverScale(
                          c.angle,
                          whole.width / whole.height,
                        ),
                        child: RotatedBox(
                          quarterTurns: c.quarterTurns,
                          child: RawImage(
                            image: info.image,
                            scale: info.scale,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
    return Semantics(
      image: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: child,
    );
  }

  static const _empty = SizedBox.expand();
}
