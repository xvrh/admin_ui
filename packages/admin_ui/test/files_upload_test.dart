import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:admin_ui/files.dart';
import 'package:flutter_test/flutter_test.dart';

String _hex(List<int> bytes) =>
    [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();

Uint8List _pattern(int length) =>
    Uint8List.fromList([for (var i = 0; i < length; i++) (i * 31 + 7) & 0xff]);

class _Received {
  _Received(this.request);

  final HttpRequest request;
  final body = BytesBuilder(copy: false);
  final done = Completer<void>();
  Object? error;
}

/// A server on localhost that keeps what each request brought.
class _Server {
  _Server._(this._server) {
    _server.listen((request) async {
      final received = _Received(request);
      requests.add(received);
      _arrived.add(received);
      try {
        await for (final chunk in request) {
          received.body.add(chunk);
        }
        await answer(request);
      } catch (error) {
        received.error = error;
      } finally {
        received.done.complete();
      }
    });
  }

  static Future<_Server> start() async =>
      _Server._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final requests = <_Received>[];
  final _arrived = StreamController<_Received>.broadcast();

  Future<void> Function(HttpRequest request) answer = (request) async {
    request.response.statusCode = HttpStatus.ok;
    await request.response.close();
  };

  Uri get url => Uri.parse('http://localhost:${_server.port}/objects/a');

  Future<_Received> get next => _arrived.stream.first;

  Future<void> close() async {
    await _server.close(force: true);
    await _arrived.close();
  }
}

void main() {
  HttpOverrides? overrides;

  setUpAll(() {
    overrides = HttpOverrides.current;
    HttpOverrides.global = null;
  });

  tearDownAll(() => HttpOverrides.global = overrides);

  group('WebFile.sha256', () {
    test('is the digest of its bytes', () async {
      final abc = WebFile.fromBytes('a.txt', utf8.encode('abc'));
      expect(
        _hex(await abc.sha256()),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      final empty = WebFile.fromBytes('empty', Uint8List(0));
      expect(
        _hex(await empty.sha256()),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
    });

    test('reads a file it is handed unread', () async {
      var reads = 0;
      final file = WebFile(
        name: 'b.bin',
        type: '',
        size: 3,
        read: () async {
          reads++;
          return utf8.encode('abc');
        },
      );
      expect((await file.sha256()).length, 32);
      expect(reads, 1);
    });
  });

  group('uploadFile', () {
    late _Server server;

    setUp(() async => server = await _Server.start());
    tearDown(() => server.close());

    test('sends the bytes whole, with the method and headers', () async {
      final bytes = _pattern(300 * 1024 + 17);
      server.answer = (request) async {
        request.response
          ..statusCode = HttpStatus.created
          ..headers.set('ETag', '"abc"')
          ..write('stored');
        await request.response.close();
      };
      final progress = <(int, int)>[];

      final response = await uploadFile(
        WebFile.fromBytes('page.png', bytes, type: 'image/png'),
        server.url,
        headers: {
          'content-type': 'image/png',
          'x-amz-checksum-sha256': 'digest',
        },
        onProgress: (sent, total) => progress.add((sent, total)),
      );

      final received = server.requests.single;
      await received.done.future;
      expect(received.request.method, 'PUT');
      expect(received.request.uri.path, '/objects/a');
      expect(received.request.headers.contentType?.mimeType, 'image/png');
      expect(received.request.headers.value('x-amz-checksum-sha256'), 'digest');
      expect(received.request.contentLength, bytes.length);
      expect(received.body.takeBytes(), bytes);

      expect(response.statusCode, 201);
      expect(response.ok, isTrue);
      expect(response.headers['etag'], '"abc"');
      expect(response.body, 'stored');

      expect(progress.last, (bytes.length, bytes.length));
      expect(progress.map((p) => p.$2).toSet(), {bytes.length});
      final sent = [for (final p in progress) p.$1];
      expect(sent, orderedEquals([...sent]..sort()));
      expect(sent.length, greaterThan(2));
    });

    test('takes another method', () async {
      await uploadFile(
        WebFile.fromBytes('a.txt', utf8.encode('hello')),
        server.url,
        method: 'POST',
      );
      final received = server.requests.single;
      await received.done.future;
      expect(received.request.method, 'POST');
      expect(utf8.decode(received.body.takeBytes()), 'hello');
    });

    test('answers a refusal without throwing', () async {
      server.answer = (request) async {
        request.response
          ..statusCode = HttpStatus.forbidden
          ..write('<Error><Code>SignatureDoesNotMatch</Code></Error>');
        await request.response.close();
      };
      final response = await uploadFile(
        WebFile.fromBytes('a.txt', utf8.encode('hello')),
        server.url,
      );
      expect(response.statusCode, 403);
      expect(response.ok, isFalse);
      expect(response.body, contains('SignatureDoesNotMatch'));
    });

    test('sends an empty file', () async {
      final progress = <(int, int)>[];
      final response = await uploadFile(
        WebFile.fromBytes('empty', Uint8List(0)),
        server.url,
        onProgress: (sent, total) => progress.add((sent, total)),
      );
      expect(response.ok, isTrue);
      expect(server.requests.single.request.contentLength, 0);
      expect(progress, [(0, 0)]);
    });

    test('cancelled, cuts the request and throws', () async {
      final bytes = _pattern(32 * 1024 * 1024);
      final cancel = Completer<void>();
      final arrived = server.next;

      final upload = uploadFile(
        WebFile.fromBytes('big.bin', bytes),
        server.url,
        onProgress: (sent, total) {
          if (!cancel.isCompleted) cancel.complete();
        },
        cancelled: cancel.future,
      );

      await expectLater(upload, throwsA(isA<FileUploadCancelled>()));
      final received = await arrived;
      await received.done.future.timeout(const Duration(seconds: 5));
      expect(received.body.length, lessThan(bytes.length));
      expect(received.error, isNotNull);
    });

    test('cancelled before it starts, sends nothing', () async {
      await expectLater(
        uploadFile(
          WebFile.fromBytes('a.txt', utf8.encode('hello')),
          server.url,
          cancelled: Future.value(),
        ),
        throwsA(isA<FileUploadCancelled>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      for (final received in server.requests) {
        await received.done.future;
        expect(received.body.length, 0);
      }
    });

    test('a cancel after the answer changes nothing', () async {
      final cancel = Completer<void>();
      final response = await uploadFile(
        WebFile.fromBytes('a.txt', utf8.encode('hello')),
        server.url,
        cancelled: cancel.future,
      );
      cancel.complete();
      await Future<void>.delayed(Duration.zero);
      expect(response.ok, isTrue);
    });

    test('throws when the network fails', () async {
      final closed = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final url = Uri.parse('http://localhost:${closed.port}/a');
      await closed.close(force: true);
      await expectLater(
        uploadFile(WebFile.fromBytes('a.txt', utf8.encode('hello')), url),
        throwsA(isA<FileUploadException>()),
      );
    });
  });

  group('debugUploadFileOverride', () {
    tearDown(() => debugUploadFileOverride = null);

    test('stands in for the network', () async {
      final calls = <String>[];
      debugUploadFileOverride =
          (
            file,
            url, {
            required method,
            required headers,
            onProgress,
            cancelled,
          }) async {
            calls.add('$method ${file.name} $url ${headers['x-a']}');
            onProgress?.call(file.size, file.size);
            return const FileUploadResponse(statusCode: 204);
          };
      final progress = <(int, int)>[];

      final response = await uploadFile(
        WebFile.fromBytes('a.txt', utf8.encode('hello')),
        Uri.parse('https://storage.example.com/a'),
        headers: {'x-a': '1'},
        onProgress: (sent, total) => progress.add((sent, total)),
      );

      expect(calls, ['PUT a.txt https://storage.example.com/a 1']);
      expect(progress, [(5, 5)]);
      expect(response.ok, isTrue);
      expect(response.headers, isEmpty);
      expect(response.body, '');
    });
  });
}
