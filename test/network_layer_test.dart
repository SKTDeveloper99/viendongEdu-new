import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/offline_snapshot.dart';

http.Response _json(Object body, {int status = 200, Map<String, String>? h}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json', ...?h},
    );

void main() {
  late http.Client original;
  late Duration Function(int) originalDelay;
  late Future<void> Function() originalProbe;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    original = CrmApiService.client;
    originalDelay = CrmApiService.retryDelay;
    originalProbe = CrmApiService.probe;
    CrmApiService.retryDelay = (_) => Duration.zero;
    CrmApiService.resetConnectionState();
    final s = AppSession.instance;
    s.emsToken = 'test-token';
    s.role = CrmRole.student;
    s.mssv = 'TEST260001';
  });

  tearDown(() {
    CrmApiService.client = original;
    CrmApiService.retryDelay = originalDelay;
    CrmApiService.probe = originalProbe;
    CrmApiService.onUnauthorized = null;
    AppSession.instance.emsToken = null;
  });

  for (final method in ['GET', 'POST', 'PATCH', 'DELETE']) {
    for (final failure in ['offline', 'timeout', '500', '401', 'json']) {
      test('$method $failure is Vietnamese and can be retried', () async {
        var calls = 0;
        CrmApiService.client = MockClient((_) async {
          calls++;
          if (calls > 1) return _json({'ok': true});
          switch (failure) {
            case 'offline':
              throw http.ClientException('fictional network failure');
            case 'timeout':
              throw TimeoutException('fictional timeout');
            case '500':
              return _json({
                'error': 'internal_error',
                'message': 'SQL failure',
              }, status: 500);
            case '401':
              return http.Response('<html>Unauthorized</html>', 401);
            default:
              return http.Response('{broken', 200);
          }
        });
        await expectLater(
          CrmApiService.sendMap(method, '/test'),
          throwsA(
            isA<EmsException>().having(
              (e) => e.message,
              'Vietnamese message',
              matches(RegExp(r'[À-ỹĐđ]')),
            ),
          ),
        );
        expect(calls, 1); // No implicit write retry.
        expect(await CrmApiService.sendMap(method, '/test'), {'ok': true});
        expect(calls, 2);
      });
    }
  }

  testWidgets('a client that never completes is bounded by read timeout', (
    tester,
  ) async {
    CrmApiService.client = MockClient((_) => Completer<http.Response>().future);
    Object? error;
    final read = CrmApiService.send('GET', '/test').catchError((Object e) {
      error = e;
      return null;
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    await read;
    expect(error, isA<EmsException>());
  });

  for (final method in ['POST', 'PATCH', 'DELETE']) {
    testWidgets('$method stops waiting after fifteen seconds', (tester) async {
      CrmApiService.client = MockClient(
        (_) => Completer<http.Response>().future,
      );
      Object? error;
      final request = CrmApiService.send(method, '/test').catchError((
        Object e,
      ) {
        error = e;
        return null;
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      await request;
      expect(error, isA<EmsException>());
    });
  }

  testWidgets('a hanging connection probe stops before any write is sent', (
    tester,
  ) async {
    final methods = <String>[];
    CrmApiService.probe = CrmApiService.defaultProbe;
    CrmApiService.client = MockClient((req) {
      methods.add(req.method);
      return Completer<http.Response>().future;
    });
    Object? error;
    final request = CrmApiService.send('POST', '/test').catchError((Object e) {
      error = e;
      return null;
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await request;
    expect(methods, ['GET']);
    expect(
      error,
      isA<EmsException>().having((e) => e.code, 'code', 'network_unsure'),
    );
  });

  test('sendMap rejects a JSON array with a Vietnamese error', () async {
    CrmApiService.client = MockClient((_) async => _json([]));
    await expectLater(
      CrmApiService.sendMap('GET', '/test'),
      throwsA(isA<EmsException>()),
    );
  });

  test('machine-only validation codes use Vietnamese fallback', () async {
    CrmApiService.client = MockClient(
      (_) async => _json({'error': 'bad_request'}, status: 400),
    );
    await expectLater(
      CrmApiService.send('GET', '/test'),
      throwsA(
        isA<EmsException>().having(
          (e) => e.message,
          'message',
          'Không thực hiện được yêu cầu. Vui lòng thử lại.',
        ),
      ),
    );
  });

  test('only authenticated 401s notify the shell', () async {
    final errors = <EmsException>[];
    CrmApiService.onUnauthorized = errors.add;
    CrmApiService.client = MockClient(
      (_) async => http.Response('invalid', 401),
    );
    for (final auth in [false, true]) {
      await expectLater(
        CrmApiService.send('GET', '/test', auth: auth),
        throwsA(isA<EmsException>()),
      );
    }
    expect(errors, hasLength(1));
    expect(errors.single.requestToken, 'test-token');
  });

  test('two parallel identical GETs make one request', () async {
    var calls = 0;
    CrmApiService.client = MockClient((_) async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return _json({'ok': true});
    });
    final r = await Future.wait([
      CrmApiService.send('GET', '/x'),
      CrmApiService.send('GET', '/x'),
    ]);
    expect(calls, 1);
    expect(r[0], r[1]);
  });

  test('requests carry X-Request-Id', () async {
    late http.BaseRequest seen;
    CrmApiService.client = MockClient((req) async {
      seen = req;
      return _json({});
    });
    await CrmApiService.send('GET', '/x');
    expect(seen.headers['X-Request-Id'], matches(RegExp(r'^[0-9a-f]{32}$')));
  });

  test('GET is retried once on 503', () async {
    var calls = 0;
    CrmApiService.client = MockClient((_) async {
      calls++;
      return calls == 1
          ? _json({'code': 'server_busy'}, status: 503, h: {'retry-after': '0'})
          : _json({'ok': 1});
    });
    expect(await CrmApiService.send('GET', '/x'), {'ok': 1});
    expect(calls, 2);
  });

  test('persistent 503 gives the busy message after one retry', () async {
    var calls = 0;
    CrmApiService.client = MockClient((_) async {
      calls++;
      return _json({'code': 'server_busy'}, status: 503);
    });
    await expectLater(
      CrmApiService.send('GET', '/x'),
      throwsA(
        isA<EmsException>().having(
          (e) => e.message,
          'message',
          'Máy chủ đang bận, vui lòng thử lại sau giây lát.',
        ),
      ),
    );
    expect(calls, 2);
  });

  test('POST is never retried', () async {
    var calls = 0;
    CrmApiService.client = MockClient((_) async {
      calls++;
      return _json({'code': 'server_busy'}, status: 503);
    });
    await expectLater(
      CrmApiService.send('POST', '/x', body: {'a': 1}),
      throwsA(isA<EmsException>()),
    );
    expect(calls, 1);
  });

  test('an untagged response is still available offline', () async {
    CrmApiService.client = MockClient((_) async => _json({'v': 4}));
    await CrmApiService.sendCached('/test');
    CrmApiService.client = MockClient(
      (_) async => throw TimeoutException('test'),
    );
    final result = await CrmApiService.sendCached('/test');
    expect(result.data, {'v': 4});
    expect(result.fresh, isFalse);
  });

  for (final status in [401, 403]) {
    test('$status invalidates the cached body instead of using it', () async {
      CrmApiService.client = MockClient((_) async => _json({'v': 4}));
      await CrmApiService.sendCached('/test');
      CrmApiService.client = MockClient((_) async => _json({}, status: status));
      await expectLater(
        CrmApiService.sendCached('/test'),
        throwsA(
          isA<EmsException>().having((e) => e.statusCode, 'status', status),
        ),
      );
      CrmApiService.client = MockClient(
        (_) async => throw http.ClientException('offline'),
      );
      await expectLater(
        CrmApiService.sendCached('/test'),
        throwsA(isA<EmsException>()),
      );
    });
  }

  test('invalid typed JSON cannot overwrite the last good snapshot', () async {
    void validate(dynamic data) {
      (data['items'] as List).cast<Map<String, dynamic>>().toList();
    }

    CrmApiService.client = MockClient(
      (_) async => _json({
        'items': [
          {'id': 'TEST26'},
        ],
      }),
    );
    await CrmApiService.sendCached('/test', validate: validate);
    CrmApiService.client = MockClient((_) async => _json({'items': 'broken'}));
    final result = await CrmApiService.sendCached('/test', validate: validate);
    expect(result.data, {
      'items': [
        {'id': 'TEST26'},
      ],
    });
    expect(result.fresh, isFalse);
  });

  test('corrupt stored data does not prevent a fresh request', () async {
    await OfflineSnapshot.save('http_cache:/api/test?', {
      'body': {'items': 'broken'},
    });
    CrmApiService.client = MockClient((_) async => _json({'items': []}));
    var painted = false;
    final result = await CrmApiService.sendCached(
      '/test',
      validate: (data) {
        data['items'] as List;
      },
      onStored: (_, _) => painted = true,
    );
    expect(painted, isFalse);
    expect(result.fresh, isTrue);
  });

  test('an old request cannot populate another account cache', () async {
    final response = Completer<http.Response>();
    CrmApiService.client = MockClient((_) => response.future);
    final read = CrmApiService.sendCached('/test');
    // Let the account-scoped disk read finish and the fake request start.
    await Future<void>.delayed(Duration.zero);
    AppSession.instance
      ..emsToken = 'test-new-session'
      ..mssv = 'TEST260002';
    response.complete(_json({'items': []}));
    await expectLater(
      read,
      throwsA(isA<EmsException>().having((e) => e.statusCode, 'status', 403)),
    );
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith('offline_v1_')), isEmpty);
  });

  test('304 returns the stored body as fresh', () async {
    var calls = 0;
    String? inm;
    CrmApiService.client = MockClient((req) async {
      calls++;
      if (calls == 1) return _json({'v': 1}, h: {'etag': '"abc"'});
      inm = req.headers['If-None-Match'];
      return http.Response('', 304);
    });
    await CrmApiService.sendCached('/student/me/schedule');
    final r = await CrmApiService.sendCached('/student/me/schedule');
    expect(inm, '"abc"');
    expect(r.data, {'v': 1});
    expect(r.fresh, isTrue);
  });

  test('failed refresh returns stored data with fresh=false', () async {
    var calls = 0;
    CrmApiService.client = MockClient((_) async {
      calls++;
      if (calls == 1) return _json({'v': 2}, h: {'etag': '"e"'});
      throw http.ClientException('offline');
    });
    await CrmApiService.sendCached('/teacher/me/classes');
    final r = await CrmApiService.sendCached('/teacher/me/classes');
    expect(r.data, {'v': 2});
    expect(r.fresh, isFalse);
  });

  test('failed refresh with nothing stored throws', () async {
    CrmApiService.client = MockClient((_) async => throw Exception('x'));
    await expectLater(
      CrmApiService.sendCached('/teacher/me/overview'),
      throwsA(isA<EmsException>()),
    );
  });

  test('logout clears the cache', () async {
    var calls = 0;
    CrmApiService.client = MockClient((_) async {
      calls++;
      if (calls == 1) return _json({'v': 3}, h: {'etag': '"z"'});
      throw http.ClientException('offline');
    });
    await CrmApiService.sendCached('/student/me/schedule');
    // AppSession.clear() runs this first; the rest needs Firebase.
    await OfflineSnapshot.clearCurrentAccount();
    AppSession.instance.emsToken = 'test-token';
    AppSession.instance.role = CrmRole.student;
    AppSession.instance.mssv = 'TEST260001';
    await expectLater(
      CrmApiService.sendCached('/student/me/schedule'),
      throwsA(isA<EmsException>()),
    );
  });

  test('tuition path is never written to the cache', () async {
    CrmApiService.client = MockClient(
      (_) async => _json({'owed': 0}, h: {'etag': '"t"'}),
    );
    await CrmApiService.send('GET', '/student/me/tuition');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith('offline_v1_')), isEmpty);
  });

  group('unsure network never sends a write', () {
    setUp(() => CrmApiService.probe = CrmApiService.defaultProbe);
    test(
      'write after a network failure: probe fails -> nothing sent',
      () async {
        final sent = <String>[];
        CrmApiService.client = MockClient((req) async {
          sent.add('${req.method} ${req.url.path}');
          throw http.ClientException('offline');
        });
        await expectLater(
          CrmApiService.send('POST', '/attendance/marks', body: {'x': 1}),
          throwsA(
            isA<EmsException>().having((e) => e.code, 'code', 'network_unsure'),
          ),
        );
        expect(sent.where((s) => s.startsWith('POST')), isEmpty);
      },
    );

    test(
      'recent good contact: write goes straight through, no probe',
      () async {
        final sent = <String>[];
        CrmApiService.client = MockClient((req) async {
          sent.add('${req.method} ${req.url.path}');
          return _json({'ok': true});
        });
        await CrmApiService.send('GET', '/student/me');
        await CrmApiService.send('POST', '/attendance/marks', body: {'x': 1});
        expect(sent.where((s) => s.endsWith('/app/min-version')), isEmpty);
        expect(sent.last, 'POST /api/attendance/marks');
      },
    );

    test(
      'no recent contact: reachable probe (any status) lets write through',
      () async {
        final sent = <String>[];
        CrmApiService.client = MockClient((req) async {
          sent.add('${req.method} ${req.url.path}');
          if (req.url.path.endsWith('/app/min-version')) {
            return _json({'error': 'x'}, status: 404);
          }
          return _json({'ok': true});
        });
        await CrmApiService.send('POST', '/attendance/marks', body: {'x': 1});
        expect(sent, [
          'GET /api/app/min-version',
          'POST /api/attendance/marks',
        ]);
      },
    );

    test('login is never blocked by the gate', () async {
      CrmApiService.client = MockClient((req) async {
        if (req.url.path.endsWith('/app/min-version')) {
          throw http.ClientException('offline');
        }
        return _json({
          'token': 't',
          'student': {'mssv': 'TEST260001'},
        });
      });
      await CrmApiService.send(
        'POST',
        '/auth/student/login',
        body: {'mssv': 'TEST260001', 'password': 'x'},
        auth: false,
      );
    });
  });
}
