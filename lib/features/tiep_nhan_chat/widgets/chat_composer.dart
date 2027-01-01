import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../chat_draft.dart';
import '../chat_models.dart';

/// Message box of a ticket. [onSend] throws when the send is not confirmed;
/// the text stays and a retry carries the same client id.
class ChatComposer extends StatefulWidget {
  final String draftKey;
  final String hint;
  final TiepNhanChatInfo chat;
  final bool autofocus;
  final Future<void> Function(String body, String clientId) onSend;
  const ChatComposer({
    super.key,
    required this.draftKey,
    required this.hint,
    required this.chat,
    required this.onSend,
    this.autofocus = false,
  });

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _text = TextEditingController();
  late final _draft = ChatDraft(widget.draftKey);
  bool _sending = false;

  /// Shown above the box: a snackbar would cover the send button.
  String? _error;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final saved = await _draft.load();
    if (mounted && _text.text.isEmpty && saved.isNotEmpty) {
      setState(() => _text.text = saved);
    }
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    _draft.save(_text.text);
    try {
      await widget.onSend(body, _draft.clientIdFor(body));
      await _draft.sent(body);
      if (mounted && _text.text.trim() == body) _text.clear();
    } catch (e) {
      if (mounted) setState(() => _error = tiepNhanErrorText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final chat = widget.chat;
    final length = _text.text.length;
    final counters = [
      if (chat.used >= chatCounterFrom) '${chat.used}/${chat.limit} tin nhắn',
      if (length >= chat.maxChars - 100) '$length/${chat.maxChars} ký tự',
    ];
    return Material(
      color: vd.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (counters.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    counters.join(' · '),
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12, color: vd.inkMuted),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    _error!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: vd.danger),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      autofocus: widget.autofocus,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(chat.maxChars),
                      ],
                      onChanged: (v) {
                        _draft.save(v);
                        setState(() {});
                      },
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Gửi tin nhắn',
                    onPressed: _sending || _text.text.trim().isEmpty
                        ? null
                        : _send,
                    icon: const Icon(Icons.send_outlined),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
