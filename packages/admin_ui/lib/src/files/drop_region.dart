import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'browser_drops.dart'
    if (dart.library.js_interop) 'browser_drops_web.dart';
import 'file.dart';

/// Files being dragged over a [FileDropRegion]: where, in its own space,
/// and their MIME types as far as the browser tells while they are dragged
/// (an empty string for one it does not know).
@immutable
class FileDrag {
  /// A drag at [position] of files of [types].
  const FileDrag({required this.position, required this.types});

  /// The pointer, in the region's coordinates.
  final Offset position;

  /// The dragged files' MIME types.
  final List<String> types;
}

/// Files dropped on a [FileDropRegion], and where, in its own space.
@immutable
class FileDrop {
  /// [files] dropped at [position].
  const FileDrop({required this.position, required this.files});

  /// The pointer, in the region's coordinates.
  final Offset position;

  /// The files, in the order the browser lists them.
  final List<WebFile> files;
}

/// Takes files dragged from outside the app and dropped on [child].
///
/// A drag belongs to the innermost region under the pointer whose [accepts]
/// takes it: a region inside another one is asked first, and a region a tap
/// at that point would not reach (under a dialog, say) is not asked at all.
/// While a region holds the drag, [onOver] follows the pointer; [onLeave]
/// says when the drag moves elsewhere, leaves or ends. [onDrop] gets the
/// files.
///
/// Off the web nothing is ever dragged over it ([webFilesSupported]); a test
/// drives it through [FileDrops].
class FileDropRegion extends StatefulWidget {
  /// A region over [child].
  const FileDropRegion({
    super.key,
    required this.onDrop,
    this.accepts,
    this.onOver,
    this.onLeave,
    this.enabled = true,
    required this.child,
  });

  /// Whether it takes [FileDrag]; null takes any files. When it does not, a
  /// region around it is asked.
  final bool Function(FileDrag drag)? accepts;

  /// The pointer moved while this region holds the drag.
  final ValueChanged<FileDrag>? onOver;

  /// The drag moved to another region, left the app, or ended.
  final VoidCallback? onLeave;

  /// The files were dropped here.
  final ValueChanged<FileDrop> onDrop;

  /// A disabled region is never asked.
  final bool enabled;

  /// What the region covers.
  final Widget child;

  @override
  State<FileDropRegion> createState() => _FileDropRegionState();
}

class _FileDropRegionState extends State<FileDropRegion> {
  @override
  void initState() {
    super.initState();
    FileDrops.instance._add(this);
  }

  @override
  void dispose() {
    FileDrops.instance._remove(this);
    super.dispose();
  }

  bool _takes(FileDrag drag) =>
      widget.enabled && (widget.accepts?.call(drag) ?? true);

  @override
  Widget build(BuildContext context) =>
      _DropProbe(region: this, child: widget.child);
}

/// Where files dragged over the app go: to the innermost [FileDropRegion]
/// under the pointer that takes them. In a browser its drag events feed it,
/// from the first region on; elsewhere nothing does, and a test drives it
/// with [over], [leave] and [drop], in the coordinates of the view.
class FileDrops {
  FileDrops._();

  /// The one dispatcher.
  static final FileDrops instance = FileDrops._();

  final _regions = <_FileDropRegionState>{};
  bool _listening = false;
  _FileDropRegionState? _current;

  void _add(_FileDropRegionState region) {
    _regions.add(region);
    if (!_listening) {
      _listening = true;
      listenToBrowserDrops(this);
    }
  }

  void _remove(_FileDropRegionState region) {
    _regions.remove(region);
    if (identical(_current, region)) _current = null;
  }

  /// Files of [types] are dragged over [position] in the view [viewId];
  /// whether a region takes them.
  bool over(Offset position, List<String> types, {int? viewId}) {
    final found = _regionAt(position, types, viewId);
    if (!identical(found?.$1, _current)) {
      _current?.widget.onLeave?.call();
      _current = found?.$1;
    }
    if (found == null) return false;
    final (region, drag) = found;
    region.widget.onOver?.call(drag);
    return true;
  }

  /// The drag left the app, or was given up.
  void leave() {
    final current = _current;
    _current = null;
    current?.widget.onLeave?.call();
  }

  /// [files] are dropped at [position] in the view [viewId]; whether a
  /// region took them.
  bool drop(Offset position, List<WebFile> files, {int? viewId}) {
    final found = _regionAt(position, [for (final f in files) f.type], viewId);
    leave();
    if (found == null) return false;
    final (region, drag) = found;
    region.widget.onDrop(FileDrop(position: drag.position, files: files));
    return true;
  }

  (_FileDropRegionState, FileDrag)? _regionAt(
    Offset position,
    List<String> types,
    int? viewId,
  ) {
    if (_regions.isEmpty) return null;
    final binding = WidgetsBinding.instance;
    final view = viewId ?? binding.platformDispatcher.implicitView?.viewId;
    if (view == null) return null;
    final result = HitTestResult();
    binding.hitTestInView(result, position, view);
    for (final entry in result.path) {
      final target = entry.target;
      if (target is! _RenderDropProbe || !target.attached) continue;
      final region = target.region;
      if (region == null || !region.mounted) continue;
      final drag = FileDrag(
        position: target.globalToLocal(position),
        types: types,
      );
      if (region._takes(drag)) return (region, drag);
    }
    return null;
  }
}

/// Marks a region's area in hit testing without taking part in it: a pointer
/// over it still reaches whatever it would have.
class _DropProbe extends SingleChildRenderObjectWidget {
  const _DropProbe({required this.region, super.child});

  final _FileDropRegionState region;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDropProbe()..region = region;

  @override
  void updateRenderObject(BuildContext context, _RenderDropProbe renderObject) {
    renderObject.region = region;
  }
}

class _RenderDropProbe extends RenderProxyBoxWithHitTestBehavior {
  _RenderDropProbe() : super(behavior: HitTestBehavior.translucent);

  _FileDropRegionState? region;
}
