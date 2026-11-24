import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/services/app_update_gate.dart';

void main() {
  late http.Client original;
  setUp(() => original = EmsApiService.client);
  tearDown(() => EmsApiService.client = original);

  for (final failure in [
    'offline',
    'timeout',
    '500',
    '401',
    'malformed',
    'shape',
  ]) {
    test('optional version lookup fails open for $failure', () async {
      EmsApiService.client = MockClient((_) async {
        switch (failure) {
          case 'offline':
            throw http.ClientException('test-offline');
          case 'timeout':
            throw TimeoutException('test-timeout');
          case '500':
            return http.Response('server_error', 500);
          case '401':
            return http.Response('unauthorized', 401);
          case 'shape':
            return http.Response('[]', 200);
          default:
            return http.Response('{broken', 200);
        }
      });
      expect(await AppUpdateGate.minimumVersion(), isNull);
    });
  }

  testWidgets('the start-up prefetch is the one request check uses', (t) async {
    var asked = 0;
    EmsApiService.client = MockClient((_) async {
      asked++;
      return http.Response('{"min_version":"6.0.4"}', 200);
    });
    PackageInfo.setMockInitialValues(
      appName: 'test',
      packageName: 'test',
      version: '6.0.10',
      buildNumber: '1',
      buildSignature: '',
    );
    AppUpdateGate.prefetch();
    bool? allowed;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            AppUpdateGate.check(ctx).then((v) => allowed = v);
            return const SizedBox();
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(allowed, isTrue);
    expect(asked, 1);
  });

  testWidgets('a hanging version lookup gives up after two seconds', (
    tester,
  ) async {
    EmsApiService.client = MockClient((_) => Completer<http.Response>().future);
    var finished = false;
    Map<String, dynamic>? result;
    final request = AppUpdateGate.minimumVersion().then((value) {
      finished = true;
      result = value;
    });
    await tester.pump();
    expect(finished, isFalse);
    await tester.pump(const Duration(seconds: 2));
    await request;
    expect(finished, isTrue);
    expect(result, isNull);
  });

  test('a build below the server minimum is outdated', () {
    expect(AppUpdateGate.isOutdated('1.1.44+86', '6.0.4'), isTrue);
    expect(AppUpdateGate.isOutdated('6.0.3+3', '6.0.4'), isTrue);
    expect(AppUpdateGate.isOutdated('6.0.4+4', '6.0.4'), isFalse);
    expect(AppUpdateGate.isOutdated('6.0.5', '6.0.4'), isFalse);
    expect(AppUpdateGate.isOutdated('6.1.0', '6.0.4'), isFalse);
  });

  test('garbage never locks a user out', () {
    expect(AppUpdateGate.isOutdated('', '6.0.4'), isFalse);
    expect(AppUpdateGate.isOutdated('6.0.4', ''), isFalse);
    expect(AppUpdateGate.isOutdated('x.y', '6.0.4'), isFalse);
  });

  test('same name, lower build is outdated when the server names a build', () {
    // 2026-10-26: 101 (tdat535) and 102 were both 6.0.8.
    expect(AppUpdateGate.isBuildOutdated('101', 103), isTrue);
    expect(AppUpdateGate.isBuildOutdated('101', '103'), isTrue);
    expect(AppUpdateGate.isBuildOutdated('103', 103), isFalse);
    expect(AppUpdateGate.isBuildOutdated('104', 103), isFalse);
  });

  test('a missing or odd build minimum never locks a user out', () {
    expect(AppUpdateGate.isBuildOutdated('101', null), isFalse);
    expect(AppUpdateGate.isBuildOutdated('101', ''), isFalse);
    expect(AppUpdateGate.isBuildOutdated('', 103), isFalse);
    expect(AppUpdateGate.isBuildOutdated('abc', 103), isFalse);
  });

  test(
    'the id0 placeholder or no link opens the download page, not a dead store page',
    () {
      const page = AppUpdateGate.downloadPage;
      expect(AppUpdateGate.storeLink('https://apps.apple.com/app/id0'), page);
      expect(AppUpdateGate.storeLink(null), page);
      expect(AppUpdateGate.storeLink('  '), page);
      expect(AppUpdateGate.storeLink('not a link'), page);
      expect(
        AppUpdateGate.storeLink('https://apps.apple.com/app/id1234567890'),
        'https://apps.apple.com/app/id1234567890',
      );
      expect(
        AppUpdateGate.storeLink('https://testflight.apple.com/join/abcDEF12'),
        'https://testflight.apple.com/join/abcDEF12',
      );
    },
  );
}
