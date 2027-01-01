part of 'student_questions_screen.dart';

class _QuestionThreadScreen extends StatefulWidget {
  const _QuestionThreadScreen({required this.thread});
  final QuestionThread thread;

  @override
  State<_QuestionThreadScreen> createState() => _QuestionThreadScreenState();
}

class _QuestionThreadScreenState extends State<_QuestionThreadScreen> {
  final _reply = TextEditingController();
  Future<void> _draftWrites = Future.value();
  QuestionDetail? _detail;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDraft();
    _load();
  }

  Future<void> _loadDraft() async {
    final value = await OfflineSnapshot.load(
      'question_reply_${widget.thread.id}',
    );
    if (value?.data is String && mounted && _reply.text.isEmpty) {
      _reply.text = value!.data as String;
    }
  }

  Future<void> _load() async {
    try {
      final detail = await CrmQuestionsApi.detail(widget.thread.id);
      if (mounted) {
        setState(() {
          _detail = detail;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (await handleCrmAuthError(context, e)) return;
      if (mounted) {
        setState(() {
          _detail = null;
          _error = 'Không có kết nối. Kéo xuống để tải phản hồi từ máy chủ.';
        });
      }
    }
  }

  /// A notification for this conversation was tapped: read it again, and keep
  /// what is on screen if that fails.
  Future<void> _refresh() async {
    try {
      final detail = await CrmQuestionsApi.detail(widget.thread.id);
      if (mounted) {
        setState(() {
          _detail = detail;
          _error = null;
        });
      }
    } catch (_) {}
  }

  /// Sends the typed reply, or [fixed] (a T-45 confirmation line) as is.
  Future<void> _send([String? fixed]) async {
    final text = fixed ?? _reply.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await CrmQuestionsApi.sendMessage(widget.thread.id, text);
      if (fixed == null) {
        _reply.clear();
        await _draftWrites;
        await OfflineSnapshot.save('question_reply_${widget.thread.id}', '');
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      if (await handleCrmAuthError(context, e)) return;
      setState(
        () => _error =
            'Chưa xác nhận đã gửi. Kiểm tra cuộc trao đổi trước khi thử lại; bản nháp vẫn còn.',
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// A confirmation button only while the request waits for the student and
  /// the server gave its code; it sends the exact line the CRM expects.
  VoidCallback? _confirm(
    QuestionDetail? detail,
    String Function(({String satisfied, String unsatisfied})) pick,
  ) {
    final code = detail?.confirmationCode;
    if (code == null ||
        detail?.support?.status != SupportStatus.awaitingConfirmation) {
      return null;
    }
    return () => _send(pick(supportConfirmationReplies(code)));
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OpenItem(
    kind: OpenKind.conversation,
    id: widget.thread.id,
    onRefresh: _refresh,
    child: _page(),
  );

  Widget _page() {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(title: Text(detail?.subject ?? widget.thread.subject)),
      body: Column(
        children: [
          if (_error != null) _Notice(_error!),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (detail?.support ?? widget.thread.support
                      case final support?) ...[
                    SupportStatusStrip(
                      info: support,
                      busy: _sending,
                      onSatisfied: _confirm(detail, (r) => r.satisfied),
                      onUnsatisfied: _confirm(detail, (r) => r.unsatisfied),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (detail == null && _error == null)
                    const Center(child: VdLoader()),
                  if (detail != null && detail.messages.isEmpty)
                    const Text('Chưa có tin nhắn.'),
                  for (final message
                      in detail?.messages ?? const <QuestionMessage>[])
                    QuestionMessageBubble(message: message),
                ],
              ),
            ),
          ),
          if (detail != null && !detail.isClosed)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _reply,
                        minLines: 1,
                        maxLines: 4,
                        onChanged: (text) {
                          _draftWrites = _draftWrites.then(
                            (_) => OfflineSnapshot.save(
                              'question_reply_${widget.thread.id}',
                              text,
                            ),
                          );
                        },
                        decoration: const InputDecoration(
                          hintText: 'Viết phản hồi…',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    IconButton.filled(
                      tooltip: 'Gửi phản hồi',
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
