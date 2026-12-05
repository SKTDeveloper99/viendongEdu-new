// The giver's Sửa (PATCH /v1/tasks/:id) and Nhắc for the whole piece
// (POST /v1/tasks/:id/remind) on the piece screen.
//
//   flutter test test/piece_giver_tools_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() {
    AppSession.instance
      ..emsToken = 'tok'
      ..userId = 'me';
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..userId = null;
  });

  Future<void> pump(
    WidgetTester t, {
    String description = 'Làm báo cáo',
    String? dueAt = '2030-05-01T03:00:00.000Z',
    String creator = 'me',
    String? spaceId,
    List<Map>? patches,
    int remindStatus = 200,
    String remindText = '',
    List<String>? calls,
  }) async {
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1') && req.method == 'GET') {
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Báo cáo',
            'description': description,
            'due_at': dueAt,
            'created_by': creator,
            'space_id': spaceId,
            'assignments': [
              {'id': 'A1', 'teacher_name': 'Lan', 'status': 'in_progress'},
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (p.endsWith('/v1/tasks/T1') && req.method == 'PATCH') {
        patches?.add(jsonDecode(req.body) as Map);
        return _json({'ok': true});
      }
      if (p.endsWith('/v1/tasks/T1/remind')) {
        calls?.add('remind');
        if (remindStatus != 200) {
          return _json({'error': remindText}, remindStatus);
        }
        return _json({'ok': true, 'reminded': 3, 'as': 'giver'});
      }
      return _json({'error': 'not here'}, 404);
    });
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: const PieceScreen(taskId: 'T1'),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('piece-edit')));
    await t.pumpAndSettle();
  }

  testWidgets('Sửa sends only the changed fields', (t) async {
    final patches = <Map>[];
    await pump(t, patches: patches);
    await openSheet(t);
    expect(find.byKey(const ValueKey('edit-desc')), findsOneWidget);
    // Nothing changed: Lưu is off.
    expect(
      t.widget<FilledButton>(find.byKey(const ValueKey('edit-save'))).onPressed,
      isNull,
    );
    await t.enterText(find.byKey(const ValueKey('edit-title')), 'Báo cáo mới');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('edit-save')));
    await t.pumpAndSettle();
    expect(patches, [
      {'title': 'Báo cáo mới'},
    ]);
    expect(find.text('Đã lưu thay đổi.'), findsOneWidget);
  });

  testWidgets('Sửa: description and a cleared deadline, as the web sends', (
    t,
  ) async {
    final patches = <Map>[];
    await pump(t, patches: patches);
    await openSheet(t);
    await t.enterText(find.byKey(const ValueKey('edit-desc')), 'Làm lại');
    await t.tap(find.byKey(const ValueKey('edit-clear-due')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('edit-save')));
    await t.pumpAndSettle();
    expect(patches, [
      {'description': 'Làm lại', 'due_at': null},
    ]);
  });

  testWidgets('Sửa hides the description for the rich format', (t) async {
    final patches = <Map>[];
    await pump(
      t,
      description: '<!--task-rich-v1--><b>Làm</b> báo cáo',
      patches: patches,
    );
    await openSheet(t);
    expect(find.byKey(const ValueKey('edit-desc')), findsNothing);
    expect(find.text('Mô tả có định dạng: sửa trên Viva web'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('edit-title')), 'Khác');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('edit-save')));
    await t.pumpAndSettle();
    expect(patches, [
      {'title': 'Khác'},
    ]);
  });

  testWidgets('no Sửa for someone who neither gave it nor can assign', (
    t,
  ) async {
    await pump(t, creator: 'other');
    expect(find.byKey(const ValueKey('piece-edit')), findsNothing);
  });

  testWidgets('Nhắc người chưa xong: answer sentence, and the daily refusal', (
    t,
  ) async {
    final calls = <String>[];
    await pump(t, spaceId: 'S1', calls: calls);
    await t.tap(find.byKey(const ValueKey('piece-more')));
    await t.pumpAndSettle();
    await t.tap(find.text('Nhắc người chưa xong'));
    await t.pumpAndSettle();
    expect(calls, ['remind']);
    expect(find.text('Đã nhắc 3 người chưa xong.'), findsOneWidget);
  });

  testWidgets('Nhắc shows the server sentence when already reminded today', (
    t,
  ) async {
    const said =
        'Việc này đã được nhắc hôm nay. Bạn có thể nhắc lại vào ngày mai.';
    await pump(t, spaceId: 'S1', remindStatus: 429, remindText: said);
    await t.tap(find.byKey(const ValueKey('piece-more')));
    await t.pumpAndSettle();
    await t.tap(find.text('Nhắc người chưa xong'));
    await t.pumpAndSettle();
    expect(find.text(said), findsOneWidget);
  });

  testWidgets('no Nhắc for a task outside a group', (t) async {
    await pump(t);
    expect(find.byKey(const ValueKey('piece-more')), findsNothing);
  });
}
