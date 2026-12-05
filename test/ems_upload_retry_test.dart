import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/ems_upload.dart';

const _sentence = 'Không gửi được tệp. Kiểm tra mạng rồi thử lại.';
final _bytes = List<int>.filled(200 * 1024, 7);

Future<Map<String, dynamic>> _send({void Function(int, int)? onProgress}) =>
    EmsUpload.files(
      '/v1/tasks/T1/attachments',
      files: [(bytes: _bytes, filename: 'a.pdf')],
      onProgress: onProgress,
    );

http.StreamedResponse _ok(int status, Object body) => http.StreamedResponse(
  Stream.value(utf8.encode(jsonEncode(body))),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  final pauses = EmsUpload.retryPauses;
  setUp(() {
    AppSession.instance.emsToken = 'tok';
    EmsUpload.retryPauses = const [Duration.zero, Duration.zero];
  });
  tearDown(() {
    EmsUpload.retryPauses = pauses;
    CrmApiService.client = http.Client();
    AppSession.instance.emsToken = null;
  });

  test('a connection that fails before the body left is retried', () async {
    var tries = 0;
    final seen = <int>[];
    CrmApiService.client = MockClient.streaming((req, body) async {
      tries++;
      if (tries == 1) {
        await body.first; // part of the body left, then the link dropped
        throw http.ClientException('connection reset');
      }
      seen.add((await body.toBytes()).length);
      return _ok(201, {'ok': true});
    });
    final progress = <int>[];
    final r = await _send(onProgress: (s, _) => progress.add(s));
    expect(r['ok'], true);
    expect(tries, 2);
    expect(seen.single, greaterThan(_bytes.length), reason: 'same bytes');
    expect(progress.where((s) => s == 0).length, 2, reason: 'restarts at 0');
  });

  test('an HTTP answer is never retried (413)', () async {
    var tries = 0;
    CrmApiService.client = MockClient.streaming((req, body) async {
      tries++;
      await body.drain<void>();
      return _ok(413, {'error': 'file_too_large'});
    });
    await expectLater(
      _send(),
      throwsA(isA<EmsException>().having((e) => e.statusCode, 'status', 413)),
    );
    expect(tries, 1);
  });

  test(
    'three failed connections give the sentence after three tries',
    () async {
      var tries = 0;
      CrmApiService.client = MockClient.streaming((req, body) async {
        tries++;
        throw http.ClientException('down');
      });
      await expectLater(
        _send(),
        throwsA(isA<EmsException>().having((e) => e.message, 'm', _sentence)),
      );
      expect(tries, 3);
    },
  );

  test(
    'a failure after the whole body was handed over is not retried',
    () async {
      var tries = 0;
      CrmApiService.client = MockClient.streaming((req, body) async {
        tries++;
        await body.drain<void>();
        throw TimeoutException('no answer');
      });
      await expectLater(
        _send(),
        throwsA(isA<EmsException>().having((e) => e.message, 'm', _sentence)),
      );
      expect(tries, 1, reason: 'the server may already hold the file');
    },
  );
}
