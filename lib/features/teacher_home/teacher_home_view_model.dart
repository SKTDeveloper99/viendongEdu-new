import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/teacher_home_repository.dart';
import '../../core/default_semester.dart';
import '../../core/school_calendar.dart';
import '../../models/crm_student_schedule.dart' show dayCodeForWeekday;
import '../../models/crm_teacher_class.dart';
import '../../models/crm_teacher_profile.dart';
import '../../services/crm_teacher_api.dart';
import '../../core/schedule/next_up.dart';
import '../../services/crm_api_service.dart';
import '../../services/startup_pace.dart';
import 'next_up.dart' as next_up;

/// State of the teacher home: today's sessions, the "Cơ hữu" profile flag and
/// the unread bell.
///
/// Start-up pacing (unchanged): the first overview load waits
/// `StartupPace.forAccount(id, windowMs: 900)`; the unread count waits
/// 1200 ms + `StartupPace.forAccount(id, windowMs: 1400)`. Both the pacing
/// function and the delay are injectable so tests can zero them.
class TeacherHomeViewModel extends ChangeNotifier {
  final TeacherHomeRepository _repository;
  final Duration Function(String account, {required int windowMs}) _pace;
  final Future<void> Function(Duration) _delay;
  final DateTime Function() _now;
  final Duration? _tickEvery;
  Timer? _ticker;

  /// [tickEvery] is how often the "Tiếp theo" countdown text refreshes
  /// (default 1 minute); pass null to run no timer (tests).
  TeacherHomeViewModel(
    this._repository, {
    Duration Function(String account, {required int windowMs})? pace,
    Future<void> Function(Duration)? delay,
    DateTime Function()? now,
    Duration? tickEvery = const Duration(minutes: 1),
  }) : _pace = pace ?? StartupPace.forAccount,
       _delay = delay ?? Future<void>.delayed,
       _now = now ?? (() => SchoolCalendar().now),
       _tickEvery = tickEvery;

  List<Map<String, dynamic>> _todayClasses = [];
  bool _scheduleLoading = true;
  bool _scheduleFailed = false;
  DateTime? _scheduleStaleAt;
  int _unreadCount = 0;
  bool _unreadFailed = false;
  CrmTeacherProfile? _profile;
  Object? _authError;
  bool _disposed = false;

  // Week strip: weekly pattern of the current semester (from the overview),
  // and the day the list below is showing (null = today).
  List<CrmScheduleSlot> _weeklySlots = [];
  List<({String ngay, String tgBatDau})>? _sessionStarts;
  CrmSemester? _currentSemesterRow;
  DateTime? _selectedDay;
  List<Map<String, dynamic>> _dayClasses = [];
  bool _dayLoading = false;
  bool _dayFailed = false;
  int _dayRequest = 0;

  /// Vietnam date (YYYY-MM-DD) the list in [todayClasses] belongs to: the
  /// overview's `today_date`, else the day it was fetched or stored. Null
  /// while nothing is loaded.
  String? _listDate;
  DateTime? _lastDayReload;
  bool _overviewInFlight = false;

  List<Map<String, dynamic>> get todayClasses => _todayClasses;
  bool get scheduleLoading => _scheduleLoading;

  /// Today in Vietnam as YYYY-MM-DD (from the school clock).
  String get todayIso => SchoolCalendar.isoDate(today);

  /// True when the list under "hôm nay" is another day's: only an offline
  /// stored copy (or a server answer from just before midnight). The home
  /// then marks it with its own date and never treats it as today's.
  bool get todayListIsOtherDay => _listDate != null && _listDate != todayIso;

  /// The day the shown "today" list really is (null while nothing loaded).
  DateTime? get todayListDay => parseSemesterDate(_listDate);
  bool get scheduleFailed => _scheduleFailed;

  static DateTime _dateOnly(DateTime d) => SchoolCalendar.dateOnly(d);

  DateTime get today => _dateOnly(_now());

  /// The day whose sessions the list shows.
  DateTime get selectedDay => _selectedDay ?? today;
  bool get viewingToday => _selectedDay == null || _selectedDay == today;

  /// Sessions for [selectedDay]: today's overview list, or the fetched day.
  List<Map<String, dynamic>> get shownClasses =>
      viewingToday ? _todayClasses : _dayClasses;
  bool get shownLoading => viewingToday ? _scheduleLoading : _dayLoading;
  bool get shownFailed => viewingToday ? _scheduleFailed : _dayFailed;

  /// Start times ("HH:MM") of the teaching sessions on [day], max 3 (dots):
  /// the dated meetings when the server sends them. Otherwise the weekly
  /// pattern of the current semester, empty outside the semester's date range.
  List<String> dotStartsFor(DateTime day) {
    final dated = _sessionStarts;
    if (dated != null) {
      final iso = SchoolCalendar.isoDate(day);
      final starts = [
        for (final s in dated)
          if (s.ngay == iso) s.tgBatDau,
      ]..sort();
      return starts.take(3).toList();
    }
    final sem = _currentSemesterRow;
    final d = _dateOnly(day);
    final from = parseSemesterDate(sem?.ngayBatDau);
    final to = parseSemesterDate(sem?.ngayKetThuc);
    if (from != null && d.isBefore(from)) return const [];
    if (to != null && d.isAfter(to)) return const [];
    final code = dayCodeForWeekday(d.weekday);
    final starts =
        _weeklySlots
            .where((s) => s.ngayMa?.trim() == code)
            .map((s) => s.tgBatDau ?? '')
            .toList()
          ..sort();
    return starts.take(3).toList();
  }

  /// Taps on the week strip. Today returns to the overview list; any other
  /// day fetches `GET /me/schedule?date=` (only for that tapped day).
  Future<void> selectDay(DateTime day) async {
    final d = _dateOnly(day);
    if (d == today) {
      _selectedDay = null;
      _dayRequest++;
      _dayLoading = false;
      notifyListeners();
      return;
    }
    _selectedDay = d;
    await _loadDay(d);
  }

  Future<void> reloadSelectedDay() async {
    final d = _selectedDay;
    if (d != null) await _loadDay(d);
  }

  Future<void> _loadDay(DateTime d) async {
    final req = ++_dayRequest;
    _dayLoading = true;
    _dayFailed = false;
    _dayClasses = [];
    notifyListeners();
    try {
      final r = await _repository.scheduleForDate(SchoolCalendar.isoDate(d));
      if (_disposed || req != _dayRequest) return;
      _dayClasses = r.map((s) => s.toJson()).toList();
    } catch (e) {
      if (_disposed || req != _dayRequest) return;
      if (e is EmsException && e.statusCode == 401) {
        _authError = e;
      } else {
        _dayFailed = true;
      }
    }
    _dayLoading = false;
    notifyListeners();
  }

  /// The day an overview's `today_sessions` are for: its `today_date`, else
  /// (an older server) the Vietnam day it was fetched or stored.
  static String _dayOf(CrmTeacherOverview o, DateTime at) =>
      _plainDay(o.todayDate) ?? SchoolCalendar(clock: () => at).todayIso;

  static final _ymd = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// `today_date` only as a plain YYYY-MM-DD; anything else (a timestamp, a
  /// malformed value) is not trusted as a day.
  static String? _plainDay(String? raw) {
    final d = raw?.trim() ?? '';
    return _ymd.hasMatch(d) ? d : null;
  }

  /// Profile and the weekly pattern hold for any day; the "today" list only
  /// for its own day. [listToo] false keeps the list as it is (loading).
  void _applyOverview(CrmTeacherOverview o, String day, {bool listToo = true}) {
    _profile = o.teacher;
    if (listToo) {
      _todayClasses = o.todaySessions.map((s) => s.toJson()).toList();
      _listDate = day;
    }
    _weeklySlots = o.semesterSlots;
    _sessionStarts = o.semesterSessionStarts;
    CrmSemester? cur;
    for (final s in o.semesters) {
      if (s.ma == o.currentSemester) cur = s;
    }
    _currentSemesterRow = cur;
  }

  /// Set when the shown schedule is a stored copy (refresh failed).
  DateTime? get scheduleStaleAt => _scheduleStaleAt;
  int get unreadCount => _unreadCount;
  bool get unreadFailed => _unreadFailed;

  /// CRM profile; only needed for the "Cơ hữu" badge (`teachers.type ==
  /// 'gvch'`, see CLAUDE.md "Known state").
  CrmTeacherProfile? get profile => _profile;

  /// Name / code come straight from the login session (no network).
  String get displayName {
    final name = _repository.fullName;
    return (name != null && name.isNotEmpty) ? name : '–';
  }

  String get teacherCode => _repository.teacherCode ?? '–';

  /// True when the overview request failed with HTTP 401; the view reacts by
  /// calling `handleCrmAuthError` with [authError].
  bool get unauthorized => _authError != null;
  Object? get authError => _authError;

  /// Vietnam school wall time (or the injected school clock in tests).
  DateTime get now => _now();

  /// "Tiếp theo" card state for [now]; display-only from the loaded sessions.
  /// Another day's list never gives a "next" class for today.
  NextUp get upNext => next_up.nextUp(
    todayListIsOtherDay ? const <Map<String, dynamic>>[] : _todayClasses,
    _now(),
  );

  /// Owner 2026-11-26: a teacher saw yesterday's classes as today's (app
  /// left open overnight on a sub-screen, then back to home). Called on
  /// return to home from any screen, on every app resume and on the clock
  /// tick: when the shown list is not today's (Vietnam), drop it and reload.
  /// [minGap] keeps an offline phone from asking more than that often.
  /// Returns true when it started a reload.
  bool checkDay({Duration minGap = const Duration(seconds: 30)}) {
    if (_disposed || _overviewInFlight || !todayListIsOtherDay) return false;
    final t = DateTime.now();
    final last = _lastDayReload;
    if (last != null && t.difference(last).abs() < minGap) return false;
    _lastDayReload = t;
    unawaited(loadOverview());
    return true;
  }

  /// Starts the once-a-minute countdown refresh (idempotent).
  void startClock() {
    final every = _tickEvery;
    if (every == null || _ticker != null || _disposed) return;
    _ticker = Timer.periodic(every, (_) {
      if (_disposed) return;
      // The day turned while the app was open: today's list again.
      checkDay(minGap: const Duration(minutes: 5));
      notifyListeners();
    });
  }

  void stopClock() {
    _ticker?.cancel();
    _ticker = null;
  }

  /// Screen start-up: overview after its pace, unread count after its own.
  void start() {
    startClock();
    _loadFirstOverview();
    _startUnread();
  }

  Future<void> _startUnread() async {
    final id = _repository.teacherId;
    await _delay(
      const Duration(milliseconds: 1200) + _pace(id, windowMs: 1400),
    );
    if (_disposed) return;
    await loadUnreadCount();
  }

  Future<void> _loadFirstOverview() async {
    final id = _repository.teacherId;
    await _delay(_pace(id, windowMs: 900));
    if (!_disposed) await loadOverview();
  }

  // Số chưa đọc = CRM `/teacher/notifications/unread-count` (thay
  // backend Vercel “noti-backend-eight” (đã gỡ), bot A5, 2026-09-25).
  Future<void> loadUnreadCount() async {
    if (!_repository.hasEms) return;
    try {
      final count = await _repository.unreadCount();
      if (_disposed) return;
      _unreadCount = count;
      _unreadFailed = false;
      notifyListeners();
    } catch (e) {
      if (_disposed) return;
      if (e is EmsException && e.statusCode == 401) _authError = e;
      _unreadFailed = true;
      notifyListeners();
    }
  }

  Future<void> loadOverview() async {
    if (!_disposed) {
      // Another day's list stays on screen, marked with its date and
      // "dữ liệu cũ" (never as today's, never a next class), while today's
      // loads: an offline retry does not blank it into a skeleton.
      if (!todayListIsOtherDay) _scheduleLoading = true;
      notifyListeners();
    }
    _overviewInFlight = true;
    try {
      // Một lời gọi CRM duy nhất: hồ sơ + lịch dạy hôm nay + tóm tắt học kỳ
      // (`GET /api/teacher/me/overview`) — thay cho IMS `giangvien/tkbtheongay`.
      final r = await _repository.overview(
        onStored: (o, at) {
          if (_disposed) return;
          final day = _dayOf(o, at);
          // A stored copy from another day is never painted as today's:
          // the list stays loading until the answer (or the offline copy,
          // marked with its date) comes.
          if (day != todayIso) {
            _applyOverview(o, day, listToo: false);
            notifyListeners();
            return;
          }
          _scheduleStaleAt = at;
          _applyOverview(o, day);
          _scheduleLoading = false;
          notifyListeners();
        },
      );
      if (_disposed) return;
      _scheduleStaleAt = r.fresh ? null : r.savedAt;
      // A fresh answer without a usable today_date (older server) is today's.
      _applyOverview(
        r.data,
        r.fresh && _plainDay(r.data.todayDate) == null
            ? todayIso
            : _dayOf(r.data, r.savedAt),
      );
      _scheduleFailed = false;
      _scheduleLoading = false;
      notifyListeners();
    } catch (e) {
      if (_disposed) return;
      if (e is EmsException && e.statusCode == 401) {
        _authError = e;
        notifyListeners();
        return;
      }
      _todayClasses = [];
      _listDate = null;
      _scheduleFailed = true;
      _scheduleLoading = false;
      notifyListeners();
    } finally {
      _overviewInFlight = false;
    }
  }

  Future<void> logout() => _repository.clearSession();

  @override
  void dispose() {
    _disposed = true;
    stopClock();
    super.dispose();
  }
}
