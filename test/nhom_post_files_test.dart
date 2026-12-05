// Photos and files on a Nhóm post (owner 2026-12-05): the phone sends them
// the way the web does: each file to the group's Tệp shelf, then a post
// whose last line names them. Fixtures fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/nhom/nhom_post_files.dart';
import 'package:viendongedu2_flutter/features/nhom/nhom_screens.dart';
import 'package:viendongedu2_flutter/features/work/hand_in_sheet.dart'
    show PickedFile;
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

PickedFile _file(String name) =>
    (name: name, size: 4, read: () async => [1, 2, 3, 4]);

void main() {
  group('the files line of a post', () {
    test('words and names come apart and go back together', () {
      final body = joinPostFiles('Biên bản họp', ['a.pdf', 'Ảnh 05-12.jpg']);
      expect(body, 'Biên bản họp\n📎 Tệp: a.pdf · Ảnh 05-12.jpg');
      final p = splitPostFiles(body);
      expect(p.text, 'Biên bản họp');
      expect(p.files, ['a.pdf', 'Ảnh 05-12.jpg']);
      expect(joinPostFiles('', ['a.pdf']), '📎 Tệp: a.pdf');
      expect(joinPostFiles('Chỉ có chữ', const []), 'Chỉ có chữ');
    });

    test('a post without the line, or with the mark mid-text, stays text', () {
      expect(splitPostFiles('Chào cả nhóm').files, isEmpty);
      final mid = splitPostFiles('📎 Tệp: a.pdf\nxem giúp');
      expect(mid.files, isEmpty);
      expect(mid.text, '📎 Tệp: a.pdf\nxem giúp');
    });

    test('bytes the group already holds: the post points at that file', () {
      expect(
        shelfNameOfDuplicate(
          'Nội dung này đã có trong nhóm với tên “cu.jpg”, không cần gửi lại',
          'moi.jpg',
        ),
        'cu.jpg',
      );
      expect(
        shelfNameOfDuplicate(
          'Tệp này giống hệt phiên bản 2 đang có, không cần gửi lại',
          'moi.jpg',
        ),
        'moi.jpg',
      );
      expect(
        shelfNameOfDuplicate('Kho tệp của nhóm đã đạt giới hạn 1 GB', 'x'),
        isNull,
      );
    });

    test('which names are photos', () {
      expect(isImageName('Ảnh 05-12 21.24.JPG'), isTrue);
      expect(isImageName('bien-ban.pdf'), isFalse);
      expect(isImageName('khong-duoi'), isFalse);
    });
  });

  group('the group screen', () {
    late List<String> calls;
    late List<Map<String, dynamic>> feed;
    late List<Map<String, dynamic>> shelf;
    var failUploads = 0;

    setUp(() {
      calls = [];
      feed = [];
      shelf = [];
      failUploads = 0;
      AppSession.instance
        ..emsToken = 'tok'
        ..userId = 'u-me';
      CrmApiService.client = MockClient.streaming((req, body) async {
        final p = req.url.path;
        final bytes = await body.toBytes();
        if (req.method == 'GET') {
          if (p.endsWith('/spaces/s1')) {
            return http.StreamedResponse(
              Stream.value(
                utf8.encode(
                  jsonEncode({
                    'space': {'id': 's1', 'name': 'Nhóm thử'},
                    'members': [
                      {'user_id': 'u-me', 'role': 'lead', 'full_name': 'Tôi'},
                    ],
                    'counts': {},
                  }),
                ),
              ),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          final Object out = p.endsWith('/feed')
              ? {'feed': feed}
              : p.endsWith('/files')
              ? {'files': shelf}
              : p.endsWith('/tasks')
              ? {'assignments': []}
              : {'lists': []};
          final r = _json(out);
          return http.StreamedResponse(
            Stream.value(r.bodyBytes),
            200,
            headers: r.headers,
          );
        }
        http.Response r;
        if (p.endsWith('/spaces/s1/files')) {
          final text = utf8.decode(bytes, allowMalformed: true);
          final name = RegExp('filename="([^"]+)"').firstMatch(text)!.group(1)!;
          if (failUploads > 0) {
            failUploads--;
            calls.add('upload-fail:$name');
            r = _json({'error': 'Kho tệp của nhóm đã đạt giới hạn 1 GB'}, 400);
          } else {
            calls.add('upload:$name');
            shelf.add({
              'id': 'f${shelf.length + 1}',
              'filename': name,
              'mime_type': 'application/pdf',
            });
            r = _json({
              'ok': true,
              'file': {'id': 'f${shelf.length}', 'filename': name},
            }, 201);
          }
        } else if (p.endsWith('/spaces/s1/posts')) {
          final b = jsonDecode(utf8.decode(bytes)) as Map;
          calls.add('post:${b['body']}');
          feed.insert(0, {
            'id': 'p${feed.length + 1}',
            'author_name': 'Tôi',
            'created_at': '2026-12-05T14:00:00Z',
            'body': b['body'],
          });
          r = _json({'ok': true}, 201);
        } else {
          r = _json({'error': 'not here'}, 404);
        }
        return http.StreamedResponse(
          Stream.value(r.bodyBytes),
          r.statusCode,
          headers: r.headers,
        );
      });
    });

    tearDown(() {
      CrmApiService.client = http.Client();
      AppSession.instance
        ..emsToken = null
        ..userId = null;
    });

    Future<void> pump(WidgetTester t, List<PickedFile> picked) async {
      t.view.physicalSize = const Size(800, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: VdTheme.light(),
          home: NhomScreen(
            spaceId: 's1',
            name: 'Nhóm thử',
            pickFiles: () async => picked,
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    Future<void> attach(WidgetTester t) async {
      await t.tap(find.byKey(const ValueKey('post-attach')));
      await t.pumpAndSettle();
      await t.tap(find.text('Chọn tệp'));
      await t.pumpAndSettle();
    }

    testWidgets('attach two files with a sentence: both go to the shelf, then '
        'one post names them and the feed shows them as buttons', (t) async {
      await pump(t, [_file('bien-ban.pdf'), _file('danh-sach.xlsx')]);
      await attach(t);
      expect(find.text('bien-ban.pdf'), findsOneWidget);
      expect(find.text('danh-sach.xlsx'), findsOneWidget);
      expect(calls, isEmpty);

      await t.enterText(find.byType(TextField), 'Gửi cả nhóm');
      await t.tap(find.byKey(const ValueKey('post-send')));
      await t.pumpAndSettle();
      expect(calls, [
        'upload:bien-ban.pdf',
        'upload:danh-sach.xlsx',
        'post:Gửi cả nhóm\n📎 Tệp: bien-ban.pdf · danh-sach.xlsx',
      ]);
      expect(find.text('Gửi cả nhóm'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('post-file-bien-ban.pdf')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('post-file-danh-sach.xlsx')),
        findsOneWidget,
      );
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('a file alone posts without words', (t) async {
      await pump(t, [_file('bien-ban.pdf')]);
      await attach(t);
      await t.tap(find.byKey(const ValueKey('post-send')));
      await t.pumpAndSettle();
      expect(calls.last, 'post:📎 Tệp: bien-ban.pdf');
    });

    testWidgets('a refused file posts nothing and says so; the resend sends '
        'only what is left', (t) async {
      await pump(t, [_file('a.pdf'), _file('b.pdf')]);
      await attach(t);
      failUploads = 1;
      await t.tap(find.byKey(const ValueKey('post-send')));
      await t.pumpAndSettle();
      expect(calls, ['upload-fail:a.pdf']);
      expect(find.textContaining('Bài chưa đăng'), findsOneWidget);
      expect(find.byType(InputChip), findsNWidgets(2));

      await t.tap(find.byKey(const ValueKey('post-send')));
      await t.pumpAndSettle();
      expect(calls, [
        'upload-fail:a.pdf',
        'upload:a.pdf',
        'upload:b.pdf',
        'post:📎 Tệp: a.pdf · b.pdf',
      ]);
    });
  });
}
