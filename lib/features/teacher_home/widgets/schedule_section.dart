import 'package:flutter/material.dart';

import '../../../screens/stale_note.dart';
import 'schedule_body.dart';
import '../../../theme/vd_tokens.dart';

/// "Lịch dạy hôm nay": stale note, retry button, title/date row with the
/// collapse toggle, then the [ScheduleBody].
class ScheduleSection extends StatelessWidget {
  final DateTime now;

  /// Day shown in the list; null = today.
  final DateTime? day;
  final List<Map<String, dynamic>> classes;
  final bool loading;
  final bool failed;
  final bool expanded;
  final DateTime? staleAt;

  /// Set when the "today" list is a stored copy of another day (offline):
  /// the title names that day and says "dữ liệu cũ", never "hôm nay".
  final DateTime? oldDay;
  final VoidCallback onToggle;
  final VoidCallback onRetry;
  const ScheduleSection({
    super.key,
    required this.now,
    this.day,
    required this.classes,
    required this.loading,
    required this.failed,
    required this.expanded,
    required this.staleAt,
    this.oldDay,
    required this.onToggle,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final weekdays = [
      '',
      'Thứ 2',
      'Thứ 3',
      'Thứ 4',
      'Thứ 5',
      'Thứ 6',
      'Thứ 7',
      'Chủ nhật',
    ];
    final dateLabel =
        '${weekdays[now.weekday]}, ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final old = day == null ? oldDay : null;
    final other = day != null || old != null;
    final d = day ?? old ?? now;
    final title = other
        ? 'Lịch dạy ${weekdays[d.weekday]}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}${old != null ? ' (dữ liệu cũ)' : ''}'
        : 'Lịch dạy hôm nay';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (old != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'Chưa tải được lịch dạy hôm nay — đây là lịch ngày '
              '${old.day.toString().padLeft(2, '0')}/${old.month.toString().padLeft(2, '0')} (dữ liệu cũ).',
              style: TextStyle(fontSize: 12, color: context.vd.inkMuted),
            ),
          ),
        if (staleAt != null) StaleNote(staleAt!),
        if (failed)
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.wifi_off),
              label: const Text('Không có kết nối. Thử tải lịch lại'),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Row(
            children: [
              // Expanded: at 320 pt or a large text size the title ran under
              // the Thu gọn / Mở rộng button.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 16,
                          color: context.vd.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      other ? '${d.year}' : dateLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.vd.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => onToggle(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: context.vd.accentSoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        expanded ? 'Thu gọn' : 'Mở rộng',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.vd.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: context.vd.primary,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        ScheduleBody(
          classes: classes,
          loading: loading,
          failed: failed,
          expanded: expanded,
          isToday: !other,
        ),
      ],
    );
  }
}
