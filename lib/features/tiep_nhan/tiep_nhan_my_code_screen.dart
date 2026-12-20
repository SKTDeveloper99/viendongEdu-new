import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/tiep_nhan_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_ui.dart';

/// The student's own rotating code; staff type it (or scan it) on the PC.
class TiepNhanMyCodeScreen extends StatefulWidget {
  final TiepNhanRepository repo;
  const TiepNhanMyCodeScreen({
    super.key,
    this.repo = const TiepNhanRepository(),
  });

  @override
  State<TiepNhanMyCodeScreen> createState() => _TiepNhanMyCodeScreenState();
}

class _TiepNhanMyCodeScreenState extends State<TiepNhanMyCodeScreen> {
  TiepNhanMyCode? _code;
  String? _error;
  bool _loading = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _renew();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final c = _code;
      if (!mounted || c == null) return;
      if (!DateTime.now().isBefore(c.expiresAt)) {
        _renew();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _renew() async {
    if (_loading) return;
    _loading = true;
    try {
      final c = await widget.repo.myCode();
      if (!mounted) return;
      setState(() {
        _code = c;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _code = null;
        _error = tiepNhanErrorText(e);
      });
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final c = _code;
    return Scaffold(
      backgroundColor: vd.bg,
      appBar: AppBar(title: const Text('Mã của tôi')),
      body: c == null
          ? (_error != null
                ? TiepNhanMessage(_error!, onRetry: _renew)
                : const Center(child: CircularProgressIndicator()))
          : _body(context, c),
    );
  }

  Widget _body(BuildContext context, TiepNhanMyCode c) {
    final vd = context.vd;
    final left = c.expiresAt.difference(DateTime.now());
    final frac = (left.inMilliseconds / (c.ttlSeconds * 1000)).clamp(0.0, 1.0);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Đọc 6 số này cho người tiếp bạn, hoặc đưa mã QR cho họ quét.',
          textAlign: TextAlign.center,
          style: TextStyle(color: vd.inkMuted),
        ),
        const SizedBox(height: 20),
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: vd.qrPaper,
              borderRadius: BorderRadius.circular(12),
            ),
            child: QrImageView(
              data: 'VDTN:${c.code}',
              size: 220,
              padding: EdgeInsets.zero,
              errorCorrectionLevel: QrErrorCorrectLevel.M,
              backgroundColor: vd.qrPaper,
              eyeStyle: QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: vd.qrInk,
              ),
              dataModuleStyle: QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: vd.qrInk,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            c.spaced,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w800,
              letterSpacing: 4,
              color: vd.ink,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: frac, minHeight: 8),
        ),
        const SizedBox(height: 8),
        Text(
          'Còn ${left.inSeconds.clamp(0, 999)} giây, mã tự đổi',
          textAlign: TextAlign.center,
          style: TextStyle(color: vd.inkMuted),
        ),
      ],
    );
  }
}
