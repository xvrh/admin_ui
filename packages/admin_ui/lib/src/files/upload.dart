import 'browser_upload.dart'
    if (dart.library.js_interop) 'browser_upload_web.dart';
import 'file.dart';

/// What the server answered an upload: its [statusCode], and the [headers]
/// and [body] that came with it.
class const FileUploadResponse({
  /// Its HTTP status.
  required final int statusCode,

  /// Its headers, names in lower case: on the web, those the server lets a
  /// page read.
  final Map<String, String> headers = const {},

  /// Its body, as text.
  final String body = '',
}) {
  /// Whether the status is a success, 2xx.
  bool get ok => statusCode >= 200 && statusCode < 300;
}

/// An upload stopped by its `cancelled` before the server answered.
class const FileUploadCancelled() implements Exception {
  @override
  String toString() => 'FileUploadCancelled';
}

/// An upload the network failed before the server answered, as [message]
/// describes it.
class const FileUploadException(
  /// What failed.
  final String message, {

  /// The status, when there was one.
  final int? statusCode,
}) implements Exception {
  @override
  String toString() => 'FileUploadException: $message';
}

/// Stands in for the network in a test: what [uploadFile] does while it is
/// set.
Future<FileUploadResponse> Function(
  WebFile file,
  Uri url, {
  required String method,
  required Map<String, String> headers,
  void Function(int sent, int total)? onProgress,
  Future<void>? cancelled,
})?
debugUploadFileOverride;

/// Sends [file]'s bytes as the body of a [method] request to [url], with
/// [headers], and answers what the server answered, whatever its status.
///
/// In a browser the browser sends the file itself, through
/// `XMLHttpRequest`, so its bytes never pass through the app: [onProgress]
/// reports the bytes sent so far, of [WebFile.size], as they leave, then the
/// whole once the server has answered. Off the web its bytes are read and
/// written in chunks.
///
/// When [cancelled] completes before the answer, the request is cut and
/// this throws [FileUploadCancelled]; when the network fails, a
/// [FileUploadException].
Future<FileUploadResponse> uploadFile(
  WebFile file,
  Uri url, {
  // Not user-facing: an HTTP method.
  String method = 'PUT',
  Map<String, String> headers = const {},
  void Function(int sent, int total)? onProgress,
  Future<void>? cancelled,
}) {
  final override = debugUploadFileOverride;
  if (override != null) {
    return override(
      file,
      url,
      method: method,
      headers: headers,
      onProgress: onProgress,
      cancelled: cancelled,
    );
  }
  return uploadFromBrowser(
    file,
    url,
    method: method,
    headers: headers,
    onProgress: onProgress,
    cancelled: cancelled,
  );
}
