// The lasting "Đã lưu lúc" line: widget in each state, and the attendance
// roster driving it (save, edit, failure, offline queue, outbox delivery).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/components/saved_stamp.dart';
import 'package:viendongedu2_flutter/data/teacher_attendance_repository.dart';
import 'package:viendongedu2_flutter/features/teacher_attendance/attendance_outbox.dart';
import 'package:viendongedu2_flutter/features/teacher_attendance/roster_view_model.dart';
import 'package:viendongedu2_flutter/features/teacher_attendance/widgets/roster_bottom_bar.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/ems_attendance_cache.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';
import 'package:viendongedu2_flutter/theme/vd_tokens.dart';

const _a = 'TEST260001';
const _b = 'TEST260002';
const _session = EmsSession(
  sectionId: 'section-1',
  sectionCode: 'LOP-THU',
  sessionDate: '2026-09-08',
  sessionKey: 'k1',
);

class _Repo implements TeacherAttendanceRepository {
  _Repo(this.rosters, this.posts);
  final List<List<EmsRosterStudent>> rosters;
  final List<Object> posts;
  EmsAttendanceDraft? draft;
  int _r = 0;
  int _p = 0;

  @override
  Future<EmsRoster> roster(EmsSession s) async =>
      EmsRoster(sessionKey: 'k1', students: rosters[_r++ % rosters.length]);

  @override
  Future<EmsSaveResult> saveMarks(
    EmsSession s,
    List<EmsMark> marks, {
    List<String> remove = const [],
  }) async {
    final p = posts[_p++];
    if (p is Exception) throw p;
    return p as EmsSaveResult;
  }

  @override
  Future<EmsAttendanceDraft?> loadDraft(String key) async => draft;

  @override
  Future<void> saveDraft(
    String key,
    Map<String, String> marks,
    Map<String, String> notes, {
    required bool queued,
    List<EmsRosterStudent> students = const [],
    EmsSession? session,
  }) async {
    draft = EmsAttendanceDraft(
      marks: Map.of(marks),
      notes: Map.of(notes),
      queued: queued,
      students: students,
      session: session,
    );
  }

  @override
  Future<void> clearDraft(String key) async => draft = null;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Outbox whose "delivered" announcements the test fires by hand.
class _Outbox extends AttendanceOutbox {
  final done = StreamController<String>.broadcast();
  @override
  Stream<String> get finished => done.stream;
  @override
  Future<void> refreshCount() async {}
}

EmsRosterStudent _s(String mssv, [String? status]) =>
    EmsRosterStudent(mssv: mssv, fullName: 'Học viên $mssv', status: status);

RosterPrompts _ui() => RosterPrompts(
  confirmUnmarked: (_, _) async => true,
  askReasons: (_, _, _) async => null,
  toast: (_, {good = false}) {},
  confirmAbsences: (_, _) async => true,
);

DateTime _clockAt = DateTime(2026, 12, 5, 7, 5);
DateTime _now() => _clockAt;

final _offline = EmsException(
  'Không có kết nối Internet hoặc máy chủ không phản hồi. Vui lòng thử lại.',
);

Future<RosterViewModel> _open(_Repo repo, {AttendanceOutbox? outbox}) async {
  final vm = RosterViewModel(repo, _session, outbox: outbox, now: _now);
  await vm.load();
  return vm;
}

Widget _host(Widget child) => MaterialApp(
  theme: VdTheme.light(),
  home: Scaffold(body: child),
);

void main() {
  group('SavedStamp widget', () {
    Future<void> show(WidgetTester t, SaveStampState s) async {
      await t.pumpWidget(_host(SavedStamp(s)));
    }

    Color colorOf(WidgetTester t, String text) =>
        t.widget<Text>(find.text(text)).style!.color!;

    testWidgets('clean shows nothing', (t) async {
      await show(t, const SaveStampState.clean());
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('dirty: warning colour', (t) async {
      await show(t, const SaveStampState.dirty());
      final vd = VdTokens.light;
      expect(colorOf(t, 'Có thay đổi chưa lưu'), vd.warning);
    });

    testWidgets('saving', (t) async {
      await show(t, const SaveStampState.saving());
      expect(find.text('Đang lưu…'), findsOneWidget);
    });

    testWidgets('saved: 24 h clock, success colour, check icon', (t) async {
      await show(t, SaveStampState.saved(DateTime(2026, 12, 5, 7, 5)));
      expect(colorOf(t, 'Đã lưu lúc 07:05'), VdTokens.light.success);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      await show(t, SaveStampState.saved(DateTime(2026, 12, 5, 19, 30)));
      expect(find.text('Đã lưu lúc 19:30'), findsOneWidget);
    });

    testWidgets('sent after queue', (t) async {
      await show(
        t,
        SaveStampState.saved(DateTime(2026, 12, 5, 8, 0), sent: true),
      );
      expect(find.text('Đã gửi lúc 08:00'), findsOneWidget);
    });

    testWidgets('queued: warning colour', (t) async {
      await show(t, SaveStampState.queued(DateTime(2026, 12, 5, 8, 1)));
      const line = 'Đã lưu trên máy lúc 08:01, sẽ gửi khi có mạng';
      expect(colorOf(t, line), VdTokens.light.warning);
    });

    testWidgets('failed: server sentence, or the default; danger colour', (
      t,
    ) async {
      await show(t, const SaveStampState.failed('Buổi học đã chốt'));
      expect(colorOf(t, 'Buổi học đã chốt'), VdTokens.light.danger);
      await show(t, const SaveStampState.failed());
      expect(
        find.text('Chưa lưu được. Kiểm tra mạng rồi bấm Lưu lại.'),
        findsOneWidget,
      );
    });

    testWidgets('UnsavedGuard asks, Ở lại keeps and Bỏ leaves', (t) async {
      var dirty = true;
      await t.pumpWidget(
        MaterialApp(
          theme: VdTheme.light(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => UnsavedGuard(
                      dirty: dirty,
                      child: const Scaffold(body: Text('trang con')),
                    ),
                  ),
                ),
                child: const Text('mở'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('mở'));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
      await t.tap(find.text('Ở lại'));
      await t.pumpAndSettle();
      expect(find.text('trang con'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.tap(find.text('Bỏ'));
      await t.pumpAndSettle();
      expect(find.text('trang con'), findsNothing);
      dirty = false;
    });
  });

  group('roster stamp', () {
    test('save shows the time, an edit turns it to unsaved', () async {
      final repo = _Repo(
        [
          [_s(_a), _s(_b)],
          [_s(_a, 'present'), _s(_b, 'present')],
        ],
        [const EmsSaveResult(saved: 2)],
      );
      final vm = await _open(repo);
      expect(vm.stamp.state.kind, SaveStampKind.clean);
      vm.markAllPresent();
      expect(vm.stamp.state.text, 'Có thay đổi chưa lưu');
      _clockAt = DateTime(2026, 12, 5, 7, 5);
      await vm.save(_ui());
      expect(vm.stamp.state.text, 'Đã lưu lúc 07:05');
      vm.select(_a, 'absent');
      expect(vm.stamp.state.text, 'Có thay đổi chưa lưu');
    });

    test('failure keeps the marks and the lasting error', () async {
      final repo = _Repo(
        [
          [_s(_a), _s(_b)],
        ],
        [EmsException('Buổi học đã chốt', statusCode: 403)],
      );
      final vm = await _open(repo);
      vm.markAllPresent();
      await vm.save(_ui());
      expect(vm.stamp.state.kind, SaveStampKind.failed);
      expect(vm.stamp.state.text, 'Máy chủ từ chối: Buổi học đã chốt');
      expect(vm.marks, {_a: 'present', _b: 'present'});
    });

    test('network loss queues; the outbox delivery says Đã gửi', () async {
      final repo = _Repo(
        [
          [_s(_a)],
        ],
        [_offline],
      );
      final box = _Outbox();
      final vm = await _open(repo, outbox: box);
      vm.select(_a, 'present');
      _clockAt = DateTime(2026, 12, 5, 7, 6);
      await vm.save(_ui());
      expect(
        vm.stamp.state.text,
        'Đã lưu trên máy lúc 07:06, sẽ gửi khi có mạng',
      );
      expect(vm.queued, isTrue);
      _clockAt = DateTime(2026, 12, 5, 7, 9);
      box.done.add('k1');
      await Future<void>.delayed(Duration.zero);
      expect(vm.stamp.state.text, 'Đã gửi lúc 07:09');
    });

    testWidgets('bottom bar shows the stamp instead of the derived line', (
      t,
    ) async {
      Widget bar(SaveStampState s) => _host(
        Align(
          alignment: Alignment.bottomCenter,
          child: RosterBottomBar(
            queued: false,
            needsReasonCount: null,
            presentCount: 1,
            lateCount: 0,
            excusedCount: 0,
            absentCount: 0,
            unmarkedCount: 0,
            saving: false,
            onSave: () {},
            stamp: s,
          ),
        ),
      );
      await t.pumpWidget(
        bar(SaveStampState.saved(DateTime(2026, 12, 5, 7, 5))),
      );
      expect(find.text('Đã lưu lúc 07:05'), findsOneWidget);
      await t.pumpWidget(bar(const SaveStampState.failed('Mất mạng')));
      expect(find.text('Mất mạng'), findsOneWidget);
    });
  });
}
