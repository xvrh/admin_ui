import 'dart:async';

/// The tests of this folder run in a browser, where the fonts `test/` loads
/// from disk cannot be read: they look at no text's size.
Future<void> testExecutable(FutureOr<void> Function() testMain) async =>
    testMain();
