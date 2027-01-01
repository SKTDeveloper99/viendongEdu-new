import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tiep_nhan/tiep_nhan_ui.dart';
import '../chat_draft.dart';

/// One text field and one button; the text is kept as a draft until [onSubmit]
/// succeeds. Used for "Chưa xong", reopening and moving to Hỏi nhà trường.
class DraftForm extends StatefulWidget {
  final String draftKey;
  final String label;
  final String? helper;
  final String button;
  final int maxChars;
  final int minChars;

  /// Text offered when there is no draft yet.
  final Future<String> Function()? prefill;
  final Future<void> Function(String text) onSubmit;
  const DraftForm({
    super.key,
    required this.draftKey,
    required this.label,
    required this.button,
    required this.maxChars,
    required this.onSubmit,
    this.helper,
    this.prefill,
    this.minChars = 1,
  });

  @override
  State<DraftForm> createState() => _DraftFormState();
}

class _DraftFormState extends State<DraftForm> {
  final _text = TextEditingController();
  late final _draft = ChatDraft(widget.draftKey);
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    var saved = await _draft.load();
    if (saved.isEmpty) saved = await widget.prefill?.call() ?? '';
    if (mounted && _text.text.isEmpty && saved.isNotEmpty) {
      setState(() => _text.text = saved);
    }
  }

  Future<void> _submit() async {
    final text = _text.text.trim();
    if (text.length < widget.minChars || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(text);
      await _draft.save('');
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is String ? e : tiepNhanErrorText(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _text,
        minLines: 3,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        inputFormatters: [LengthLimitingTextInputFormatter(widget.maxChars)],
        onChanged: (v) {
          _draft.save(v);
          setState(() {});
        },
        decoration: InputDecoration(
          labelText: widget.label,
          alignLabelWithHint: true,
          helperText: widget.helper,
          helperMaxLines: 3,
          errorText: _error,
          errorMaxLines: 4,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
        onPressed: _busy || _text.text.trim().length < widget.minChars
            ? null
            : _submit,
        child: Text(widget.button),
      ),
    ],
  );
}
