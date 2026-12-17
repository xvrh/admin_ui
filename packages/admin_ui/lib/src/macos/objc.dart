// The Objective-C runtime, reached from Dart through dart:ffi: AppKit's own
// classes, each message sent through objc_msgSend cast to the prototype of
// the method it calls. No method here returns a struct wider than two
// doubles, so plain objc_msgSend serves both arm64 and x86_64.

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// An Objective-C object, class or selector.
typedef Id = Pointer<Void>;

/// `NSPoint`.
final class CGPoint extends Struct {
  @Double()
  external double x;

  @Double()
  external double y;
}

final _process = DynamicLibrary.process();

/// Whether this is a Flutter macOS app running Dart on the main thread,
/// AppKit's, as Flutter does by default: the one place this code calls
/// AppKit. A test runs no AppKit, and no Flutter view.
final bool inFlutterMacApp = () {
  if (!Platform.isMacOS ||
      !_process.providesSymbol('objc_getClass') ||
      !_process.providesSymbol('pthread_main_np')) {
    return false;
  }
  final onMainThread = _process.lookupFunction<Int Function(), int Function()>(
    'pthread_main_np',
  );
  return onMainThread() == 1 &&
      cls('NSApplication') != nullptr &&
      cls('FlutterView') != nullptr;
}();

/// Has Flutter run what Dart has pending, such as what awaits a future
/// completed just now. It runs at the end of a task of Flutter's, and a call
/// from AppKit is in none: what it leaves pending would wait for the next
/// one, the pointer moving or a frame.
void wakeFlutter() => Timer.run(() {});

final _getClass = _process
    .lookupFunction<Id Function(Pointer<Utf8>), Id Function(Pointer<Utf8>)>(
      'objc_getClass',
    );
final _registerName = _process
    .lookupFunction<Id Function(Pointer<Utf8>), Id Function(Pointer<Utf8>)>(
      'sel_registerName',
    );
final _allocateClassPair = _process
    .lookupFunction<
      Id Function(Id, Pointer<Utf8>, Size),
      Id Function(Id, Pointer<Utf8>, int)
    >('objc_allocateClassPair');
final _registerClassPair = _process
    .lookupFunction<Void Function(Id), void Function(Id)>(
      'objc_registerClassPair',
    );
final _replaceMethod = _process
    .lookupFunction<
      Pointer<Void> Function(Id, Id, Pointer<Void>, Pointer<Utf8>),
      Pointer<Void> Function(Id, Id, Pointer<Void>, Pointer<Utf8>)
    >('class_replaceMethod');
final _objectGetClass = _process
    .lookupFunction<Id Function(Id), Id Function(Id)>('object_getClass');
final _objectSetClass = _process
    .lookupFunction<Id Function(Id, Id), Id Function(Id, Id)>(
      'object_setClass',
    );

final _msgSend = _process.lookup<Void>('objc_msgSend');

final _selectors = <String, Id>{};

/// The class [name]; null when no such class is loaded.
Id cls(String name) => using((a) => _getClass(name.toNativeUtf8(allocator: a)));

/// The selector [name].
Id sel(String name) => _selectors.putIfAbsent(
  name,
  () => using((a) => _registerName(name.toNativeUtf8(allocator: a))),
);

/// The class [object] is an instance of, as the runtime sees it.
Id classOf(Id object) => _objectGetClass(object);

/// Makes [object] an instance of [newClass], a subclass of its class.
void setClassOf(Id object, Id newClass) => _objectSetClass(object, newClass);

/// The class [name], a subclass of [superclass]: made and registered the
/// first time, found the next. Either way its [methods] (selector to
/// implementation and type encoding) are the ones given, so a hot restart,
/// which runs a new isolate in the same process, points an existing class at
/// its own callbacks.
Id defineClass(
  Id superclass,
  String name,
  Map<String, (Pointer<Void>, String)> methods,
) => using((a) {
  var defined = cls(name);
  final created = defined == nullptr;
  if (created) {
    defined = _allocateClassPair(
      superclass,
      name.toNativeUtf8(allocator: a),
      0,
    );
  }
  for (final MapEntry(key: selector, value: (imp, types)) in methods.entries) {
    _replaceMethod(
      defined,
      sel(selector),
      imp,
      types.toNativeUtf8(allocator: a),
    );
  }
  if (created) _registerClassPair(defined);
  return defined;
});

/// The type encoding of `BOOL`, a C `bool` on arm64 and a `signed char` on
/// x86_64.
final String boolEncoding = Abi.current() == Abi.macosX64 ? 'c' : 'B';

final _send0 = _msgSend
    .cast<NativeFunction<Id Function(Id, Id)>>()
    .asFunction<Id Function(Id, Id)>();
final _send1 = _msgSend
    .cast<NativeFunction<Id Function(Id, Id, Id)>>()
    .asFunction<Id Function(Id, Id, Id)>();
final _send2 = _msgSend
    .cast<NativeFunction<Id Function(Id, Id, Id, Id)>>()
    .asFunction<Id Function(Id, Id, Id, Id)>();
final _sendVoid0 = _msgSend
    .cast<NativeFunction<Void Function(Id, Id)>>()
    .asFunction<void Function(Id, Id)>();
final _sendVoid1 = _msgSend
    .cast<NativeFunction<Void Function(Id, Id, Id)>>()
    .asFunction<void Function(Id, Id, Id)>();
final _sendVoid2 = _msgSend
    .cast<NativeFunction<Void Function(Id, Id, Id, Id)>>()
    .asFunction<void Function(Id, Id, Id, Id)>();
final _sendInt = _msgSend
    .cast<NativeFunction<Int64 Function(Id, Id)>>()
    .asFunction<int Function(Id, Id)>();
final _sendBool = _msgSend
    .cast<NativeFunction<Bool Function(Id, Id)>>()
    .asFunction<bool Function(Id, Id)>();
final _sendBool1 = _msgSend
    .cast<NativeFunction<Bool Function(Id, Id, Id)>>()
    .asFunction<bool Function(Id, Id, Id)>();
final _sendBool2 = _msgSend
    .cast<NativeFunction<Bool Function(Id, Id, Id, Id)>>()
    .asFunction<bool Function(Id, Id, Id, Id)>();
final _sendSetBool = _msgSend
    .cast<NativeFunction<Void Function(Id, Id, Bool)>>()
    .asFunction<void Function(Id, Id, bool)>();
final _sendIndex = _msgSend
    .cast<NativeFunction<Id Function(Id, Id, Uint64)>>()
    .asFunction<Id Function(Id, Id, int)>();
final _sendUint2 = _msgSend
    .cast<NativeFunction<Id Function(Id, Id, Uint64, Id)>>()
    .asFunction<Id Function(Id, Id, int, Id)>();
final _sendBytes = _msgSend
    .cast<NativeFunction<Pointer<Uint8> Function(Id, Id)>>()
    .asFunction<Pointer<Uint8> Function(Id, Id)>();
final _sendPoint = _msgSend
    .cast<NativeFunction<CGPoint Function(Id, Id)>>()
    .asFunction<CGPoint Function(Id, Id)>();
final _sendConvertPoint = _msgSend
    .cast<NativeFunction<CGPoint Function(Id, Id, CGPoint, Id)>>()
    .asFunction<CGPoint Function(Id, Id, CGPoint, Id)>();
final _sendFileUrl = _msgSend
    .cast<NativeFunction<Id Function(Id, Id, Id, Bool)>>()
    .asFunction<Id Function(Id, Id, Id, bool)>();
final _sendUtf8 = _msgSend
    .cast<NativeFunction<Pointer<Utf8> Function(Id, Id)>>()
    .asFunction<Pointer<Utf8> Function(Id, Id)>();
final _sendWithUtf8 = _msgSend
    .cast<NativeFunction<Id Function(Id, Id, Pointer<Utf8>)>>()
    .asFunction<Id Function(Id, Id, Pointer<Utf8>)>();

/// `[object selector]`, answering an object.
Id send(Id object, String selector) => _send0(object, sel(selector));

/// `[object selector:a]`, answering an object.
Id send1(Id object, String selector, Id a) => _send1(object, sel(selector), a);

/// `[object selector:a with:b]`, answering an object.
Id send2(Id object, String selector, Id a, Id b) =>
    _send2(object, sel(selector), a, b);

/// `[object selector:a with:b]` for an `NSUInteger` [a], answering an
/// object.
Id sendUint2(Id object, String selector, int a, Id b) =>
    _sendUint2(object, sel(selector), a, b);

/// `[object selector]`, answering nothing.
void sendVoid(Id object, String selector) => _sendVoid0(object, sel(selector));

/// `[object selector:a]`, answering nothing.
void sendVoid1(Id object, String selector, Id a) =>
    _sendVoid1(object, sel(selector), a);

/// `[object selector:a with:b]`, answering nothing.
void sendVoid2(Id object, String selector, Id a, Id b) =>
    _sendVoid2(object, sel(selector), a, b);

/// `[object selector]`, answering an `NSInteger`.
int sendInt(Id object, String selector) => _sendInt(object, sel(selector));

/// `[object selector]`, answering a `BOOL`.
bool sendBool(Id object, String selector) => _sendBool(object, sel(selector));

/// `[object selector:a with:b]`, answering a `BOOL`.
bool sendBool2(Id object, String selector, Id a, Id b) =>
    _sendBool2(object, sel(selector), a, b);

/// `[object selector:value]` for a `BOOL` [value].
void sendSetBool(Id object, String selector, bool value) =>
    _sendSetBool(object, sel(selector), value);

/// `[object selector]`, answering a point.
CGPoint sendPoint(Id object, String selector) =>
    _sendPoint(object, sel(selector));

/// `[view convertPoint:point fromView:from]`; a null [from] is the window.
CGPoint convertPoint(Id view, CGPoint point, Id from) =>
    _sendConvertPoint(view, sel('convertPoint:fromView:'), point, from);

/// Whether [object] is an instance of [klass] or of a subclass of it.
bool isKindOf(Id object, Id klass) =>
    _sendBool1(object, sel('isKindOfClass:'), klass);

/// Whether [object] answers [selector].
bool respondsTo(Id object, String selector) =>
    _sendBool1(object, sel('respondsToSelector:'), sel(selector));

/// An `NSString` holding [value], autoreleased.
Id nsString(String value) => using(
  (a) => _sendWithUtf8(
    cls('NSString'),
    sel('stringWithUTF8String:'),
    value.toNativeUtf8(allocator: a),
  ),
);

/// The text of an `NSString`.
String dartString(Id string) =>
    _sendUtf8(string, sel('UTF8String')).toDartString();

/// The bytes of an `NSData`, copied.
Uint8List dartBytes(Id data) {
  final length = sendInt(data, 'length');
  if (length == 0) return Uint8List(0);
  return Uint8List.fromList(_sendBytes(data, sel('bytes')).asTypedList(length));
}

/// The items of an `NSArray`; none for nil.
List<Id> nsArrayItems(Id array) {
  if (array == nullptr) return const [];
  return [
    for (var i = 0; i < sendInt(array, 'count'); i++)
      _sendIndex(array, sel('objectAtIndex:'), i),
  ];
}

/// An `NSArray` of [items], autoreleased.
Id nsArray(List<Id> items) {
  final array = send(cls('NSMutableArray'), 'array');
  for (final item in items) {
    sendVoid1(array, 'addObject:', item);
  }
  return array;
}

/// A file `NSURL` for [path], autoreleased.
Id fileUrl(String path, {required bool isDirectory}) => _sendFileUrl(
  cls('NSURL'),
  sel('fileURLWithPath:isDirectory:'),
  nsString(path),
  isDirectory,
);

/// The paths of the file URLs among [urls], an `NSArray` of `NSURL`.
List<String> pathsOf(Id urls) => [
  for (final url in nsArrayItems(urls))
    if (sendBool(url, 'isFileURL'))
      if (send(url, 'filePathURL') case final path when path != nullptr)
        dartString(send(path, 'path')),
];

/// The Blocks runtime's `struct Block_literal`, for a block made here.
final class _Block extends Struct {
  external Pointer<Void> isa;

  @Int32()
  external int flags;

  @Int32()
  external int reserved;

  external Pointer<Void> invoke;

  external Pointer<_BlockDescriptor> descriptor;
}

final class _BlockDescriptor extends Struct {
  @Uint64()
  external int reserved;

  @Uint64()
  external int size;

  external Pointer<Utf8> signature;
}

const _blockIsGlobal = 1 << 28;
const _blockHasSignature = 1 << 30;

/// Blocks of `void (^)(NSInteger)`, as AppKit's completion handlers take,
/// each call reaching [onCall] with the block it came through.
///
/// A block is global, as one with no captures is: copying and releasing it
/// do nothing, so AppKit may hold on to it after calling it. A block called
/// is given back with [reuse], and handed out again.
class IntBlocks {
  /// Blocks whose calls reach [onCall].
  IntBlocks(void Function(Id block, int value) onCall)
    : _invoke = NativeCallable<Void Function(Id, Int64)>.isolateLocal(onCall);

  final NativeCallable<Void Function(Id, Int64)> _invoke;
  final _free = <Id>[];
  late final _descriptor = () {
    final descriptor = calloc<_BlockDescriptor>();
    descriptor.ref
      ..size = sizeOf<_Block>()
      ..signature = 'v16@?0q8'.toNativeUtf8();
    return descriptor;
  }();

  /// A block that is not waiting to be called.
  Id take() {
    if (_free.isNotEmpty) return _free.removeLast();
    final block = calloc<_Block>();
    block.ref
      ..isa = _process.lookup<Void>('_NSConcreteGlobalBlock')
      ..flags = _blockIsGlobal | _blockHasSignature
      ..invoke = _invoke.nativeFunction.cast()
      ..descriptor = _descriptor;
    return block.cast();
  }

  /// [block] was called, and may be handed out again.
  void reuse(Id block) => _free.add(block);
}
