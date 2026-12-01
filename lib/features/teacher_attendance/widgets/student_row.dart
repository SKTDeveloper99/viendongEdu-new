import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../services/ems_api_service.dart';
import '../attendance_format.dart';
import '../../../theme/vd_motion.dart';
import '../../../theme/vd_tokens.dart';

/// One roster student: name, MSSV, gate scan, and the Có / Vắng / Khác marks.
class StudentRow extends StatelessWidget {
  const StudentRow({
    super.key,
    required this.student,
    required this.mark,
    required this.onSelect,
    required this.onOpenDetail,
  });

  final EmsRosterStudent student;
  final String? mark;
  final void Function(String? status) onSelect;
  final VoidCallback onOpenDetail;

  void _select(String? status) {
    HapticFeedback.selectionClick();
    onSelect(status);
  }

  @override
  Widget build(BuildContext context) {
    final s = student;
    return Material(
      color: context.vd.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpenDetail,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              Expanded(child: _identity(context, s)),
              _Pill(
                label: 'Có',
                selected: mark == 'present',
                color: context.vd.success,
                onTap: () => _select('present'),
              ),
              const SizedBox(width: 6),
              _Pill(
                label: 'Vắng',
                selected: mark == 'absent',
                color: context.vd.danger,
                onTap: () => _select('absent'),
              ),
              const SizedBox(width: 6),
              // Ba lựa chọn (chủ trường 2026-10-14, A-25): "Khác" gom đi trễ,
              // có phép, ốm… và bắt buộc lý do khi lưu. Dấu "Đi trễ" cũ vẫn
              // hiện là Khác.
              _Pill(
                label: 'Khác',
                selected: mark == 'excused' || mark == 'late',
                color: context.vd.warning,
                onTap: () => _select('excused'),
              ),
              PopupMenuButton<String>(
                tooltip: 'Bỏ điểm danh',
                onSelected: (_) => _select(null),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'unmarked',
                    child: Text('Chưa điểm danh'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _identity(BuildContext context, EmsRosterStudent s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        s.fullName,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 2),
      // Wrap: with a larger text size on a 360 dp phone the gate scan did
      // not fit beside the MSSV and was drawn under the Có pill.
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            s.mssv,
            style: TextStyle(fontSize: 11, color: context.vd.inkMuted),
          ),
          if (s.scanned)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.sensor_door_outlined,
                  size: 13,
                  color: context.vd.success,
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    s.scannedAt == null
                        ? 'đã quẹt cổng'
                        : 'quẹt ${schoolHhmm(s.scannedAt!)}',
                    style: TextStyle(fontSize: 11, color: context.vd.success),
                  ),
                ),
              ],
            ),
        ],
      ),
      if (mark == null)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            'chưa điểm danh',
            style: TextStyle(
              fontSize: 11,
              color: context.vd.inkMuted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
    ],
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: VdMotion.of(context).quick,
        curve: VdMotion.curve,
        // About 44 px tall (was 29): the teacher's most frequent tap, where
        // a slip marks a student Vắng. Width is unchanged so the row still
        // fits a 360 dp phone at larger text.
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? color : context.vd.surfaceAlt,
          borderRadius: BorderRadius.circular(20),
        ),
        child: AnimatedDefaultTextStyle(
          duration: VdMotion.of(context).quick,
          curve: VdMotion.curve,
          style: DefaultTextStyle.of(context).style.merge(
            TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? context.vd.onPrimary : context.vd.inkMuted,
            ),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}
