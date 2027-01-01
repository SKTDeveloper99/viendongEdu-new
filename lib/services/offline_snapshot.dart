import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_session.dart';

/// A small, account-scoped disk snapshot for read-only home and help screens.
/// The server remains authoritative. Callers must label snapshots as old and
/// refresh them when a connection is available.
class OfflineSnapshot {
  OfflineSnapshot._();

  static String? get _scope {
    final session = AppSession.instance;
    final id = session.isGiangVien ? session.teacherId : session.mssv;
    if (!session.hasEms || id == null || id.isEmpty) return null;
    return base64Url.encode(utf8.encode('${session.role}:$id'));
  }

  /// Typed-text drafts also cover office accounts, which have neither a
  /// teacher id nor an MSSV and keep no other snapshot.
  static String? get _draftScope {
    final session = AppSession.instance;
    final own = _scope;
    final id = session.userId;
    if (own != null || !session.hasEms || !session.isStaff) return own;
    if (id == null || id.isEmpty) return null;
    return base64Url.encode(utf8.encode('staff:$id'));
  }

  static Future<void> saveDraft(String resource, Object data) =>
      save(resource, data, draft: true);

  static Future<OfflineValue?> loadDraft(String resource) =>
      load(resource, draft: true);

  static String? _key(String resource, {bool draft = false}) {
    final scope = draft ? _draftScope : _scope;
    if (scope == null) return null;
    return 'offline_v1_${scope}_${base64Url.encode(utf8.encode(resource))}';
  }

  static Future<void> save(
    String resource,
    Object data, {
    bool draft = false,
  }) async {
    final key = _key(resource, draft: draft);
    if (key == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        key,
        jsonEncode({
          'saved_at': DateTime.now().toUtc().toIso8601String(),
          'data': data,
        }),
      );
    } catch (_) {
      // Disk storage must never turn a successful server read into a failure.
    }
  }

  static Future<OfflineValue?> load(
    String resource, {
    bool draft = false,
  }) async {
    final key = _key(resource, draft: draft);
    if (key == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = DateTime.tryParse(map['saved_at']?.toString() ?? '');
      if (savedAt == null) return null;
      return OfflineValue(map['data'], savedAt.toLocal());
    } catch (_) {
      return null;
    }
  }

  /// A denied read invalidates its old copy without changing other resources.
  static Future<void> remove(String resource) async {
    final key = _key(resource);
    if (key == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } catch (_) {
      // Keep the original access error visible even if storage fails.
    }
  }

  /// Queued T-28 teaching reports: work made offline and not yet sent. Like
  /// attendance drafts it stays account-scoped through sign-out and an
  /// expired session, so it is sent once the same person signs in again
  /// (before, an expired token silently dropped reports shown "CHƯA GỬI").
  static const teachingReportQueue = 'teaching_report_queue';

  /// Call before clearing the session so another account cannot inherit data.
  /// Every snapshot of the account goes, except [teachingReportQueue].
  static Future<void> clearCurrentAccount() async {
    final scope = _draftScope;
    if (scope == null) return;
    final kept = _key(teachingReportQueue);
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys().where(
        (key) => key.startsWith('offline_v1_${scope}_') && key != kept,
      )) {
        await prefs.remove(key);
      }
    } catch (_) {
      // A storage failure must not prevent the account from signing out.
    }
  }
}

class OfflineValue {
  final dynamic data;
  final DateTime savedAt;
  const OfflineValue(this.data, this.savedAt);
}
