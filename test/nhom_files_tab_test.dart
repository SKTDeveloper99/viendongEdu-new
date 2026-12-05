// The Tệp tab of a Nhóm: the app half of the web's group file shelf.
// Fixtures fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/nhom/nhom_api.dart';
import 'package:viendongedu2_flutter/features/nhom/nhom_files_tab.dart';
import 'package:viendongedu2_flutter/features/nhom/nhom_screens.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.StreamedResponse _resp(Object body, [int status = 200]) =>
    http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  late List<String> calls;
  late List<Map<String, dynamic>> shelf;
  String? refuse;

  Map<String, dynamic> row(String id, String name, String at, bool rm) => {
    'id': id,
    'filename': name,
    'mime_type': 'application/pdf',
    'size_bytes': 2048,
    'created_at': at,
    'uploader_name': 'Cô Lan',
    'version_count': id == 'f2' ? 3 : 1,
    'can_remove': rm,
  };

  setUp(() {
    calls = [];
    refuse = null;
    shelf = [
      row('f1', 'cu.pdf', '2026-12-01T01:00:00Z', true),
      row('f2', 'moi.pdf', '2026-12-04T01:00:00Z', false),
    ];
    AppSession.instance
      ..emsToken = 'tok'
      ..userId = 'u-me';
    CrmApiService.client = MockClient.streaming((req, body) async {
      final p = req.url.path;
      final bytes = await body.toBytes();
      if (req.method == 'GET') {
        if (p.endsWith('/spaces/s1')) {
          return _resp({
            'space': {'id': 's1', 'name': 'Nhóm thử'},
            'members': [
              {'user_id': 'u-me', 'role': 'lead', 'full_name': 'Tôi'},
            ],
            'counts': {},
          });
        }
        return _resp(
          p.endsWith('/files')
              ? {'files': shelf}
              : p.endsWith('/feed')
              ? {'feed': []}
              : p.endsWith('/tasks')
              ? {'assignments': []}
              : {'lists': []},
        );
      }
      if (req.method == 'POST' && p.endsWith('/spaces/s1/files')) {
        if (refuse != null) return _resp({'error': refuse}, 409);
        final text = utf8.decode(bytes, allowMalformed: true);
        final name = RegExp('filename="([^"]+)"').firstMatch(text)!.group(1)!;
        calls.add('add:$name');
        shelf.add(row('f3', name, '2026-12-05T01:00:00Z', true));
        return _resp({
          'ok': true,
          'file': {'id': 'f3', 'filename': name},
        }, 201);
      }
      if (req.method == 'DELETE') {
        calls.add('delete:$p');
        shelf.removeWhere((f) => p.endsWith('/${f['id']}'));
        return _resp({'ok': true});
      }
      return _resp({'error': 'not here'}, 404);
    });
  });

  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..userId = null;
  });

  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: NhomScreen(spaceId: 's1', name: 'Nhóm thử'),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Tệp ('));
    await t.pumpAndSettle();
  }

  testWidgets('the tab shows the count; rows are newest first with who, '
      'size and version', (t) async {
    await open(t);
    expect(find.text('Tệp (2)'), findsOneWidget);
    expect(find.text('moi.pdf'), findsOneWidget);
    expect(find.textContaining('Cô Lan'), findsNWidgets(2));
    expect(find.textContaining('2 KB'), findsNWidgets(2));
    expect(find.textContaining('v3'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('moi.pdf')).dy,
      lessThan(t.getTopLeft(find.text('cu.pdf')).dy),
    );
  });

  testWidgets('an empty shelf says so', (t) async {
    shelf = [];
    await open(t);
    expect(find.text('Nhóm chưa có tệp nào.'), findsOneWidget);
  });

  // The tab alone, reloading its rows from the shelf like the screen does.
  Future<void> host(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: Scaffold(body: _Host()),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> add(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('shelf-add')));
    await t.pumpAndSettle();
    await t.tap(find.text('Chọn tệp'));
    await t.pumpAndSettle();
  }

  testWidgets('adding a file sends one request and the row appears', (t) async {
    await host(t);
    await add(t);
    expect(calls, ['add:bien-ban.pdf']);
    expect(find.text('bien-ban.pdf'), findsOneWidget);
  });

  testWidgets('a refusal shows the server sentence', (t) async {
    refuse =
        'Nội dung này đã có trong nhóm với tên “cu.pdf”, không cần gửi lại';
    await host(t);
    await add(t);
    expect(calls, isEmpty);
    expect(find.textContaining('đã có trong nhóm'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('remove asks first, then deletes; no menu without can_remove', (
    t,
  ) async {
    await host(t);
    expect(find.byKey(const ValueKey('shelf-menu-f2')), findsNothing);
    await t.tap(find.byKey(const ValueKey('shelf-menu-f1')));
    await t.pumpAndSettle();
    await t.tap(find.text('Xoá tệp'));
    await t.pumpAndSettle();
    expect(find.text('Xoá tệp này khỏi nhóm?'), findsOneWidget);
    expect(calls, isEmpty);
    await t.tap(find.text('Thôi'));
    await t.pumpAndSettle();
    expect(calls, isEmpty);

    await t.tap(find.byKey(const ValueKey('shelf-menu-f1')));
    await t.pumpAndSettle();
    await t.tap(find.text('Xoá tệp'));
    await t.pumpAndSettle();
    await t.tap(find.text('Xoá'));
    await t.pumpAndSettle();
    expect(calls, ['delete:/api/spaces/s1/files/f1']);
    expect(find.text('cu.pdf'), findsNothing);
  });
}

class _Host extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  List<Map<String, dynamic>> rows = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final r = await NhomApi.files('s1');
    if (mounted) setState(() => rows = r);
  }

  @override
  Widget build(BuildContext context) => NhomFilesTab(
    spaceId: 's1',
    files: rows,
    onChanged: _reload,
    pick: (_) async => [
      (name: 'bien-ban.pdf', size: 4, read: () async => [1, 2, 3, 4]),
    ],
  );
}
