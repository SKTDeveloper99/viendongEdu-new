part of 'my_work_screen.dart';

enum _Tone { neutral, info, warning, success, danger }

_Tone _toneOf(String status) => switch (status) {
  'submitted' || 'in_review' => _Tone.warning,
  'done' => _Tone.success,
  'in_progress' => _Tone.info,
  'blocked' || 'cancelled' => _Tone.danger,
  _ => _Tone.neutral,
};

class _Card extends StatelessWidget {
  final String title;
  final List<String> lines;
  final String chip;
  final _Tone chipTone;
  final String trailing;
  final VoidCallback onTap;
  const _Card({
    required this.title,
    required this.lines,
    required this.chip,
    required this.chipTone,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final (bg, fg) = switch (chipTone) {
      _Tone.info => (vd.infoSoft, vd.info),
      _Tone.warning => (vd.warningSoft, vd.warning),
      _Tone.success => (vd.successSoft, vd.success),
      _Tone.danger => (vd.dangerSoft, vd.danger),
      _Tone.neutral => (vd.surfaceAlt, vd.inkMuted),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: vd.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: vd.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: vd.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        chip,
                        style: TextStyle(
                          color: fg,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final l in lines)
                  Text(l, style: TextStyle(color: vd.inkMuted, fontSize: 13)),
                if (trailing.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    trailing,
                    style: TextStyle(color: vd.inkFaint, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

extension _MyWorkScreenStateBulk on _MyWorkScreenState {
  /// Build 2: tick many hand-ins and approve them together.
  Widget _bulkButton() => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton.icon(
        key: const ValueKey('work-bulk'),
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const BulkReviewScreen()),
          );
          _load();
        },
        icon: const Icon(Icons.done_all),
        label: const Text('Duyệt nhiều'),
      ),
    ),
  );
}
