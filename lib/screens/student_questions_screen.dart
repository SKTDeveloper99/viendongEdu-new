import 'package:flutter/material.dart';

import '../components/open_item.dart';
import '../components/question_message_bubble.dart';
import '../data/tiep_nhan_repository.dart';
import '../features/tiep_nhan/tiep_nhan_models.dart';
import '../features/tiep_nhan/tiep_nhan_open_screen.dart';
import '../features/tiep_nhan_chat/widgets/question_groups.dart';
import '../components/support_status_strip.dart';
import '../models/support_status.dart';
import '../services/crm_questions_api.dart';
import '../services/crm_session_guard.dart';
import '../services/crm_api_service.dart';
import '../services/offline_snapshot.dart';
import '../theme/vd_tokens.dart';
import '../components/vd_loader.dart';

part 'student_questions_thread.dart';

/// Student-to-school questions. Reads may use a clearly marked local copy;
/// messages remain drafts until the server confirms them.
class StudentQuestionsScreen extends StatefulWidget {
  const StudentQuestionsScreen({
    super.key,
    this.openThreadId,
    this.tickets = const TiepNhanRepository(),
  });

  /// A push opens this conversation on top of the list.
  final String? openThreadId;
  final TiepNhanRepository tickets;

  @override
  State<StudentQuestionsScreen> createState() => _StudentQuestionsScreenState();
}

class _StudentQuestionsScreenState extends State<StudentQuestionsScreen> {
  List<QuestionThread> _threads = const [];
  List<TiepNhanTicket> _v2 = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    final id = widget.openThreadId;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openById(id);
      });
    }
  }

  /// A push: this conversation on top of the list.
  Future<void> _openById(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => studentThreadScreen(id)),
    );
    if (mounted) _load();
  }

  /// No ticket list (old server, failure) leaves the questions as before.
  Future<void> _loadTickets() async {
    var v2 = const <TiepNhanTicket>[];
    try {
      v2 = (await widget.tickets.list()).where((t) => t.v2 != null).toList();
    } catch (_) {}
    if (mounted) setState(() => _v2 = v2);
  }

  Future<void> _load() async {
    _loadTickets();
    if (mounted) setState(() => _loading = true);
    try {
      final rows = await CrmQuestionsApi.list();
      if (mounted) {
        setState(() {
          _threads = rows;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (await handleCrmAuthError(context, e)) return;
      if (mounted) {
        setState(() {
          _threads = const [];
          _error = 'Không có kết nối. Kiểm tra mạng rồi kéo xuống để thử lại.';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => OpenItem(
    kind: OpenKind.conversationList,
    onRefresh: _load,
    onShow: _openById,
    child: _page(),
  );

  Widget _page() => Scaffold(
    appBar: AppBar(title: const Text('Hỏi nhà trường')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () async {
        final created = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const _NewQuestionScreen()),
        );
        if (created == true) _load();
      },
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Đặt câu hỏi'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          if (_v2.isEmpty) ...[
            Text(
              'Câu hỏi được gửi đến giảng viên đang dạy bạn hoặc giảng viên phụ trách ngành của bạn.',
              style: TextStyle(color: context.vd.inkMuted),
            ),
            const SizedBox(height: 12),
          ],
          if (_error != null) _Notice(_error!),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: CircularProgressIndicator(),
              ),
            ),
          if (!_loading && _error == null && _threads.isEmpty && _v2.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 52),
              child: Center(child: Text('Bạn chưa có câu hỏi nào.')),
            ),
          ...questionList(
            tickets: _v2,
            threads: _threads,
            onTicket: _openTicket,
            onThread: _openThread,
          ),
        ],
      ),
    ),
  );

  Future<void> _openTicket(TiepNhanTicket ticket) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => tiepNhanTicketScreen(ticket, widget.tickets),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _openThread(QuestionThread thread) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _QuestionThreadScreen(thread: thread)),
    );
    if (mounted) _load();
  }
}

/// One Hỏi nhà trường conversation by id (a push, or a ticket just moved).
Widget studentThreadScreen(String id) => _QuestionThreadScreen(
  thread: QuestionThread(
    id: id,
    subject: 'Câu hỏi của tôi',
    status: 'open',
    preview: '',
  ),
);

class _NewQuestionScreen extends StatefulWidget {
  const _NewQuestionScreen();
  @override
  State<_NewQuestionScreen> createState() => _NewQuestionScreenState();
}

class _NewQuestionScreenState extends State<_NewQuestionScreen> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  List<QuestionTarget> _targets = const [];
  String _target = 'pdt';
  String? _teacher;
  bool _sending = false;
  bool _sent = false;
  String? _error;
  Future<void> _draftWrites = Future.value();

  @override
  void initState() {
    super.initState();
    _restoreDraft();
    _loadTargets();
  }

  Future<void> _restoreDraft() async {
    final value = await OfflineSnapshot.load('new_question_draft');
    final data = value?.data;
    if (data is! Map<String, dynamic> ||
        !mounted ||
        _subject.text.isNotEmpty ||
        _message.text.isNotEmpty) {
      return;
    }
    _subject.text = data['subject']?.toString() ?? '';
    _message.text = data['message']?.toString() ?? '';
    setState(() {
      _target = data['target']?.toString() ?? 'pdt';
      _teacher = data['teacher']?.toString();
      if (_targets.isNotEmpty && !_targets.any((t) => t.type == _target)) {
        _target = _targets.first.type;
        _teacher = null;
      }
    });
  }

  Future<void> _loadTargets() async {
    try {
      final targets = await CrmQuestionsApi.targets();
      if (mounted) {
        setState(() {
          _targets = targets.where((t) => t.available).toList();
          if (_targets.isNotEmpty && !_targets.any((t) => t.type == _target)) {
            _target = _targets.first.type;
            _teacher = null;
          }
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (await handleCrmAuthError(context, e)) return;
      if (mounted) {
        setState(
          () => _error =
              'Không tải được nơi nhận. Bạn có thể viết nháp và thử lại khi có mạng.',
        );
      }
    }
  }

  void _saveDraft() {
    final draft = {
      'subject': _subject.text,
      'message': _message.text,
      'target': _target,
      'teacher': _teacher,
    };
    _draftWrites = _draftWrites.then(
      (_) => OfflineSnapshot.save('new_question_draft', draft),
    );
  }

  Future<void> _send() async {
    if (_sending) return;
    if (_targets.isEmpty || !_targets.any((t) => t.type == _target)) {
      setState(() => _error = 'Hãy kết nối để tải nơi nhận trước khi gửi.');
      return;
    }
    if (_message.text.trim().isEmpty) {
      setState(() => _error = 'Hãy viết nội dung câu hỏi.');
      return;
    }
    if (_target == 'teacher' && (_teacher == null || _teacher!.isEmpty)) {
      setState(() => _error = 'Hãy chọn giảng viên.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await CrmQuestionsApi.create(
        subject: _subject.text,
        message: _message.text,
        targetType: _target,
        teacherId: _teacher,
      );
      await _draftWrites;
      await OfflineSnapshot.save('new_question_draft', <String, dynamic>{});
      _sent = true;
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      if (await handleCrmAuthError(context, e)) return;
      setState(
        () => _error = e is EmsException && e.statusCode != null
            ? e.message
            : 'Chưa xác nhận đã gửi. Kiểm tra danh sách trước khi thử lại; bản nháp vẫn còn.',
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    if (!_sent) _saveDraft();
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets.isEmpty
        ? const [
            QuestionTarget(
              type: 'pdt',
              label: 'Khác',
              available: true,
            ),
          ]
        : _targets;
    final selectedTarget = targets.any((t) => t.type == _target)
        ? _target
        : targets.first.type;
    final teachers = targets
        .where((t) => t.type == 'teacher')
        .expand((t) => t.teachers)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Đặt câu hỏi')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Gửi đúng nơi để được trả lời nhanh hơn.',
            style: TextStyle(color: context.vd.inkMuted),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            key: ValueKey('target-$selectedTarget-${targets.length}'),
            initialValue: selectedTarget,
            decoration: const InputDecoration(
              labelText: 'Gửi đến',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final target in targets)
                DropdownMenuItem(
                  value: target.type,
                  child: Text(target.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  _target = value;
                  _teacher = null;
                  _saveDraft();
                });
              }
            },
          ),
          if (selectedTarget == 'teacher') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('teacher-$_teacher-${teachers.length}'),
              initialValue: teachers.any((t) => t.id == _teacher)
                  ? _teacher
                  : null,
              decoration: const InputDecoration(
                labelText: 'Giảng viên',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final teacher in teachers)
                  DropdownMenuItem(
                    value: teacher.id,
                    child: Text(
                      '${teacher.name}${teacher.subject == null ? '' : ' · ${teacher.subject}'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() {
                _teacher = value;
                _saveDraft();
              }),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _subject,
            onChanged: (_) => _saveDraft(),
            decoration: const InputDecoration(
              labelText: 'Chủ đề',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _message,
            onChanged: (_) => _saveDraft(),
            minLines: 5,
            maxLines: 10,
            decoration: const InputDecoration(
              labelText: 'Nội dung câu hỏi',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          if (selectedTarget == 'pdt') const SupportRequestNote(),
          const SizedBox(height: 12),
          if (_error != null) _Notice(_error!),
          if (_targets.isEmpty)
            OutlinedButton.icon(
              onPressed: _loadTargets,
              icon: const Icon(Icons.refresh),
              label: const Text('Tải lại nơi nhận'),
            ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _sending || _targets.isEmpty ? null : _send,
            icon: const Icon(Icons.send),
            label: Text(_sending ? 'Đang gửi…' : 'Gửi câu hỏi'),
          ),
          const SizedBox(height: 8),
          Text(
            'Bản nháp được giữ trên máy nếu mất mạng. Chỉ khi nhà trường xác nhận, câu hỏi mới được xem là đã gửi.',
            style: TextStyle(fontSize: 12, color: context.vd.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.vd.accentSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(message, style: TextStyle(color: context.vd.ink)),
  );
}
