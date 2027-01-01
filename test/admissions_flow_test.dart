import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/data/admissions_test_repository.dart';
import 'package:viendongedu2_flutter/features/tuyensinh/admissions_screen.dart';
import 'package:viendongedu2_flutter/features/tuyensinh/admissions_view_model.dart';
import 'package:viendongedu2_flutter/features/work_home/work_home_screen.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _adviser = '00000000-0000-4000-8000-000000000002';
const _root = '/api/v1/tuyensinh-test';
const _id = '9007199254740993';

class _Server {
  bool grant = true;
  int status = 200;
  int seasons = 0;
  final headers = <String?>[];
  final posts = <String>[];
  final journey = <String, dynamic>{};
  http.Response json(Object body, [int code = 200]) => http.Response(
    jsonEncode(body),
    code,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
  Future<http.Response> call(http.Request request) async {
    final path = request.url.path;
    if (path == '/api/auth/app/me') {
      return json({
        'user': {'id': 'TEST'},
        'kinds': ['staff'],
        'permissions': {
          'permissions': [if (grant) 'tuyensinh:test'],
        },
        'counts': {},
        'can': {},
      });
    }
    if (!path.startsWith(_root)) return json([]);
    headers.add(request.headers['Authorization']);
    if (status != 200) return json({'error': 'refused'}, status);
    if (request.method == 'POST') {
      posts.add(path);
      final body = jsonDecode(request.body);
      switch (path) {
        case '$_root/journeys':
          expect(body, {'cloudgo_lead_id': _id, 'manual': false});
          journey.addAll({
            'id': '7',
            'cloudgo_lead_id': _id,
            'source': 'Website',
            'stage': 'Đã nhận',
          });
        case '$_root/journeys/7/admit':
          expect(body, {'he': 'E', 'class_code': 'TEST_TS27_E'});
          journey.addAll({...body, 'admitted_at': '2027-01-01'});
        case '$_root/journeys/7/credit':
          expect(body, {'counsellor_id': _adviser});
          journey.addAll({
            'credited_at': '2027-01-01',
            'counsellor_name': 'TVV mẫu',
          });
        default:
          fail('Unexpected write: $path');
      }
      return json(journey, 201);
    }
    switch (path) {
      case '$_root/season':
        seasons++;
        return json({
          'target': [64, 56, 64, 264, 64, 792, 1116, 1428, 472, 72, 164, 64],
          'months': {
            '2026-01': {'cd15': 5, 'other': 13},
          },
          'dossiers': {'total': 40, 'assigned': 32},
          'as_of': '2027-01-01T00:00:00Z',
        });
      case '$_root/feed':
        return json({
          'runs': [
            {'finished_at': '2027-01-01T00:00:00Z', 'outcome': 'ok'},
          ],
          'leads': [
            {
              'external_id': _id,
              'source': 'Website',
              'stage': 'Mới',
              'journey_id': journey['id'],
            },
          ],
        });
      case '$_root/journeys':
        return json({
          'journeys': [if (journey.isNotEmpty) journey],
          'counsellors': [
            {'id': _adviser, 'full_name': 'TVV mẫu'},
          ],
        });
      default:
        fail('Unexpected resource $path');
    }
  }
}

class _Fake extends AdmissionsTestRepository {
  int writes = 0;
  final pending = Completer<void>();
  @override
  Future<AdmissionsSnapshot> load() async => const AdmissionsSnapshot(
    season: {},
    leads: [],
    advisers: [],
    journeys: [],
  );
  @override
  Future<void> credit(String id, String adviser) {
    writes++;
    return pending.future;
  }
}

Future<void> tap(WidgetTester t, String text) async {
  final f = find.text(text).last;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  late _Server server;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance
      ..emsToken = 'test-only'
      ..isStaff = true
      ..role = CrmRole.staff
      ..userId = 'TEST';
    server = _Server();
    final client = CrmApiService.client;
    CrmApiService.client = MockClient(server.call);
    addTearDown(() {
      CrmApiService.client = client;
      AppSession.instance.emsToken = null;
    });
  });

  test(
    'ambiguous write blocks a retry until reload and duplicate taps do not send',
    () async {
      final repo = _Fake();
      final vm = AdmissionsViewModel(repo);
      await vm.refresh();
      final first = vm.credit('7', _adviser);
      await vm.credit('7', _adviser);
      repo.pending.completeError(EmsException('timeout'));
      await first;
      await vm.credit('7', _adviser);
      expect(repo.writes, 1);
      expect(vm.canWrite, isFalse);
      expect(vm.data, isNull);
      await vm.refresh();
      expect(vm.canWrite, isTrue);
      vm.dispose();
    },
  );

  test(
    'account change blocks writes on a screen from a prior session',
    () async {
      final repo = AdmissionsTestRepository();
      AppSession.instance.emsToken = 'changed';
      await expectLater(() => repo.claim('10'), throwsA(isA<EmsException>()));
      expect(server.posts, isEmpty);
    },
  );

  for (final grant in [false, true]) {
    testWidgets('staff profile uses fresh grant $grant', (t) async {
      server.grant = grant;
      await t.pumpWidget(
        MaterialApp(theme: VdTheme.light(), home: const WorkHomeScreen()),
      );
      await t.pumpAndSettle();
      await tap(t, 'Cá nhân');
      expect(
        find.text('Tuyển sinh 2027'),
        grant ? findsOneWidget : findsNothing,
      );
      if (grant) {
        await tap(t, 'Tuyển sinh 2027');
        expect(find.text('4.620'), findsOneWidget);
      }
      expect(server.seasons, grant ? 1 : 0);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'TEST workflow on a narrow phone uses isolated routes and string IDs',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 710);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await t.pumpWidget(
        MaterialApp(theme: VdTheme.light(), home: const AdmissionsScreen()),
      );
      await t.pumpAndSettle();
      expect(find.text('4.620'), findsOneWidget);
      await tap(t, 'Đối soát');
      await tap(t, 'Nhận lead TEST');
      await tap(t, 'Hủy');
      expect(server.posts, isEmpty);
      await tap(t, 'Nhận lead TEST');
      await tap(t, 'Nhận lead');
      await tap(t, 'Nhập học thử');
      await t.tap(find.byType(DropdownButtonFormField<String>));
      await t.pumpAndSettle();
      await tap(t, 'Hệ E · TEST_TS27_E');
      await tap(t, 'Nhập học');
      await tap(t, 'Ghi công một lần');
      await t.tap(find.byType(DropdownButtonFormField<String>));
      await t.pumpAndSettle();
      await tap(t, 'TVV mẫu');
      await tap(t, 'Ghi công');
      expect(find.text('Đã ghi công · TVV mẫu'), findsOneWidget);
      expect(find.text('Ghi công một lần'), findsNothing);
      expect(server.posts, [
        '$_root/journeys',
        '$_root/journeys/7/admit',
        '$_root/journeys/7/credit',
      ]);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'background stops polling, resume refreshes once and 403 clears data',
    (t) async {
      await t.pumpWidget(
        MaterialApp(theme: VdTheme.dark(), home: const AdmissionsScreen()),
      );
      await t.pumpAndSettle();
      expect(server.seasons, 1);
      await t.pump(const Duration(seconds: 30));
      await t.pumpAndSettle();
      expect(server.seasons, 2);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump(const Duration(seconds: 65));
      expect(server.seasons, 2);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(server.seasons, 3);
      expect(server.headers, everyElement('Bearer test-only'));
      server.status = 403;
      await t.pump(const Duration(seconds: 30));
      await t.pumpAndSettle();
      expect(find.text('4.620'), findsNothing);
      expect(find.textContaining('không có quyền'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
