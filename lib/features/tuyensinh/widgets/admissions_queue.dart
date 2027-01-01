import 'package:flutter/material.dart';
import '../../../data/admissions_test_repository.dart';
import '../../../theme/vd_tokens.dart';

String _text(Object? value) =>
    value == null || '$value'.trim().isEmpty ? 'Chưa rõ' : '$value';

class AdmissionsQueue extends StatelessWidget {
  const AdmissionsQueue({
    super.key,
    required this.snapshot,
    required this.onAction,
  });
  final AdmissionsSnapshot snapshot;
  final ValueChanged<AdmissionsRow>? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.vd;
    final run = snapshot.latestRun;
    final date = DateTime.tryParse(
      '${run?['finished_at']}',
    )?.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    final synced = date == null
        ? 'Chưa rõ'
        : '${two(date.day)}/${two(date.month)}/${date.year} · ${two(date.hour)}:${two(date.minute)} (VN)';
    final done = snapshot.journeys.where((r) => r['credited_at'] != null);
    final todo = snapshot.journeys.where((r) => r['credited_at'] == null);
    final admitted = snapshot.journeys.where((r) => r['admitted_at'] != null);
    Widget heading(String title, int n) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        '$title · $n',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: c.ink,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.surfaceAlt,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hành trình TEST',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text('${snapshot.journeys.length} đã nhận'),
                    Text('${admitted.length} nhập học thử'),
                    Text('${done.length} ghi công'),
                  ],
                ),
              ],
            ),
          ),
        ),
        heading('Cần xử lý', todo.length),
        if (todo.isEmpty) const Text('Không có hồ sơ thử đang chờ.'),
        for (final r in todo) _Case(row: r, onAction: onAction),
        heading('Lead mới hôm nay', snapshot.leads.length),
        Text('CloudGO · $synced', style: TextStyle(color: c.inkMuted)),
        if (run?['outcome'] != 'ok')
          Text(
            'Chưa xác nhận đồng bộ thành công.',
            style: TextStyle(color: c.danger),
          ),
        const SizedBox(height: 8),
        if (snapshot.leads.isEmpty)
          const Text('Hiện không có lead mới cần nhận.'),
        for (final r in snapshot.leads) _Case(row: r, onAction: onAction),
        heading('Đã ghi công thử', done.length),
        if (done.isEmpty) const Text('Chưa ghi công hồ sơ nào.'),
        for (final r in done) _Case(row: r, onAction: null),
      ],
    );
  }
}

class _Case extends StatelessWidget {
  const _Case({required this.row, required this.onAction});
  final AdmissionsRow row;
  final ValueChanged<AdmissionsRow>? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.vd;
    final lead = row['cloudgo_lead_id'] ?? row['external_id'];
    final claimed = row['cloudgo_lead_id'] != null;
    final admitted = row['admitted_at'] != null;
    final done = row['credited_at'] != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Lead #$lead',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_text(row['source'])} · ${_text(row['stage'])}',
            style: TextStyle(color: c.inkMuted),
          ),
          if (admitted)
            Text('Hệ ${_text(row['he'])} · ${_text(row['class_code'])}'),
          const SizedBox(height: 10),
          if (done)
            Text(
              'Đã ghi công · ${_text(row['counsellor_name'])}',
              style: TextStyle(fontWeight: FontWeight.bold, color: c.success),
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onAction == null ? null : () => onAction!(row),
                child: Text(
                  !claimed
                      ? 'Nhận lead TEST'
                      : admitted
                      ? 'Ghi công một lần'
                      : 'Nhập học thử',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
