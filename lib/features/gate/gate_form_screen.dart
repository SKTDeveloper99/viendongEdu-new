import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../components/vd_brand_lockup.dart';
import '../../services/crm_api_service.dart' show EmsException;
import '../../theme/vd_motion.dart';
import '../../theme/vd_tokens.dart';
import 'gate_field_widgets.dart';
import 'gate_form.dart';

/// Full-screen form of a gate v2 (`kind: form`). `hard`: must be answered;
/// `soft`: also "Để sau". A field this build cannot show makes the gate
/// dismissible whatever its mode ("Cập nhật ứng dụng để hoàn tất"), so no
/// one is ever locked by a form their phone cannot draw.
class GateFormScreen extends StatefulWidget {
  final Map<String, dynamic> gate;

  /// Sends the answers; throws [EmsException] when refused.
  final Future<void> Function(String id, Map<String, Object?> answers) send;

  /// Tells the server "Để sau" (best effort, never blocks).
  final Future<void> Function(String id) later;

  /// Uploads one picked file; returns its file id.
  final Future<String> Function(
    String gateId,
    String fieldId,
    List<int> bytes,
    String filename,
  )
  upload;
  final GatePick pick;
  final VoidCallback onDone;
  final VoidCallback onSkip;
  final VoidCallback onLogout;

  const GateFormScreen({
    super.key,
    required this.gate,
    required this.send,
    required this.later,
    required this.upload,
    required this.pick,
    required this.onDone,
    required this.onSkip,
    required this.onLogout,
  });

  @override
  State<GateFormScreen> createState() => _GateFormScreenState();
}

class _GateFormScreenState extends State<GateFormScreen> {
  late final GateFormController _c =
      GateFormController.fromGate(widget.gate) ?? GateFormController(const []);
  bool _sending = false;
  String? _problem;

  String get _id => '${widget.gate['id']}';
  bool get _soft => widget.gate['mode'] == 'soft';
  bool get _canSkip => _soft || _c.hasUnknown;

  String _text(String key, [String fallback = '']) {
    final v = '${widget.gate[key] ?? ''}'.trim();
    return v.isEmpty ? fallback : v;
  }

  String? get _deadline {
    final raw = widget.gate['deadline'];
    final d = raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
    if (d == null || !_soft) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Hạn trả lời: ${two(d.day)}/${two(d.month)}/${d.year}';
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _pick(GateField f, bool camera) async {
    GatePicked? p;
    try {
      p = await widget.pick(f, camera);
    } catch (_) {
      return;
    }
    if (p == null || !mounted) return;
    _c.setUploading(f.id, true);
    try {
      final fileId = await widget.upload(_id, f.id, p.bytes, p.name);
      if (!mounted) return;
      _c.setUploading(f.id, false);
      _c.set(f.id, GateUploaded(fileId, p.name));
    } on EmsException catch (e) {
      if (!mounted) return;
      _c.setUploading(f.id, false);
      _c.fail({..._c.errors, f.id: e.message});
    } catch (_) {
      if (!mounted) return;
      _c.setUploading(f.id, false);
      _c.fail({..._c.errors, f.id: 'Không gửi được tệp. Thử lại.'});
    }
  }

  Future<void> _submit() async {
    if (_sending || _c.busy) return;
    setState(() => _problem = null);
    if (!_c.validate()) return;
    setState(() => _sending = true);
    try {
      await widget.send(_id, _c.answers());
      if (!mounted) return;
      widget.onDone();
    } on EmsException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = 'Không gửi được. Kiểm tra mạng rồi thử lại.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _skip() async {
    if (_soft) {
      try {
        await widget.later(_id);
      } catch (_) {} // never blocks
    }
    widget.onSkip();
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final unknown = _c.hasUnknown;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: vd.bg,
          body: SafeArea(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: VdMotion.of(context).standard,
              curve: VdMotion.curve,
              builder: (_, t, child) => Opacity(opacity: t, child: child),
              child: ListenableBuilder(
                listenable: _c,
                builder: (context, _) => Column(
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: widget.onLogout,
                        child: Text(
                          'Đăng xuất',
                          style: TextStyle(color: vd.inkMuted, fontSize: 13),
                        ),
                      ),
                    ),
                    const VdBrandLockup(crestSize: 64),
                    const SizedBox(height: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _text('title', 'Việc phải làm trước'),
                              style: TextStyle(
                                color: vd.ink,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _text('body'),
                              style: TextStyle(
                                color: vd.ink,
                                fontSize: 15,
                                height: 1.5,
                              ),
                            ),
                            if (_deadline != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _deadline!,
                                key: const Key('gate-deadline'),
                                style: TextStyle(
                                  color: vd.warning,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            for (final f in _c.fields)
                              GateFieldView(
                                key: ValueKey('f-${f.id}'),
                                field: f,
                                controller: _c,
                                onPick: _pick,
                              ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_problem != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                _problem!,
                                key: const Key('gate-problem'),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: vd.danger),
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              key: const Key('gate-submit'),
                              onPressed: unknown || _sending || _c.busy
                                  ? null
                                  : _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: vd.primary,
                                foregroundColor: vd.onPrimary,
                                minimumSize: const Size.fromHeight(48),
                              ),
                              child: _sending
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: vd.onPrimary,
                                      ),
                                    )
                                  : Text(_text('button', 'Gửi')),
                            ),
                          ),
                          if (_canSkip)
                            TextButton(
                              key: const Key('gate-skip'),
                              onPressed: _skip,
                              child: Text(_soft ? 'Để sau' : 'Đóng'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
