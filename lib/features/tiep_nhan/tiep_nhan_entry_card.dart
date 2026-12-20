import 'package:flutter/material.dart';

import '../../data/tiep_nhan_repository.dart';
import '../../theme/vd_tokens.dart';
import 'tiep_nhan_detail_screen.dart';
import 'tiep_nhan_list_screen.dart';
import 'tiep_nhan_models.dart';
import 'tiep_nhan_scan_screen.dart';
import 'tiep_nhan_ui.dart';

/// Top card of the student dashboard: scan to shake hands, open the list, and
/// a yellow banner when a manual ticket waits for the student's answer. The
/// list loads quietly; a failure just hides the banner.
class TiepNhanEntryCard extends StatefulWidget {
  final TiepNhanRepository repo;
  const TiepNhanEntryCard({super.key, this.repo = const TiepNhanRepository()});

  @override
  State<TiepNhanEntryCard> createState() => _TiepNhanEntryCardState();
}

class _TiepNhanEntryCardState extends State<TiepNhanEntryCard>
    with WidgetsBindingObserver {
  TiepNhanTicket? _pending;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    try {
      final all = await widget.repo.list();
      if (!mounted) return;
      setState(
        () => _pending = all.where((t) => t.needsConfirmation).firstOrNull,
      );
    } catch (_) {
      if (mounted) setState(() => _pending = null);
    }
  }

  Future<void> _go(Widget screen) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final p = _pending;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        children: [
          if (p != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: vd.warningSoft,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () =>
                      _go(TiepNhanDetailScreen(ticket: p, repo: widget.repo)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(Icons.help_outline, color: vd.warning),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Bạn có gặp ${p.staffName} lúc '
                            '${tiepNhanTime(p.when)} không?',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: vd.ink,
                            ),
                          ),
                        ),
                        Icon(Icons.chevron_right, color: vd.warning),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Container(
            key: const Key('tiep-nhan-entry'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: vd.primary,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.handshake_outlined, color: vd.onPrimary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bắt tay với thầy cô / phòng ban',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: vd.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Quét mã trên màn hình của người tiếp bạn',
                  style: TextStyle(color: vd.onPrimary.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: vd.onPrimary,
                        foregroundColor: vd.primary,
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: () =>
                          _go(TiepNhanScanScreen(repo: widget.repo)),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Quét mã'),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        foregroundColor: vd.onPrimary,
                        side: BorderSide(color: vd.onPrimary),
                      ),
                      onPressed: () =>
                          _go(TiepNhanListScreen(repo: widget.repo)),
                      child: const Text('Phiếu của tôi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
