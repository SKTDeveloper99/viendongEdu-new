import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings_loader.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';

http.Response _json(Object o, [int code = 200]) => http.Response(
  jsonEncode(o),
  code,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSettings.apply(AppSettings.defaults);
    AppSession.instance.emsToken = 'tok';
    AppSession.instance.userId = 'u1';
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance.emsToken = null;
    AppSession.instance.userId = null;
    AppSettings.apply(AppSettings.defaults);
  });

  test('parse tolerates junk, missing keys and wrong types', () {
    for (final raw in [null, 5, 'x', [], <String, dynamic>{}]) {
      final s = AppSettings.parse(raw);
      expect(s.motion, 'full');
      expect(s.loader, 'crest');
      expect(s.features, isEmpty);
      expect(s.studentTiles, isNull);
      expect(s.gate, isNull);
    }
    final s = AppSettings.parse({
      'motion': 7,
      'loader': 'weird',
      'features': {'a': 'yes', 'b': false},
      'student_home': {'tiles': 'no'},
      'gate': {'id': ''},
    });
    expect(s.motion, 'full');
    expect(s.loader, 'crest');
    expect(s.features, {'b': false});
    expect(s.feature('zzz'), isTrue);
    expect(s.studentTiles, isNull);
    expect(s.gate, isNull);
  });

  test('refresh applies the answer and caches it per account', () async {
    CrmApiService.client = MockClient(
      (_) async => _json({
        'motion': 'calm',
        'gate': {'id': 'g1'},
      }),
    );
    await AppSettingsLoader.refresh();
    expect(AppSettings.current.motion, 'calm');
    expect(AppSettings.current.gate!['id'], 'g1');

    AppSettings.apply(AppSettings.defaults);
    await AppSettingsLoader.applyCached();
    expect(AppSettings.current.motion, 'calm');

    AppSession.instance.userId = 'u2';
    AppSettings.apply(AppSettings.defaults);
    await AppSettingsLoader.applyCached();
    expect(AppSettings.current.motion, 'full');
  });

  test('failure keeps what is in force; 404 means defaults', () async {
    AppSettings.apply(const AppSettings(motion: 'off'));
    CrmApiService.client = MockClient((_) async => throw Exception('down'));
    await AppSettingsLoader.refresh();
    expect(AppSettings.current.motion, 'off');

    CrmApiService.client = MockClient((_) async => _json({'error': 'x'}, 500));
    await AppSettingsLoader.refresh();
    expect(AppSettings.current.motion, 'off');

    CrmApiService.client = MockClient((_) async => _json({'error': 'x'}, 404));
    await AppSettingsLoader.refresh();
    expect(AppSettings.current.motion, 'full');
  });

  test('sign-out resets to defaults', () async {
    CrmApiService.client = MockClient((_) async => _json({'loader': 'plain'}));
    await AppSettingsLoader.refresh();
    expect(AppSettings.current.loader, 'plain');
    for (final hook in List.of(AppSession.clearHooks)) {
      hook();
    }
    expect(AppSettings.current.loader, 'crest');
  });
}
