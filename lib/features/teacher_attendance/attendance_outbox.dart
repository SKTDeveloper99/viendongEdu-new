import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../data/teacher_attendance_repository.dart';
import '../../data/teaching_report_repository.dart';
import '../../services/app_session.dart';
import '../../services/ems_api_service.dart';
import '../../services/ems_attendance_cache.dart';
import 'attendance_sender.dart';
import 'draft_merge.dart';

/// App-wide drainer of queued teacher attendance drafts. Sends them without
/// the roster screen: on resume, when connectivity returns, and every
/// [interval] while in the foreground. Sequential, one draft at a time.
class AttendanceOutbox with WidgetsBindingObserver {
  AttendanceOutbox({
    this.repository = const TeacherAttendanceRepository(),
    this.reports = const TeachingReportRepository(),
    this.interval = const Duration(seconds: 30),
    bool Function()? isEligible,
    Stream<List<ConnectivityResult>>? connectivity,
    Future<Map<String, String>> Function()? loadRefused,
    Future<void> Function(String draftKey, String? reason)? setRefused,
  }) : _isEligible = isEligible ?? (() => AppSession.instance.isGiangVien),
       _connectivity = connectivity,
       _loadRefused = loadRefused ?? EmsAttendanceCache.loadRefused,
       _setRefused = setRefused ?? EmsAttendanceCache.setRefused;

  static final AttendanceOutbox instance = AttendanceOutbox();

  final TeacherAttendanceRepository repository;
  final TeachingReportRepository reports;
  final Duration interval;
  final bool Function() _isEligible;
  final Stream<List<ConnectivityResult>>? _connectivity;
  final Future<Map<String, String>> Function() _loadRefused;
  final Future<void> Function(String, String?) _setRefused;

  /// Number of queued drafts of the current account ("N chờ gửi").
  final ValueNotifier<int> pendingCount = ValueNotifier(0);

  /// Drafts the server refused in the background (draftKey → its reason),
  /// shown until the teacher opens the session and it is sent or edited
  /// into a new queue. Before, a refusal only made "N chờ gửi" drop.
  final ValueNotifier<Map<String, String>> refused = ValueNotifier(const {});
  final _finished = StreamController<String>.broadcast();

  /// draftKeys whose queue state changed (sent, unqueued): open screens reload.
  Stream<String> get finished => _finished.stream;

  Timer? _timer;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _started = false;
  bool _draining = false;

  /// Roster fetches refused in a row, per draft (see [_sendOne]).
  final _rosterRefusals = <String, int>{};
  int _generation = 0;

  /// Idempotent. Call when a teacher session is showing.
  void start() {
    if (_started || !_isEligible()) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    AppSession.clearHooks.add(stop);
    _connSub = (_connectivity ?? Connectivity().onConnectivityChanged).listen((
      r,
    ) {
      if (r.any((c) => c != ConnectivityResult.none)) unawaited(drain());
    });
    _startTimer();
    unawaited(drain());
  }

  /// Logout: cancel everything and forget the count.
  void stop() {
    _generation++;
    _started = false;
    _timer?.cancel();
    _timer = null;
    _connSub?.cancel();
    _connSub = null;
    WidgetsBinding.instance.removeObserver(this);
    AppSession.clearHooks.remove(stop);
    pendingCount.value = 0;
    refused.value = const {};
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => unawaited(drain()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_started) return;
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      unawaited(drain());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// Recount without sending (after the screen queues or unqueues a draft).
  Future<void> refreshCount() async {
    if (!_isEligible()) {
      pendingCount.value = 0;
      refused.value = const {};
      return;
    }
    final all = await repository.listDrafts();
    pendingCount.value = all.where((d) => d.draft.queued).length;
    // A refusal shows while its draft is kept and not queued again. It is
    // forgotten only once the draft is gone (sent and cleared): a listing
    // taken while the drainer is mid-send must never erase a fresh one.
    final kept = {for (final d in all) d.draftKey};
    final held = {
      for (final d in all)
        if (!d.draft.queued) d.draftKey,
    };
    final stored = await _loadRefused();
    for (final k in stored.keys.where((k) => !kept.contains(k))) {
      await _setRefused(k, null);
    }
    refused.value = {
      for (final e in stored.entries)
        if (held.contains(e.key)) e.key: e.value,
    };
  }

  /// One sequential pass over the queue. Safe to call at any time.
  Future<void> drain() async {
    if (_draining || !_isEligible()) return;
    _draining = true;
    final gen = _generation;
    try {
      final queued = (await repository.listDrafts())
          .where((d) => d.draft.queued)
          .toList();
      if (gen != _generation) return;
      pendingCount.value = queued.length;
      for (final q in queued) {
        if (gen != _generation) return;
        if (q.draft.session == null) continue; // old draft: screen only
        if (!AttendanceSendLock.tryAcquire(q.draftKey)) continue;
        try {
          if (await _sendOne(q.draftKey, gen) && !_finished.isClosed) {
            _finished.add(q.draftKey);
          }
        } finally {
          AttendanceSendLock.release(q.draftKey);
        }
      }
      if (gen == _generation) await refreshCount();
      // Queued T-28 teaching reports ride the same triggers.
      if (gen == _generation) await reports.drain();
    } catch (_) {
      // Storage/network hiccup: next tick retries.
    } finally {
      _draining = false;
    }
  }

  /// True when the draft's queue state changed (sent or held for review).
  Future<bool> _sendOne(String key, int gen) async {
    // The screen may have changed it since listing.
    final draft = await repository.loadDraft(key);
    final session = draft?.session;
    if (draft == null || !draft.queued || session == null) return false;
    final EmsRoster roster;
    try {
      roster = await repository.roster(session);
    } on EmsException catch (e) {
      // The server refuses the class itself (403 not your class, 404 gone,
      // 422): retrying every 30 s only repeats the refusal in silence. Hold
      // the draft as it is and say why, like a refused send — on the second
      // refusal in a row, so one stray 403/404 (a proxy, a deploy) does not.
      if (!isClientRefusal(e) || gen != _generation) {
        _rosterRefusals.remove(key);
        return false;
      }
      final n = (_rosterRefusals[key] ?? 0) + 1;
      _rosterRefusals[key] = n;
      if (n < 2) return false;
      _rosterRefusals.remove(key);
      await repository.saveDraft(
        key,
        draft.marks,
        draft.notes,
        queued: false,
        students: draft.students,
        session: session,
      );
      await _setRefused(key, e.message);
      return true;
    } catch (_) {
      _rosterRefusals.remove(key);
      return false; // offline / server down: stay queued
    }
    _rosterRefusals.remove(key);
    if (gen != _generation) return false;
    final merged = mergeDraftWithRoster(draft, roster.students);
    final keep = merged.draftToSave;
    if (keep != null) {
      await repository.saveDraft(
        key,
        keep.marks,
        keep.notes,
        queued: false,
        students: keep.students,
        session: session,
      );
      if (gen == _generation) await _setRefused(key, changedOnServer);
      return true;
    }
    try {
      await sendAndVerify(
        repository,
        session,
        merged.marks,
        merged.notes,
        roster.students,
      );
      // The teacher may have edited the open screen while we were sending;
      // never wipe that newer draft.
      final now = await repository.loadDraft(key);
      if (now == null ||
          (mapEquals(now.marks, draft.marks) &&
              mapEquals(now.notes, draft.notes))) {
        await repository.clearDraft(key);
      }
      return true;
    } on EmsPunchConflict catch (e) {
      if (gen != _generation) return false; // signed out meanwhile
      await _unqueue(key, merged, roster, session, e.message);
      return true;
    } on EmsException catch (e) {
      if (!isClientRefusal(e) || gen != _generation) return false;
      await _unqueue(key, merged, roster, session, e.message);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _unqueue(
    String key,
    DraftMergeResult merged,
    EmsRoster roster,
    EmsSession session,
    String reason,
  ) async {
    await repository.saveDraft(
      key,
      merged.marks,
      merged.notes,
      queued: false,
      students: roster.students,
      session: session,
    );
    await _setRefused(key, reason);
  }

  /// Why a queued draft was held without sending: the class list on the
  /// server changed under it (draft_merge).
  static const changedOnServer =
      'Danh sách trên máy chủ đã thay đổi so với bản trên máy. '
      'Mở buổi này để xem lại rồi gửi.';
}
