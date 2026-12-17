// Files dragged onto a macOS app, from Finder or any app that drags files,
// fed to FileDrops as a browser's drag events feed it on the web.
//
// Flutter's own view takes the drags. It is moved to a subclass made here,
// at runtime, as key-value observing moves an object it observes, whose drag
// methods call Dart. A view of the kit's own laid over Flutter's would need a
// hit test in Dart to let clicks through, and a hot restart, which ends the
// isolate a callback belongs to, would leave every click reaching a callback
// that is gone. A drag still does, until a region mounts in the new isolate
// and points the class at it; so the view takes drags only while a region is
// mounted.

import 'dart:ffi';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:mime/mime.dart';

import '../macos/objc.dart';
import 'drop_region.dart';
import 'local_file.dart';

const _dragOperationNone = 0;
const _dragOperationCopy = 1;

var _wanted = false;
var _retrying = false;

/// The views moved to [_dropClass], by address, and their Flutter view's id.
final _viewIds = <int, int?>{};

/// The MIME types of what is dragged now, from its names.
List<String>? _dragTypes;

/// While [wanted], Flutter's views in the app's windows take files dragged
/// over them, for [FileDrops]; once not, they take none.
void followMacDrops({required bool wanted}) {
  _wanted = wanted;
  if (!inFlutterMacApp) return;
  final flutterView = cls('FlutterView');
  final fileUrls = nsArray([nsString('public.file-url')]);
  var found = false;
  final app = send(cls('NSApplication'), 'sharedApplication');
  for (final window in nsArrayItems(send(app, 'windows'))) {
    for (final view in _flutterViews(
      send(window, 'contentView'),
      flutterView,
    )) {
      if (classOf(view) == flutterView) setClassOf(view, _dropClass);
      // Another subclass, such as key-value observing's, took it first.
      if (classOf(view) != _dropClass) continue;
      found = true;
      _viewIds.putIfAbsent(view.address, () => _viewIdOf(view));
      if (wanted) {
        sendVoid1(view, 'registerForDraggedTypes:', fileUrls);
      } else {
        sendVoid(view, 'unregisterDraggedTypes');
      }
    }
  }
  // A region may mount before its window holds Flutter's view.
  if (!found && wanted && !_retrying) {
    _retrying = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _retrying = false;
      followMacDrops(wanted: _wanted);
    });
  }
}

/// Flutter's views in [view]'s tree, not looking inside one.
Iterable<Id> _flutterViews(Id view, Id flutterView) sync* {
  if (view == nullptr) return;
  if (isKindOf(view, flutterView)) {
    yield view;
    return;
  }
  for (final subview in nsArrayItems(send(view, 'subviews'))) {
    yield* _flutterViews(subview, flutterView);
  }
}

/// The id of the Flutter view [view] shows: its controller's, the next
/// responder of a view above it. Null when none says, for the implicit view.
int? _viewIdOf(Id view) {
  final controller = cls('FlutterViewController');
  for (var at = view; at != nullptr; at = send(at, 'superview')) {
    final next = send(at, 'nextResponder');
    if (next != nullptr &&
        isKindOf(next, controller) &&
        respondsTo(next, 'viewIdentifier')) {
      return sendInt(next, 'viewIdentifier');
    }
  }
  return null;
}

/// FlutterView's subclass taking drags, made or pointed at this isolate's
/// callbacks the first time this isolate needs it.
final Id _dropClass = defineClass(
  cls('FlutterView'),
  'AdminUiFileDropFlutterView',
  {
    'draggingEntered:': (
      NativeCallable<Uint64 Function(Id, Id, Id)>.isolateLocal(
        _entered,
        exceptionalReturn: _dragOperationNone,
      ).nativeFunction.cast(),
      'Q@:@',
    ),
    'draggingUpdated:': (
      NativeCallable<Uint64 Function(Id, Id, Id)>.isolateLocal(
        _updated,
        exceptionalReturn: _dragOperationNone,
      ).nativeFunction.cast(),
      'Q@:@',
    ),
    'draggingExited:': (
      NativeCallable<Void Function(Id, Id, Id)>.isolateLocal(_left)
          .nativeFunction
          .cast(),
      'v@:@',
    ),
    'draggingEnded:': (
      NativeCallable<Void Function(Id, Id, Id)>.isolateLocal(_left)
          .nativeFunction
          .cast(),
      'v@:@',
    ),
    'performDragOperation:': (
      NativeCallable<Bool Function(Id, Id, Id)>.isolateLocal(
        _performed,
        exceptionalReturn: false,
      ).nativeFunction.cast(),
      '$boolEncoding@:@',
    ),
  },
);

int _entered(Id view, Id selector, Id info) {
  _dragTypes = null;
  return _updated(view, selector, info);
}

int _updated(Id view, Id selector, Id info) {
  try {
    final types = _dragTypes ??= [
      for (final path in _pathsDragged(info)) lookupMimeType(path) ?? '',
    ];
    final taken = FileDrops.instance.over(
      _pointer(view, info),
      types,
      viewId: _viewId(view),
    );
    return taken ? _dragOperationCopy : _dragOperationNone;
  } catch (error, stack) {
    _report(error, stack);
    return _dragOperationNone;
  } finally {
    wakeFlutter();
  }
}

void _left(Id view, Id selector, Id info) {
  _dragTypes = null;
  FileDrops.instance.leave();
  wakeFlutter();
}

bool _performed(Id view, Id selector, Id info) {
  _dragTypes = null;
  try {
    return FileDrops.instance.drop(_pointer(view, info), [
      for (final path in _pathsDragged(info)) localWebFile(path),
    ], viewId: _viewId(view));
  } catch (error, stack) {
    _report(error, stack);
    FileDrops.instance.leave();
    return false;
  } finally {
    wakeFlutter();
  }
}

int? _viewId(Id view) =>
    _viewIds.putIfAbsent(view.address, () => _viewIdOf(view));

/// The pointer in [view]'s coordinates, which are Flutter's: Flutter's view
/// is flipped, its origin at the top left, and measures in points, as
/// Flutter's logical pixels are on macOS.
Offset _pointer(Id view, Id info) {
  final point = convertPoint(
    view,
    sendPoint(info, 'draggingLocation'),
    nullptr,
  );
  return Offset(point.x, point.y);
}

List<String> _pathsDragged(Id info) => pathsOf(
  send2(
    send(info, 'draggingPasteboard'),
    'readObjectsForClasses:options:',
    nsArray([cls('NSURL')]),
    nullptr,
  ),
);

void _report(Object error, StackTrace stack) => FlutterError.reportError(
  FlutterErrorDetails(
    exception: error,
    stack: stack,
    library: 'admin_ui files',
    context: ErrorDescription('while files were dragged over the app'),
  ),
);
