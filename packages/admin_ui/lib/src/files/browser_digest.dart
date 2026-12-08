import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import 'file.dart';

/// Off the web, the bytes read and hashed here.
Future<Uint8List> digestOf(WebFile file) async =>
    Uint8List.fromList(crypto.sha256.convert(await file.readAsBytes()).bytes);
