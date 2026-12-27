import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/tiep_nhan_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_my_code_screen.dart';
import 'tiep_nhan_success_screen.dart';
import 'tiep_nhan_ui.dart';

final _codePattern = RegExp(r'^(?:VDTN:)?(\d{6})$');

/// `VDTN:731058` or `731058` → `731058`; anything else → null.
String? parseTiepNhanCode(String raw) =>
    _codePattern.firstMatch(raw.trim())?.group(1);

/// Full-screen scanner that claims a staff member's code.
class TiepNhanScanScreen extends StatefulWidget {
  final TiepNhanRepository repo;
  const TiepNhanScanScreen({super.key, this.repo = const TiepNhanRepository()});

  @override
  State<TiepNhanScanScreen> createState() => _TiepNhanScanScreenState();
}

class _TiepNhanScanScreenState extends State<TiepNhanScanScreen> {
  bool _busy = false;
  String? _lastRejected;
  DateTime _rejectedAt = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _claim(String code, {bool fromCamera = false}) async {
    if (_busy) return;
    // The camera sees the same refused code every frame: stay quiet for 3 s.
    if (fromCamera &&
        code == _lastRejected &&
        DateTime.now().difference(_rejectedAt) < const Duration(seconds: 3)) {
      return;
    }
    setState(() => _busy = true);
    try {
      final TiepNhanTicket ticket = await widget.repo.claim(code);
      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              TiepNhanSuccessScreen(ticket: ticket, repo: widget.repo),
        ),
      );
    } catch (e) {
      _lastRejected = code;
      _rejectedAt = DateTime.now();
      if (mounted) {
        tiepNhanSnack(context, tiepNhanErrorText(e));
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _typeDigits() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _DigitsDialog(),
    );
    if (code != null) await _claim(code);
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Scaffold(
      backgroundColor: vd.cameraBackdrop,
      appBar: AppBar(
        title: const Text('Gặp thầy cô / phòng ban'),
        backgroundColor: vd.cameraBackdrop,
        foregroundColor: vd.onCamera,
      ),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              onDetect: (capture) {
                for (final b in capture.barcodes) {
                  final code = parseTiepNhanCode(b.rawValue ?? '');
                  if (code != null) {
                    _claim(code, fromCamera: true);
                    return;
                  }
                }
              },
              errorBuilder: (context, error) => ColoredBox(
                color: vd.bg,
                child: const TiepNhanMessage(
                  'Không mở được camera. Bạn có thể nhập 6 số.',
                ),
              ),
            ),
          ),
          Container(
            color: vd.bg,
            padding: const EdgeInsets.all(16),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _busy
                        ? 'Đang xử lý...'
                        : 'Quét mã trên màn hình của người tiếp bạn',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: vd.inkMuted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: _busy ? null : _typeDigits,
                          child: const Text('Nhập 6 số'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  TiepNhanMyCodeScreen(repo: widget.repo),
                            ),
                          ),
                          child: const Text('Hiện mã của tôi'),
                        ),
                      ),
                    ],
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

class _DigitsDialog extends StatefulWidget {
  const _DigitsDialog();

  @override
  State<_DigitsDialog> createState() => _DigitsDialogState();
}

class _DigitsDialogState extends State<_DigitsDialog> {
  final _ctrl = TextEditingController();
  bool _bad = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final code = parseTiepNhanCode(_ctrl.text);
    if (code == null) {
      setState(() => _bad = true);
    } else {
      Navigator.pop(context, code);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nhập 6 số'),
    content: TextField(
      controller: _ctrl,
      autofocus: true,
      keyboardType: TextInputType.number,
      maxLength: 6,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 28, letterSpacing: 6),
      decoration: InputDecoration(
        counterText: '',
        errorText: _bad ? 'Mã gồm đúng 6 chữ số.' : null,
      ),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Xác nhận')),
    ],
  );
}
