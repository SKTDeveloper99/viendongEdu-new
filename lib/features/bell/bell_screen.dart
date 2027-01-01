import 'package:flutter/material.dart';

import '../../core/crm_web/crm_web_target.dart';
import '../../services/crm_session_guard.dart';
import '../../services/crm_api_service.dart';
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import '../common/load_error.dart';
import '../work/piece_screen.dart';
import '../work/work_api.dart';
import '../work_home/app_me_api.dart';
import 'bell_api.dart';
import '../nhom/nhom_screens.dart';
import '../notices/notice_screens.dart';
import '../student_support/support_request_screen.dart';
import '../../components/open_item.dart';
import '../../components/vd_loader.dart';
import '../../services/work_push_route.dart';
import '../chat_board/chat_board_thread_screen.dart';

/// The bell for office accounts and teachers with office duties (Overlord
/// slice): `GET /v1/notifications?work=1` (work bells only; system rows stay
/// on the server, untouched). A bell about a piece opens that piece natively.
class BellScreen extends StatefulWidget {
  const BellScreen({super.key});

  @override
  State<BellScreen> createState() => _BellScreenState();
}

class _BellScreenState extends State<BellScreen> {
  List<Map<String, dynamic>>? _rows;

  /// The same number the home shows: /auth/app/me counts.bell_work_unread.
  int? _unread;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await BellApi.workRows();
      try {
        final me = await AppMeApi.me();
        _unread = asInt((me['counts'] as Map?)?['bell_work_unread']);
      } catch (_) {}
      if (mounted) {
        setState(() {
          _rows = rows;
          _error = null;
        });
      }
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      if (_rows == null) {
        setState(() => _error = e.message);
      } else {
        showErrorSnack(context, e.message);
      }
    }
  }

  bool get _hasUnread =>
      (_unread ?? 0) > 0 ||
      (_rows ?? const []).any((n) => n['read_at'] == null);

  Future<void> _readAll() async {
    try {
      await BellApi.markAllRead();
    } on EmsException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        handleCrmAuthError(context, e);
        return;
      }
      showErrorSnack(context, e.message);
      return;
    }
    if (!mounted) return;
    showSuccessSnack(context, 'Đã đánh dấu đã đọc');
    await _load();
    if (!mounted) return;
    // The server is the truth, but show the result at once if the reload
    // could not reach the badge.
    setState(() {
      _unread = 0;
      for (final n in _rows ?? const <Map<String, dynamic>>[]) {
        n['read_at'] ??= DateTime.now().toIso8601String();
      }
    });
  }

  Future<void> _open(Map<String, dynamic> n) async {
    if (n['read_at'] == null) {
      BellApi.markRead('${n['kind']}', '${n['id']}');
      setState(() {
        n['read_at'] = DateTime.now().toIso8601String();
        if (_unread != null && _unread! > 0) _unread = _unread! - 1;
      });
    }
    final p = (n['payload'] as Map?) ?? const {};
    final taskId = p['task_id']?.toString();
    final spaceId = p['space_id']?.toString();
    final noticeId = p['notice_id']?.toString();
    final supportId = _supportId(p);
    final chatId = chatBoardPushId({...n, ...p});
    Widget? to;
    if (taskId != null && taskId.isNotEmpty) {
      to = PieceScreen(taskId: taskId);
    } else if (spaceId != null && spaceId.isNotEmpty) {
      to = NhomScreen(spaceId: spaceId, name: 'Nhóm');
    } else if (noticeId != null && noticeId.isNotEmpty) {
      to = NoticeDetailScreen(id: noticeId);
    } else if (supportId != null) {
      // Already open under this bell: never a second copy.
      if (OpenItem.refreshInstead('/student_support/$supportId')) return;
      to = SupportRequestScreen(requestId: supportId);
    } else if (chatId != null) {
      if (OpenItem.refreshInstead('/chat_board/$chatId')) return;
      to = ChatBoardThreadScreen(conversationId: chatId);
    } else if (_isCaseBell(p)) {
      // "Câu trả lời chờ duyệt" and the daily digest say "Vào Sinh viên
      // quan tâm": open that Viva page instead of nothing.
      await Navigator.pushNamed(context, const CrmTarget.students().routeName);
      return;
    }
    if (to != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => to!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final rows = _rows;
    return Scaffold(
      backgroundColor: vd.bg,
      appBar: AppBar(
        title: Text(
          _unread == null || _unread == 0
              ? 'Thông báo'
              : 'Thông báo · $_unread chưa đọc',
        ),
        actions: [
          if (_hasUnread)
            TextButton(
              onPressed: _readAll,
              style: TextButton.styleFrom(foregroundColor: vd.onHeader),
              child: const Text('Đọc hết'),
            ),
        ],
      ),
      body: _error != null
          ? LoadError(
              message: _error!,
              onRetry: () {
                setState(() => _error = null);
                _load();
              },
            )
          : rows == null
          ? const Center(child: VdLoader())
          : RefreshIndicator(
              onRefresh: _load,
              child: rows.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        Center(child: Text('Chưa có thông báo việc nào.')),
                      ],
                    )
                  : ListView.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: vd.hairline),
                      itemBuilder: (_, i) {
                        final n = rows[i];
                        final unread = n['read_at'] == null;
                        final pl = (n['payload'] as Map?) ?? const {};
                        final notice = n['category'] == 'notice';
                        final hasPiece =
                            pl['task_id'] != null ||
                            pl['space_id'] != null ||
                            pl['notice_id'] != null ||
                            _supportId(pl) != null ||
                            chatBoardPushId({...n, ...pl}) != null ||
                            _isCaseBell(pl);
                        return ListTile(
                          onTap: () => _open(n),
                          leading: Icon(
                            notice
                                ? Icons.campaign_outlined
                                : hasPiece
                                ? Icons.task_alt
                                : Icons.notifications_none,
                            color: unread ? vd.primary : vd.inkFaint,
                          ),
                          title: Text(
                            '${n['title'] ?? ''}',
                            style: TextStyle(
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                          subtitle: Text(
                            // A Nhóm post comes from the web's rich editor
                            // (`<!--task-rich-v1-->` + HTML): words only.
                            '${plainDescription(n['body'])}\n${whenLabel(n['created_at'])}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          trailing: hasPiece
                              ? const Icon(Icons.chevron_right)
                              : null,
                        );
                      },
                    ),
            ),
    );
  }
}

/// Student-care bells (server `lib/students/case-notify.js`, `case-digest.js`)
/// carry `case_id` / `case_ids` and no task, group or notice.
bool _isCaseBell(Map p) => p['case_id'] != null || p['case_ids'] != null;

/// Support request bells (server `repositories/student-support-repo.js`).
String? _supportId(Map p) {
  if (p['route'] != 'student-support') return null;
  final id = p['request_id']?.toString() ?? '';
  return id.isEmpty ? null : id;
}
