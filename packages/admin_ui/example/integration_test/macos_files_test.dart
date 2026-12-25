// Files in a macOS app, through AppKit itself: a drag is handed to Flutter's
// view as AppKit hands one, and each panel is answered as a person would.
// `flutter test integration_test -d macos`, from packages/admin_ui/example.

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:admin_ui/admin_ui.dart';
// ignore: implementation_imports
import 'package:admin_ui/src/macos/objc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

final _msgSend = DynamicLibrary.process().lookup<Void>('objc_msgSend');
final _dragOperation = _msgSend
    .cast<NativeFunction<Uint64 Function(Id, Id, Id)>>()
    .asFunction<int Function(Id, Id, Id)>();
final _performDrag = _msgSend
    .cast<NativeFunction<Bool Function(Id, Id, Id)>>()
    .asFunction<bool Function(Id, Id, Id)>();
final _toWindow = _msgSend
    .cast<NativeFunction<CGPoint Function(Id, Id, CGPoint, Id)>>()
    .asFunction<CGPoint Function(Id, Id, CGPoint, Id)>();

final _performLater = _msgSend
    .cast<NativeFunction<Void Function(Id, Id, Id, Id, Double)>>()
    .asFunction<void Function(Id, Id, Id, Id, double)>();

/// `[object selector:argument]` from AppKit's run loop in a moment, as AppKit
/// itself calls the app: from outside Flutter's tasks, the test's among them.
void _fromAppKit(Id object, String selector, Id argument) => _performLater(
  object,
  sel('performSelector:withObject:afterDelay:'),
  sel(selector),
  argument,
  0.5,
);

Id get _app => send(cls('NSApplication'), 'sharedApplication');

/// The first window's Flutter view.
Id _flutterView() {
  Id? find(Id view) {
    if (isKindOf(view, cls('FlutterView'))) return view;
    for (final subview in nsArrayItems(send(view, 'subviews'))) {
      if (find(subview) case final found?) return found;
    }
    return null;
  }

  for (final window in nsArrayItems(send(_app, 'windows'))) {
    if (find(send(window, 'contentView')) case final view?) return view;
  }
  throw StateError('no Flutter view');
}

/// Where the drag reported by [_draggingInfo] is, and what it carries.
var _location = (x: 0.0, y: 0.0);
Id _pasteboard = nullptr;

/// An object answering AppKit's `NSDraggingInfo` as far as a destination
/// asks it: where the pointer is, in the window, and the pasteboard.
final Id _draggingInfo = send(
  send(
    defineClass(cls('NSObject'), 'AdminUiTestDraggingInfo', {
      'draggingLocation': (
        NativeCallable<CGPoint Function(Id, Id)>.isolateLocal((Id _, Id _) {
          return Struct.create<CGPoint>()
            ..x = _location.x
            ..y = _location.y;
        }).nativeFunction.cast(),
        '{CGPoint=dd}@:',
      ),
      'draggingPasteboard': (
        NativeCallable<Id Function(Id, Id)>.isolateLocal(
          (Id _, Id _) => _pasteboard,
        ).nativeFunction.cast(),
        '@@:',
      ),
    }),
    'alloc',
  ),
  'init',
);

/// Files at [paths] dragged to [at], in Flutter's coordinates.
Id _drag(List<String> paths, Offset at) {
  final view = _flutterView();
  final point = Struct.create<CGPoint>()
    ..x = at.dx
    ..y = at.dy;
  final inWindow = _toWindow(view, sel('convertPoint:toView:'), point, nullptr);
  _location = (x: inWindow.x, y: inWindow.y);
  _pasteboard = send(cls('NSPasteboard'), 'pasteboardWithUniqueName');
  sendInt(_pasteboard, 'clearContents');
  sendVoid1(
    _pasteboard,
    'writeObjects:',
    nsArray([for (final path in paths) fileUrl(path, isDirectory: false)]),
  );
  return _draggingInfo;
}

/// The panel the app's window shows as a sheet, once it shows one.
Future<Id> _sheet() async {
  for (var i = 0; i < 100; i++) {
    for (final window in nsArrayItems(send(_app, 'windows'))) {
      final sheet = send(window, 'attachedSheet');
      if (sheet != nullptr) return sheet;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  throw StateError('no sheet');
}

String _real(String path) => Directory(path).resolveSymbolicLinksSync();

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('files'));
  tearDown(() => temp.deleteSync(recursive: true));
  // A test that fails with its panel open would leave it to the next one,
  // whose own panel waits behind it.
  tearDown(() {
    for (final window in nsArrayItems(send(_app, 'windows'))) {
      final sheet = send(window, 'attachedSheet');
      if (sheet != nullptr) _close(sheet);
    }
  });

  testWidgets('a file dragged over the window reaches the region under the '
      'pointer, with its path', (tester) async {
    final over = <FileDrag>[];
    final dropped = <FileDrop>[];
    var left = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.square(
            dimension: 200,
            child: FileDropRegion(
              accepts: (drag) =>
                  drag.types.every((t) => t.startsWith('image/')),
              onOver: over.add,
              onLeave: () => left++,
              onDrop: dropped.add,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    expect(filesSupported, isTrue);
    final view = _flutterView();
    final types = nsArrayItems(send(view, 'registeredDraggedTypes'));
    expect([for (final t in types) dartString(t)], ['public.file-url']);

    final image = File('${temp.path}/photo.png')..writeAsBytesSync([1, 2, 3]);
    final text = File('${temp.path}/notes.txt')..writeAsStringSync('hello');

    const copy = 1, none = 0;
    int entered(Id info) => _dragOperation(view, sel('draggingEntered:'), info);
    int moved(Id info) => _dragOperation(view, sel('draggingUpdated:'), info);
    void exited(Id info) => sendVoid1(view, 'draggingExited:', info);

    var info = _drag([image.path], const Offset(50, 60));
    expect(entered(info), copy);
    expect(over.single.types, ['image/png']);
    expect(over.single.position, const Offset(50, 60));
    info = _drag([image.path], const Offset(250, 60));
    expect(moved(info), none, reason: 'outside the region');
    expect(left, 1);
    exited(info);

    info = _drag([text.path], const Offset(50, 60));
    expect(entered(info), none, reason: 'not an image');
    exited(info);
    expect(over, hasLength(1));

    info = _drag([image.path], const Offset(10, 20));
    expect(entered(info), copy);
    expect(_performDrag(view, sel('performDragOperation:'), info), isTrue);
    final file = dropped.single.files.single;
    expect(dropped.single.position, const Offset(10, 20));
    expect((file.name, file.type, file.size), ('photo.png', 'image/png', 3));
    expect(_real(file.path!), _real(image.path));
    expect(await file.readAsBytes(), [1, 2, 3]);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    expect(nsArrayItems(send(view, 'registeredDraggedTypes')), isEmpty);
  });

  // A sandboxed app's panel runs in a process of the system's, which takes
  // no ok: sent from the app; the window ends the sheet instead, as when the
  // person closes it, and a choice is left to the person.
  testWidgets('a panel slides down as a sheet, with what was asked, and '
      'answers once closed', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));

    final files = pickFiles(multiple: true, accept: ['image/*']);
    var sheet = await _sheet();
    expect(sendBool(sheet, 'allowsMultipleSelection'), isTrue);
    expect(sendBool(sheet, 'canChooseDirectories'), isFalse);
    final types = nsArrayItems(send(sheet, 'allowedContentTypes'));
    expect(
      [for (final t in types) dartString(send(t, 'identifier'))],
      ['public.image'],
    );
    _close(sheet);
    expect(await files, isEmpty);

    // Not `temp`, which is in the app's container: a sandboxed app's panel
    // reads a path in there as the same one in the person's home and, when
    // that one is missing, falls back to the folder it last showed, a moment
    // after it opens. Two folders, since the last one may be either.
    for (final asked in ['/Applications', '/Library']) {
      final folder = pickFolder(initialDirectory: asked);
      sheet = await _sheet();
      expect(sendBool(sheet, 'canChooseDirectories'), isTrue);
      expect(dartString(send(send(sheet, 'directoryURL'), 'path')), asked);
      _close(sheet);
      expect(await folder, isNull);
    }

    final saved = saveFile('list.txt', Uint8List.fromList([104, 105]));
    sheet = await _sheet();
    expect(dartString(send(sheet, 'nameFieldStringValue')), 'list.txt');
    _close(sheet);
    await saved;
    expect(temp.listSync(), isEmpty);
  });

  // An answer left to Flutter's next task waits past the timeout: nothing
  // moves meanwhile, and the binding is kept from asking for frame upon
  // frame, each of them a task.
  testWidgets('what follows a panel closed or a file dropped runs at once, '
      'without waiting for an event', (tester) async {
    final dropped = Completer<String>();
    await tester.pumpWidget(
      MaterialApp(
        home: FileDropRegion(
          onDrop: (drop) async {
            final name = await Future.value(drop.files.single.name);
            dropped.complete(name);
          },
          child: const SizedBox.expand(),
        ),
      ),
    );
    final framePolicy = binding.framePolicy;
    addTearDown(() => binding.framePolicy = framePolicy);
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.benchmark;
    const soon = Duration(seconds: 3);

    final folder = pickFolder();
    final sheet = await _sheet();
    _fromAppKit(send(sheet, 'sheetParent'), 'endSheet:', sheet);
    expect(await folder.timeout(soon), isNull);

    final info = _drag(['${temp.path}/photo.png'], const Offset(50, 60));
    _fromAppKit(_flutterView(), 'performDragOperation:', info);
    expect(await dropped.future.timeout(soon), 'photo.png');
  });
}

/// Ends [sheet] as closing it does.
void _close(Id sheet) {
  const cancel = 0;
  _endSheet(
    send(sheet, 'sheetParent'),
    sel('endSheet:returnCode:'),
    sheet,
    cancel,
  );
}

final _endSheet = _msgSend
    .cast<NativeFunction<Void Function(Id, Id, Id, Int64)>>()
    .asFunction<void Function(Id, Id, Id, int)>();
