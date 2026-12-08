import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'browser_file_web.dart';
import 'file.dart';
import 'upload.dart';

/// `XMLHttpRequest`, sending the browser's own file, its progress the
/// upload's.
Future<FileUploadResponse> uploadFromBrowser(
  WebFile file,
  Uri url, {
  required String method,
  required Map<String, String> headers,
  void Function(int sent, int total)? onProgress,
  Future<void>? cancelled,
}) async {
  final JSAny body = browserFileOf(file) ?? (await file.readAsBytes()).toJS;
  final total = file.size;
  final done = Completer<FileUploadResponse>();
  final xhr = web.XMLHttpRequest()..open(method, '$url');
  headers.forEach((name, value) => xhr.setRequestHeader(name, value));

  xhr.upload.onprogress = (web.ProgressEvent event) {
    if (done.isCompleted) return;
    onProgress?.call(
      event.loaded,
      event.lengthComputable ? event.total : total,
    );
  }.toJS;
  xhr.onload = (web.Event _) {
    if (done.isCompleted) return;
    onProgress?.call(total, total);
    done.complete(
      FileUploadResponse(
        statusCode: xhr.status,
        headers: _headers(xhr.getAllResponseHeaders()),
        body: xhr.responseText,
      ),
    );
  }.toJS;
  xhr.onerror = (web.Event _) {
    if (done.isCompleted) return;
    done.completeError(
      FileUploadException('The upload to ${url.origin} failed'),
    );
  }.toJS;

  cancelled?.then((_) {
    if (done.isCompleted) return;
    done.completeError(const FileUploadCancelled());
    xhr.abort();
  });
  xhr.send(body);
  return done.future;
}

Map<String, String> _headers(String raw) => {
  for (final line in raw.split('\r\n'))
    if (line.indexOf(':') case final colon when colon > 0)
      line.substring(0, colon).trim().toLowerCase(): line
          .substring(colon + 1)
          .trim(),
};
