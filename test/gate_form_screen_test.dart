import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings.dart';
import 'package:viendongedu2_flutter/features/gate/gate_form.dart';
import 'package:viendongedu2_flutter/features/gate/gate_host.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart'
    show EmsException;

Map<String, dynamic> _form({
  String mode = 'hard',
  Object? deadline,
  List<Map<String, dynamic>>? fields,
}) => {
  'id': 'f1',
  'title': 'Cập nhật hồ sơ',
  'body': 'Điền thông tin',
  'button': 'Gửi',
  'kind': 'form',
  'mode': mode,
  'deadline': deadline,
  'fields': fields ?? [_textField('name')],
};

Map<String, dynamic> _textField(String id, {bool required = true}) => {
  'id': id,
  'type': 'text',
  'label': 'Nhãn $id',
  'required': required,
};

void _set(Map<String, dynamic>? gate) =>
    AppSettings.apply(AppSettings(gate: gate));

Widget _app({
  Future<void> Function(String, Map<String, Object?>)? answer,
  Future<void> Function(String)? later,
  Future<String> Function(String, String, List<int>, String)? upload,
  Future<({String name, List<int> bytes})?> Function(GateField, bool)? pick,
  Future<void> Function()? refresh,
}) => MaterialApp(
  home: GateHost(
    accountId: () => 'u1',
    answer: answer ?? (_, _) async {},
    later: later ?? (_) async {},
    upload: upload ?? (_, _, _, _) async => 'uploaded-id',
    pick: pick ?? (_, _) async => null,
    refresh: refresh ?? () async {},
    child: const Text('HOME'),
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GateHost.resetSession();
    AppSettings.apply(AppSettings.defaults);
  });
  tearDown(() => AppSettings.apply(AppSettings.defaults));

  testWidgets('hiển thị đủ mười loại trường', (t) async {
    t.view.physicalSize = const Size(900, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    _set(
      _form(
        fields: [
          for (final entry in const [
            ('text', 'Văn bản'),
            ('date', 'Ngày'),
            ('id_number', 'Giấy tờ'),
            ('choice_one', 'Một lựa chọn'),
            ('choice_many', 'Nhiều lựa chọn'),
            ('yes_no', 'Có không'),
            ('agree', 'Đồng ý'),
            ('photo', 'Ảnh'),
            ('file', 'Tệp'),
            ('read_confirm', 'Đã đọc'),
          ])
            {
              'id': entry.$1,
              'type': entry.$1,
              'label': entry.$2,
              'required': false,
              if (entry.$1 == 'choice_one' || entry.$1 == 'choice_many')
                'options': [
                  {'value': 'x', 'label': 'Lựa chọn'},
                ],
            },
        ],
      ),
    );
    await t.pumpWidget(_app());
    await t.pumpAndSettle();
    for (final label in [
      'Văn bản',
      'Ngày',
      'Giấy tờ',
      'Một lựa chọn',
      'Nhiều lựa chọn',
      'Có không',
      'Đồng ý',
      'Ảnh',
      'Tệp',
      'Đã đọc',
    ]) {
      expect(find.textContaining(label, skipOffstage: false), findsWidgets);
    }
  });

  testWidgets('hard không cho bỏ qua; soft có hạn và nút để sau', (t) async {
    _set(_form(deadline: '2030-01-02T00:00:00Z'));
    await t.pumpWidget(_app());
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsNothing);
    expect(find.text('Để sau'), findsNothing);
    expect(find.byKey(const Key('gate-skip')), findsNothing);
    expect(find.byKey(const Key('gate-deadline')), findsNothing);
    _set(_form(mode: 'soft', deadline: '2030-01-02T00:00:00Z'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gate-skip')), findsOneWidget);
    expect(find.text('Để sau'), findsOneWidget);
    expect(find.byKey(const Key('gate-deadline')), findsOneWidget);
  });

  testWidgets('trường bắt buộc hiện lỗi và không gửi', (t) async {
    var called = false;
    _set(_form(fields: [_textField('a'), _textField('b')]));
    await t.pumpWidget(_app(answer: (_, _) async => called = true));
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gate-error-a')), findsOneWidget);
    expect(find.byKey(const Key('gate-error-b')), findsOneWidget);
    expect(called, isFalse);
  });

  testWidgets('gửi bản trả lời hợp lệ và refresh', (t) async {
    Map<String, Object?>? sent;
    var refreshed = 0;
    _set(
      _form(
        fields: [
          _textField('name'),
          {
            'id': 'one',
            'type': 'choice_one',
            'label': 'Một',
            'options': [
              {'value': 'v', 'label': 'V'},
            ],
          },
          {
            'id': 'many',
            'type': 'choice_many',
            'label': 'Nhiều',
            'required': false,
            'options': [
              {'value': 'a', 'label': 'A'},
              {'value': 'b', 'label': 'B'},
            ],
          },
          {'id': 'yn', 'type': 'yes_no', 'label': 'Có không'},
          {'id': 'agree', 'type': 'agree', 'label': 'Đồng ý'},
          {'id': 'read', 'type': 'read_confirm', 'label': 'Đã đọc'},
        ],
      ),
    );
    await t.pumpWidget(
      _app(
        answer: (id, answers) async {
          expect(id, 'f1');
          sent = answers;
        },
        refresh: () async => refreshed++,
      ),
    );
    await t.enterText(find.byKey(const Key('gate-input-name')), 'An');
    await t.tap(find.byKey(const Key('gate-opt-one-v')));
    await t.tap(find.byKey(const Key('gate-opt-many-a')));
    await t.ensureVisible(find.byKey(const Key('gate-opt-many-b')));
    await t.tap(find.byKey(const Key('gate-opt-many-b')));
    await t.ensureVisible(find.byKey(const Key('gate-yes-yn')));
    await t.tap(find.byKey(const Key('gate-yes-yn')));
    await t.ensureVisible(find.byKey(const Key('gate-tick-agree')));
    await t.tap(find.byKey(const Key('gate-tick-agree')));
    await t.ensureVisible(find.byKey(const Key('gate-tick-read')));
    await t.tap(find.byKey(const Key('gate-tick-read')));
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(sent, {
      'name': 'An',
      'one': 'v',
      'many': ['a', 'b'],
      'yn': true,
      'agree': true,
      'read': true,
    });
    expect(refreshed, 1);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('Không là câu trả lời hợp lệ cho yes_no bắt buộc', (t) async {
    Map<String, Object?>? sent;
    _set(
      _form(
        fields: [
          {'id': 'yn', 'type': 'yes_no', 'label': 'Có không'},
        ],
      ),
    );
    await t.pumpWidget(_app(answer: (_, a) async => sent = a));
    await t.tap(find.byKey(const Key('gate-no-yn')));
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(sent, {'yn': false});
  });

  testWidgets('số giấy tờ chấp nhận dấu phân cách và báo lỗi giá trị ngắn', (
    t,
  ) async {
    _set(
      _form(
        fields: [
          {'id': 'id', 'type': 'id_number', 'label': 'Giấy tờ'},
        ],
      ),
    );
    await t.pumpWidget(_app());
    await t.ensureVisible(find.byKey(const Key('gate-input-id')));
    await t.enterText(find.byKey(const Key('gate-input-id')), '079 205-123456');
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gate-error-id')), findsNothing);
    GateHost.resetSession();
    _set(
      _form(
        fields: [
          {'id': 'id', 'type': 'id_number', 'label': 'Giấy tờ'},
        ],
      ),
    );
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_app());
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('gate-input-id')), '12');
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gate-error-id')), findsOneWidget);
  });

  testWidgets('tải ảnh và gửi file_id; lỗi upload chặn gửi', (t) async {
    String? fieldSent;
    List<int>? bytesSent;
    String? nameSent;
    Map<String, Object?>? submitted;
    _set(
      _form(
        fields: [
          {'id': 'photo', 'type': 'photo', 'label': 'Ảnh'},
        ],
      ),
    );
    await t.pumpWidget(
      _app(
        pick: (_, _) async => (name: 'a.jpg', bytes: [1, 2, 3]),
        upload: (g, f, b, n) async {
          fieldSent = '$g:$f';
          bytesSent = b;
          nameSent = n;
          return 'file-7';
        },
        answer: (_, a) async => submitted = a,
      ),
    );
    await t.tap(find.byKey(const Key('gate-pick-photo')));
    await t.pumpAndSettle();
    expect(fieldSent, 'f1:photo');
    expect(bytesSent, [1, 2, 3]);
    expect(nameSent, 'a.jpg');
    expect(find.text('a.jpg'), findsOneWidget);
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(submitted, {
      'photo': {'file_id': 'file-7'},
    });

    GateHost.resetSession();
    _set(
      _form(
        fields: [
          {'id': 'photo', 'type': 'photo', 'label': 'Ảnh'},
        ],
      ),
    );
    await t.pumpWidget(
      _app(
        pick: (_, _) async => (name: 'a.jpg', bytes: [1, 2, 3]),
        upload: (_, _, _, _) async => throw EmsException('Quá lớn'),
      ),
    );
    await t.tap(find.byKey(const Key('gate-pick-photo')));
    await t.pumpAndSettle();
    expect(find.text('Quá lớn'), findsOneWidget);
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gate-error-photo')), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
  });

  testWidgets('loại lạ có thể đóng dù hard và không gọi later', (t) async {
    var laterCalled = false;
    _set(
      _form(
        fields: [
          {'id': 'h', 'type': 'hologram', 'label': 'Lạ'},
        ],
      ),
    );
    await t.pumpWidget(_app(later: (_) async => laterCalled = true));
    await t.pumpAndSettle();
    expect(find.text('Cập nhật ứng dụng để hoàn tất'), findsOneWidget);
    final button = t.widget<FilledButton>(find.byKey(const Key('gate-submit')));
    expect(button.onPressed, isNull);
    expect(find.text('Đóng'), findsOneWidget);
    await t.tap(find.byKey(const Key('gate-skip')));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(laterCalled, isFalse);
  });

  testWidgets('Để sau gọi later và mở HOME kể cả khi lỗi', (t) async {
    final ids = <String>[];
    _set(_form(mode: 'soft'));
    await t.pumpWidget(_app(later: (id) async => ids.add(id)));
    await t.tap(find.byKey(const Key('gate-skip')));
    await t.pumpAndSettle();
    expect(ids, ['f1']);
    expect(find.text('HOME'), findsOneWidget);

    GateHost.resetSession();
    _set(_form(mode: 'soft'));
    await t.pumpWidget(_app(later: (_) async => throw Exception('offline')));
    await t.tap(find.byKey(const Key('gate-skip')));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('máy chủ từ chối thì giữ form và cho gửi lại', (t) async {
    var calls = 0;
    _set(_form(fields: [_textField('name')]));
    await t.pumpWidget(
      _app(
        answer: (_, _) async {
          calls++;
          throw EmsException('Máy chủ từ chối');
        },
      ),
    );
    await t.enterText(find.byKey(const Key('gate-input-name')), 'An');
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('gate-problem')), findsOneWidget);
    expect(find.text('Máy chủ từ chối'), findsOneWidget);
    expect(find.byKey(const Key('gate-submit')), findsOneWidget);
    await t.tap(find.byKey(const Key('gate-submit')));
    await t.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('notice cũ vẫn dùng GateScreen', (t) async {
    _set({
      'id': 'n1',
      'title': 'T',
      'body': 'B',
      'mode': 'hard',
      'kind': 'notice',
    });
    await t.pumpWidget(_app());
    await t.pumpAndSettle();
    expect(find.text('Tôi đã đọc'), findsOneWidget);
  });

  group('GateFormController', () {
    test('choice_many báo lỗi min và max', () {
      final c = GateFormController([
        GateField.parse({
          'id': 'x',
          'type': 'choice_many',
          'label': 'X',
          'required': true,
          'min': 2,
          'max': 1,
        }),
      ]);
      c.set('x', ['a']);
      expect(c.validate(), isFalse);
      expect(c.errors['x'], 'Chọn ít nhất 2');
      c.set('x', ['a', 'b']);
      expect(c.validate(), isFalse);
      expect(c.errors['x'], 'Chọn nhiều nhất 1');
      c.dispose();
    });

    test('date kiểm tra biên min/max YYYY-MM-DD', () {
      final c = GateFormController([
        GateField.parse({
          'id': 'd',
          'type': 'date',
          'label': 'Ngày',
          'min': '2025-01-01',
          'max': '2025-12-31',
        }),
      ]);
      c.set('d', '2024-12-31');
      expect(c.validate(), isFalse);
      expect(c.errors['d'], 'Ngày quá sớm');
      c.set('d', '2026-01-01');
      expect(c.validate(), isFalse);
      expect(c.errors['d'], 'Ngày quá muộn');
      c.dispose();
    });

    test('answers bỏ trường tùy chọn chưa nhập', () {
      final c = GateFormController([
        GateField.parse({
          'id': 'optional',
          'type': 'text',
          'label': 'Tùy chọn',
          'required': false,
        }),
      ]);
      expect(c.answers(), isEmpty);
      c.dispose();
    });

    test('fromGate trả null với notice', () {
      expect(
        GateFormController.fromGate({
          'kind': 'notice',
          'fields': [
            {'id': 'x'},
          ],
        }),
        isNull,
      );
    });
  });
}
