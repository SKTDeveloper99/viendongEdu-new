// Owner 2026-11-26: a teacher saw yesterday's classes on the home as today's,
// with no "dữ liệu cũ" line. Each test here fails on the code before the fix
// (fb40956): a stored overview of another day was painted as today's, and
// nothing reloaded on a return to home, a resume or a day change.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/core/app_route_observer.dart';
import 'package:viendongedu2_flutter/data/student_home_repository.dart';
import 'package:viendongedu2_flutter/data/teacher_home_repository.dart';
import 'package:viendongedu2_flutter/features/student_home/must_read_gate.dart';
import 'package:viendongedu2_flutter/features/student_home/student_home_view_model.dart';
import 'package:viendongedu2_flutter/features/teacher_home/teacher_home_view_model.dart';
import 'package:viendongedu2_flutter/features/work_home/work_home_screen.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/models/crm_student_schedule.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_teacher_api.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

// Sunday 29/11 and Monday 30/11/2026, Vietnam wall time.
const _yesterday = '2026-11-29';
const _todayIso = '2026-11-30';

CrmTeacherOverview _ov(String day, String subject) =>
    CrmTeacherOverview.fromJson({
      'teacher': {
        'teacher_id': 'T-TEST-1',
        'teacher_code': 'TESTGV01',
        'name': 'Giảng Viên Thử Nghiệm',
        'type': 'gvch',
      },
      'today_date': day,
      'today_sessions': [
        {
          'lmhid': '9001',
          'lmhma': 'TN-01',
          'mhten': subject,
          'phongten': 'P.101',
          'thoigianbd': '07:30',
          'thoigiankt': '${day}T09:30:00',
        },
      ],
    });

final _old = _ov(_yesterday, 'Môn hôm qua');
final _new = _ov(_todayIso, 'Môn hôm nay');
final _savedYesterday = DateTime.utc(2026, 11, 29, 9); // 16:00 in Vietnam

class _TeacherRepo extends TeacherHomeRepository {
  Future<CachedOverview> Function(
    void Function(CrmTeacherOverview, DateTime)? onStored,
  )
  overviewFn = (_) async => (data: _new, savedAt: DateTime.now(), fresh: true);
  int calls = 0;

  @override
  Future<CachedOverview> overview({
    void Function(CrmTeacherOverview, DateTime)? onStored,
  }) {
    calls++;
    return overviewFn(onStored);
  }

  @override
  Future<int> unreadCount() async => 0;
  @override
  String get teacherId => 'T-TEST-1';
  @override
  String? get fullName => 'Giảng Viên Thử Nghiệm';
  @override
  String? get teacherCode => 'TESTGV01';
  @override
  bool get hasEms => false;
}

/// Offline: the stored copy first, then the same copy as `fresh: false`.
Future<CachedOverview> _offline(
  void Function(CrmTeacherOverview, DateTime)? onStored,
) async {
  onStored?.call(_old, _savedYesterday);
  return (data: _old, savedAt: _savedYesterday, fresh: false);
}

List<String> _subjects(TeacherHomeViewModel vm) =>
    vm.todayClasses.map((c) => '${c['mhten']}').toList();

void main() {
  group('teacher home view model', () {
    late _TeacherRepo repo;
    late DateTime clock;

    TeacherHomeViewModel make({Duration? tick}) => TeacherHomeViewModel(
      repo,
      pace: (_, {required windowMs}) => Duration.zero,
      delay: (_) async {},
      now: () => clock,
      tickEvery: tick,
    );

    setUp(() {
      repo = _TeacherRepo();
      clock = DateTime(2026, 11, 30, 6);
    });

    test(
      'a cached overview dated yesterday is never painted as today\'s',
      () async {
        late TeacherHomeViewModel vm;
        List<String>? whileStored;
        bool? loadingWhileStored;
        repo.overviewFn = (onStored) async {
          onStored!(_old, _savedYesterday);
          whileStored = _subjects(vm);
          loadingWhileStored = vm.scheduleLoading;
          return (data: _new, savedAt: DateTime.now(), fresh: true);
        };
        vm = make();
        await vm.loadOverview();

        expect(whileStored, isEmpty);
        expect(loadingWhileStored, isTrue);
        expect(_subjects(vm), ['Môn hôm nay']);
        expect(vm.todayListIsOtherDay, isFalse);
        expect(vm.upNext.entry?.subject, 'Môn hôm nay');
        vm.dispose();
      },
    );

    test(
      'offline with a stale cache: marked with its date, no next class',
      () async {
        repo.overviewFn = _offline;
        final vm = make();
        await vm.loadOverview();

        expect(vm.scheduleLoading, isFalse);
        expect(vm.todayListIsOtherDay, isTrue);
        expect(vm.todayListDay, DateTime(2026, 11, 29));
        expect(vm.scheduleStaleAt, _savedYesterday);
        expect(vm.upNext.entry, isNull);
        vm.dispose();
      },
    );

    test(
      'a stored copy of today (no today_date, older server) still paints',
      () async {
        final savedToday = DateTime.utc(2026, 11, 29, 23); // 06:00 30/11 VN
        late TeacherHomeViewModel vm;
        List<String>? whileStored;
        repo.overviewFn = (onStored) async {
          onStored!(
            CrmTeacherOverview.fromJson({
              'teacher': {'teacher_id': 'T-TEST-1'},
              'today_sessions': [
                {'mhten': 'Môn đã lưu', 'thoigianbd': '07:30'},
              ],
            }),
            savedToday,
          );
          whileStored = _subjects(vm);
          return (data: _new, savedAt: DateTime.now(), fresh: true);
        };
        vm = make();
        await vm.loadOverview();
        expect(whileStored, ['Môn đã lưu']);
        vm.dispose();
      },
    );

    testWidgets('day change while open: the clock tick drops yesterday and '
        'reloads', (t) async {
      {
        clock = DateTime(2026, 11, 29, 23, 58);
        repo.overviewFn = (_) async =>
            (data: _old, savedAt: DateTime.now(), fresh: true);
        final vm = make(tick: const Duration(minutes: 1));
        vm.startClock();
        await vm.loadOverview();
        expect(_subjects(vm), ['Môn hôm qua']);
        expect(vm.todayListIsOtherDay, isFalse);

        repo.overviewFn = (_) async =>
            (data: _new, savedAt: DateTime.now(), fresh: true);
        final before = repo.calls;
        clock = DateTime(2026, 11, 30, 0, 1);
        // Past midnight, before the tick: never shown as today's.
        expect(vm.todayListIsOtherDay, isTrue);
        expect(vm.upNext.entry, isNull);
        await t.pump(const Duration(minutes: 1));
        await t.pump();
        expect(repo.calls, before + 1);
        expect(_subjects(vm), ['Môn hôm nay']);
        vm.dispose();
      }
    });

    test(
      'a today_date that is not a plain YYYY-MM-DD is not trusted',
      () async {
        // A timestamp whose first ten characters are yesterday's UTC date.
        final ts = CrmTeacherOverview.fromJson({
          'teacher': {'teacher_id': 'T-TEST-1'},
          'today_date': '2026-11-29T17:00:00.000Z',
          'today_sessions': [
            {'mhten': 'Môn hôm nay', 'thoigianbd': '07:30'},
          ],
        });
        repo.overviewFn = (_) async =>
            (data: ts, savedAt: DateTime.now(), fresh: true);
        final vm = make();
        await vm.loadOverview();
        expect(vm.todayListIsOtherDay, isFalse); // fresh answer: today's
        expect(vm.checkDay(), isFalse); // no endless reload
        expect(vm.upNext.entry?.subject, 'Môn hôm nay');

        // A stored copy with such a value is dated by when it was saved.
        late TeacherHomeViewModel vm2;
        List<String>? whileStored;
        repo.overviewFn = (onStored) async {
          onStored!(ts, _savedYesterday);
          whileStored = _subjects(vm2);
          return (data: _new, savedAt: DateTime.now(), fresh: true);
        };
        vm2 = make();
        await vm2.loadOverview();
        expect(whileStored, isEmpty);
        vm.dispose();
        vm2.dispose();
      },
    );

    test('offline retry keeps the marked old list on screen', () async {
      repo.overviewFn = _offline;
      final vm = make();
      await vm.loadOverview();
      expect(vm.todayListIsOtherDay, isTrue);

      final gate = Completer<CachedOverview>();
      repo.overviewFn = (_) => gate.future;
      final retry = vm.loadOverview();
      expect(vm.scheduleLoading, isFalse); // no skeleton
      expect(_subjects(vm), ['Môn hôm qua']);
      expect(vm.todayListIsOtherDay, isTrue); // still marked, never today's
      expect(vm.upNext.entry, isNull);
      expect(vm.checkDay(), isFalse); // one reload at a time
      gate.complete((data: _new, savedAt: DateTime.now(), fresh: true));
      await retry;
      expect(_subjects(vm), ['Môn hôm nay']);
      vm.dispose();
    });

    test(
      'checkDay does nothing on a today list and is rate-limited offline',
      () async {
        final vm = make();
        await vm.loadOverview();
        expect(vm.checkDay(), isFalse);

        repo.overviewFn = _offline;
        clock = DateTime(2026, 12, 1, 7);
        expect(vm.checkDay(), isTrue);
        await Future<void>.delayed(Duration.zero);
        expect(vm.todayListIsOtherDay, isTrue);
        expect(vm.checkDay(), isFalse); // offline: not again within 30 s
        vm.dispose();
      },
    );
  });

  group('teacher home screen', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      EmsApiService.client = MockClient(
        (req) async => http.Response.bytes(
          utf8.encode(jsonEncode({'counts': {}, 'can': {}, 'data': []})),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      AppSession.instance
        ..emsToken = 'tok'
        ..role = CrmRole.teacher
        ..userId = 'u1'
        ..teacherId = 'T-TEST-1'
        ..isStaff = false;
    });
    tearDown(() {
      EmsApiService.client = http.Client();
      AppSession.instance
        ..emsToken = null
        ..role = null
        ..userId = null
        ..teacherId = null;
    });

    testWidgets('resume on a sub-screen after midnight (still offline), then '
        'back to home: today\'s list, never yesterday\'s', (t) async {
      final repo = _TeacherRepo()
        ..overviewFn = (_) async =>
            (data: _old, savedAt: DateTime.now(), fresh: true);
      var clock = DateTime(2026, 11, 29, 6);
      final vm = TeacherHomeViewModel(
        repo,
        pace: (_, {required windowMs}) => Duration.zero,
        delay: (_) async {},
        now: () => clock,
        tickEvery: null,
      );
      addTearDown(vm.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: VdTheme.light(),
          navigatorObservers: [appRouteObserver],
          home: WorkHomeScreen(teacherViewModel: vm),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('Môn hôm qua'), findsOneWidget); // its own day

      // Overnight on a sub-screen (Điểm danh).
      final nav = Navigator.of(t.element(find.byType(WorkHomeScreen)));
      unawaited(
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Điểm danh')),
          ),
        ),
      );
      await t.pumpAndSettle();

      // Wakes after midnight while the network is not back yet.
      clock = DateTime(2026, 11, 30, 6);
      repo.overviewFn = _offline;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump(const Duration(milliseconds: 50));

      // The network is back; the teacher backs out to home.
      repo.overviewFn = (_) async =>
          (data: _new, savedAt: DateTime.now(), fresh: true);
      nav.pop();
      await t.pumpAndSettle();

      expect(find.text('Môn hôm qua'), findsNothing);
      expect(find.text('Môn hôm nay'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('offline with yesterday\'s copy: the focus card says so', (
      t,
    ) async {
      final repo = _TeacherRepo()..overviewFn = _offline;
      final vm = TeacherHomeViewModel(
        repo,
        pace: (_, {required windowMs}) => Duration.zero,
        delay: (_) async {},
        now: () => DateTime(2026, 11, 30, 6),
        tickEvery: null,
      );
      addTearDown(vm.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: VdTheme.light(),
          navigatorObservers: [appRouteObserver],
          home: WorkHomeScreen(teacherViewModel: vm),
        ),
      );
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('Môn hôm qua'), findsNothing);
      expect(
        find.text(
          'Chưa tải được lịch dạy hôm nay (lịch đang lưu là ngày 29/11 — '
          'dữ liệu cũ)',
        ),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  });

  group('student home view model', () {
    testWidgets('the day turns while open: today\'s classes from the same '
        'read, then a reload', (t) async {
      {
        var clock = DateTime(2026, 11, 29, 23, 58); // Sunday
        final repo = _StudentRepo();
        final vm = StudentHomeViewModel(
          repo,
          gate: MustReadGate(),
          delay: (_) async {},
          now: () => clock,
          tickEvery: const Duration(minutes: 1),
        );
        vm.startClock();
        await vm.loadTodaySchedule();
        expect(vm.todayClasses.map((c) => c.subjectName), ['Môn Chủ nhật']);

        clock = DateTime(2026, 11, 30, 0, 1); // Monday
        expect(vm.todayClasses.map((c) => c.subjectName), ['Môn thứ Hai']);
        final before = repo.calls;
        await t.pump(const Duration(minutes: 1));
        await t.pump();
        expect(repo.calls, before + 1);
        vm.dispose();
      }
    });

    test('the default clock is Vietnam\'s, not the phone\'s zone', () {
      final vm = StudentHomeViewModel(
        _StudentRepo(),
        gate: MustReadGate(),
        tickEvery: null,
      );
      final vn = DateTime.now().toUtc().add(const Duration(hours: 7));
      expect(vm.now.day, vn.day);
      expect(vm.now.hour, vn.hour);
      vm.dispose();
    });
  });
}

class _StudentRepo extends StudentHomeRepository {
  int calls = 0;
  @override
  Future<CachedScheduleView> schedule({
    void Function(CrmStudentScheduleView, DateTime)? onStored,
  }) async {
    calls++;
    return (
      data: const CrmStudentScheduleView(
        schedule: [
          CrmScheduleItem(
            subjectName: 'Môn Chủ nhật',
            dayCode: 'CN',
            startTime: '07:30',
          ),
          CrmScheduleItem(
            subjectName: 'Môn thứ Hai',
            dayCode: '2',
            startTime: '07:30',
          ),
        ],
        chuaCoLich: [],
      ),
      savedAt: DateTime.now(),
      fresh: true,
    );
  }

  @override
  String? get fullName => 'Học Viên Thử Nghiệm';
  @override
  String? get mssv => 'TEST260001';
  @override
  bool get hasEms => false;
}
