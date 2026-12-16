import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';

import 'app_session.dart';
import 'crm_api_service.dart';
import 'image_shrink.dart';

/// Files to and from the CRM with the person's session: one file up as
/// multipart (the web's FormData call), one file down into the app's cache.
abstract final class EmsUpload {
  static Duration timeout = const Duration(seconds: 60);

  /// Pauses before the automatic retries of an upload whose connection failed
  /// (2 s, then 5 s). Tests set it to zero-length pauses.
  @visibleForTesting
  static List<Duration> retryPauses = const [
    Duration(seconds: 2),
    Duration(seconds: 5),
  ];

  /// How long one upload may take: [timeout] plus one second per 64 KB, so
  /// a 10 MB PDF on a 1 Mbit/s uplink (about 80 s) can finish instead of
  /// failing every time at 60 s (25 MB: about 7.5 minutes, with progress).
  static Duration uploadLimit(int bytes) =>
      timeout + Duration(seconds: bytes ~/ (64 * 1024));

  /// The server's per-file ceiling (CRM lib/tasks/uploads.js MAX_SIZE_BYTES).
  /// Checked before sending: on Android the server's early 413 arrives as a
  /// broken connection, so the person saw "Kiểm tra mạng" instead of "quá lớn".
  static const int maxFileBytes = 25 * 1024 * 1024;

  /// Content type from the file name (and first bytes); octet-stream if unknown.
  static String typeOf(String name, [List<int>? head]) =>
      lookupMimeType(name, headerBytes: head) ?? 'application/octet-stream';

  /// `POST path` with field `file` (+ [fields]), e.g.
  /// `/v1/tasks/:id/attachments` + `assignment_id`. Sends the real name and
  /// content type, so the server stores e.g. application/pdf.
  static Future<Map<String, dynamic>> file(
    String path, {
    required List<int> bytes,
    required String filename,
    String field = 'file',
    Map<String, String> fields = const {},
  }) => files(
    path,
    files: [(bytes: bytes, filename: filename)],
    field: field,
    fields: fields,
  );

  /// `POST path` with every file under the same [field] (+ [fields]), e.g. a
  /// duty report's `photos` and `note` in one request. No file is fine.
  /// [maxBytes]: the per-file ceiling when the server named one (a Nhóm
  /// table's `file_rules`). [onProgress]: bytes handed to the connection so
  /// far, of the whole request. [shrinkImages]: JPEG / PNG / WebP files are
  /// resized and re-compressed before sending (see [ImageShrink]).
  static Future<Map<String, dynamic>> files(
    String path, {
    required List<({List<int> bytes, String filename})> files,
    String field = 'file',
    Map<String, String> fields = const {},
    int maxBytes = maxFileBytes,
    void Function(int sent, int total)? onProgress,
    bool shrinkImages = true,
  }) async {
    // A phone photo is cut to a sensible size first ([ImageShrink]); a file
    // that is not a readable picture goes as it is.
    if (shrinkImages) {
      files = [
        for (final f in files)
          if (ImageShrink.applies(f.filename))
            await ImageShrink.shrink(f.bytes, f.filename)
          else
            f,
      ];
    }
    if (files.any((f) => f.bytes.length > maxBytes)) {
      throw EmsException(refusal('file_too_large', 413), statusCode: 413);
    }
    final t = AppSession.instance.emsToken;
    final total = files.fold(0, (n, f) => n + f.bytes.length);
    http.Response? res;
    for (var attempt = 0; res == null; attempt++) {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('${CrmApiService.baseUrl}$path'),
      );
      if (t != null && t.isNotEmpty) req.headers['Authorization'] = 'Bearer $t';
      req.fields.addAll(fields);
      for (final f in files) {
        final head = f.bytes.length > 32 ? f.bytes.sublist(0, 32) : f.bytes;
        req.files.add(
          http.MultipartFile.fromBytes(
            field,
            f.bytes,
            filename: f.filename,
            contentType: MediaType.parse(typeOf(f.filename, head)),
          ),
        );
      }
      final counted = _Counted(req, onProgress);
      try {
        res = await http.Response.fromStream(
          await CrmApiService.client.send(counted).timeout(uploadLimit(total)),
        );
      } catch (_) {
        // Retry only a connection that failed BEFORE the whole body was
        // handed over: after that the server may hold the file already, and
        // a second send would duplicate it (task attachments, table cells,
        // papers) or be refused as identical bytes (Nhóm shelf, 409).
        if (counted.wholeBodyHanded || attempt >= retryPauses.length) {
          throw EmsException('Không gửi được tệp. Kiểm tra mạng rồi thử lại.');
        }
        await Future<void>.delayed(retryPauses[attempt]);
      }
    }
    final body = _json(res.body);
    if (res.statusCode >= 400) throw _refused(res.statusCode, body, t);
    return body;
  }

  /// `GET path` with the session into `<cache>/vd_files/<key>/<name>` (the
  /// phone's viewer shows the plain file name as its title).
  ///
  /// [reuse]: a copy already saved under [key] is returned without asking
  /// again (thumbnails: a file id's bytes never change; sign-out deletes
  /// them all, [purgeSavedFiles]).
  static Future<File> download(
    String path, {
    required String filename,
    required String key,
    bool reuse = false,
  }) async {
    final saved = File('$filesRoot/$key/${_safeName(filename)}');
    if (reuse) {
      try {
        if (await saved.exists() && await saved.length() > 0) return saved;
      } catch (_) {}
    }
    final t = AppSession.instance.emsToken;
    http.Response res;
    try {
      // [timeout] for the answer, then for each pause between chunks, not
      // for the whole file: a 20 MB PDF on a slow link (minutes) can finish.
      final req = http.Request(
        'GET',
        Uri.parse('${CrmApiService.baseUrl}$path'),
      );
      if (t != null && t.isNotEmpty) req.headers['Authorization'] = 'Bearer $t';
      final streamed = await CrmApiService.client.send(req).timeout(timeout);
      res = http.Response.bytes(
        await http.ByteStream(streamed.stream.timeout(timeout)).toBytes(),
        streamed.statusCode,
        headers: streamed.headers,
      );
    } catch (_) {
      throw EmsException('Không tải được tệp. Kiểm tra mạng rồi thử lại.');
    }
    if (res.statusCode >= 400) {
      throw _refused(res.statusCode, _json(res.body), t);
    }
    await saved.parent.create(recursive: true);
    // Write aside, then rename: a kill mid-write never leaves a short file
    // that [reuse] would take for the whole thumbnail.
    final part = File('${saved.path}.part');
    await part.writeAsBytes(res.bodyBytes, flush: true);
    return part.rename(saved.path);
  }

  static String _safeName(String filename) =>
      filename.replaceAll(RegExp(r'[/\\:\0]'), '_');

  /// Where opened attachments are saved (one folder per attachment id).
  @visibleForTesting
  static String filesRoot = '${Directory.systemTemp.path}/vd_files';

  /// Deletes every saved attachment and the picker's temporary copies. Never
  /// throws and is not awaited by sign-out.
  static Future<void> purgeSavedFiles() async {
    try {
      final d = Directory(filesRoot);
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
    try {
      await FilePicker.clearTemporaryFiles();
    } catch (_) {}
  }

  static bool _purgeHooked = false;

  /// Registers [purgeSavedFiles] to run at sign-out (call once at startup).
  static void registerSignOutPurge() {
    if (_purgeHooked) return;
    _purgeHooked = true;
    AppSession.clearHooks.add(() => unawaited(purgeSavedFiles()));
  }

  /// A refused upload or download. The server's `requireAuth` answers 401
  /// with an English `error` and the Vietnamese `message`: the person reads
  /// the Vietnamese one, and an ended session signs out as every other
  /// request does ([CrmApiService.onUnauthorized]; it ignores a late 401 of
  /// an earlier login through [EmsException.requestToken]).
  static EmsException _refused(
    int status,
    Map<String, dynamic> body,
    String? token,
  ) {
    final message = body['message'];
    final said = message is String && _plainVietnamese(message)
        ? message
        : body['error'] ?? message;
    final e = EmsException(
      status == 401
          ? 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.'
          : refusal(said, status),
      statusCode: status,
      requestToken: token,
    );
    if (status == 401) CrmApiService.onUnauthorized?.call(e);
    return e;
  }

  static Map<String, dynamic> _json(String s) {
    try {
      return (jsonDecode(s) as Map).cast<String, dynamic>();
    } catch (_) {
      return const {};
    }
  }

  /// The server's refusal in plain words (codes from lib/tasks/uploads.js;
  /// its own Vietnamese messages pass through unchanged). Any other machine
  /// code (`stream_failed`, `forbidden`, …) or a 5xx is never shown as is.
  static String refusal(Object? error, int status) =>
      switch ('${error ?? ''}') {
        'file_too_large' => 'Tệp quá lớn (tối đa 25 MB mỗi tệp).',
        'unsupported_type' => 'Máy chủ không nhận loại tệp này.',
        'too_many_files' => 'Quá nhiều tệp cho việc này.',
        'file_missing' => 'Tệp không còn trên máy chủ.',
        final m when status < 500 && _plainVietnamese(m) => m,
        _ => 'Không gửi được tệp ($status).',
      };

  static bool _plainVietnamese(String m) =>
      RegExp(r'[À-ỹĐđ]').hasMatch(m) && !RegExp(r'[<>\r\n]').hasMatch(m);
}

/// A request that sends [inner]'s body in 64 KB slices and reports each one
/// (upload progress). The connection pauses the slices it cannot take yet,
/// so the count follows what has really left.
class _Counted extends http.BaseRequest {
  final http.MultipartRequest inner;
  final void Function(int sent, int total)? onProgress;

  /// True once the last slice has been handed to the connection.
  bool wholeBodyHanded = false;
  _Counted(this.inner, this.onProgress) : super(inner.method, inner.url);

  @override
  http.ByteStream finalize() {
    final total = inner.contentLength;
    final body = inner.finalize();
    headers.addAll(inner.headers);
    contentLength = total;
    super.finalize();
    return http.ByteStream(_slices(body, total));
  }

  Stream<List<int>> _slices(Stream<List<int>> body, int total) async* {
    const step = 64 * 1024;
    var sent = 0;
    onProgress?.call(0, total);
    await for (final chunk in body) {
      for (var i = 0; i < chunk.length; i += step) {
        final end = i + step < chunk.length ? i + step : chunk.length;
        if (sent + (end - i) >= total) wholeBodyHanded = true;
        yield chunk.sublist(i, end);
        sent += end - i;
        onProgress?.call(sent, total);
      }
    }
  }
}
