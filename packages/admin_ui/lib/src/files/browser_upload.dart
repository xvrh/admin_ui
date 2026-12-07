import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'file.dart';
import 'upload.dart';

const _chunk = 64 * 1024;

/// Off the web, dart:io's client, the bytes written a chunk at a time.
Future<FileUploadResponse> uploadFromBrowser(
  WebFile file,
  Uri url, {
  required String method,
  required Map<String, String> headers,
  void Function(int sent, int total)? onProgress,
  Future<void>? cancelled,
}) {
  final done = Completer<FileUploadResponse>();
  final client = HttpClient();
  HttpClientRequest? request;
  var stopped = false;

  void fail(Object error, [StackTrace? stack]) {
    if (done.isCompleted) return;
    done.completeError(
      stopped
          ? const FileUploadCancelled()
          : error is FileUploadException
          ? error
          : FileUploadException('$error'),
      stack,
    );
  }

  cancelled?.then((_) {
    if (done.isCompleted) return;
    stopped = true;
    request?.abort(const FileUploadCancelled());
    client.close(force: true);
    fail(const FileUploadCancelled());
  });

  Future<void> send() async {
    final bytes = await file.readAsBytes();
    final opened = request = await client.openUrl(method, url);
    if (stopped) {
      opened.abort(const FileUploadCancelled());
      return;
    }
    headers.forEach(opened.headers.set);
    opened.contentLength = bytes.length;
    for (var start = 0; start < bytes.length; start += _chunk) {
      final end = start + _chunk < bytes.length ? start + _chunk : bytes.length;
      opened.add(Uint8List.sublistView(bytes, start, end));
      await opened.flush();
      if (stopped) return;
      onProgress?.call(end, bytes.length);
    }
    final response = await opened.close();
    final body = await utf8.decodeStream(response);
    if (stopped || done.isCompleted) return;
    onProgress?.call(bytes.length, bytes.length);
    final answered = <String, String>{};
    response.headers.forEach((name, values) {
      answered[name.toLowerCase()] = values.join(', ');
    });
    done.complete(
      FileUploadResponse(
        statusCode: response.statusCode,
        headers: answered,
        body: body,
      ),
    );
  }

  send().then((_) {}, onError: fail).whenComplete(() {
    if (!stopped) client.close();
  });
  return done.future;
}
