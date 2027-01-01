import 'package:flutter/material.dart';

import '../../theme/vd_tokens.dart';

/// Draft plan and historical IMS reference from the season endpoint.
class AdmissionsSeason extends StatefulWidget {
  const AdmissionsSeason({super.key, required this.season});

  final Map<String, dynamic> season;

  @override
  State<AdmissionsSeason> createState() => _AdmissionsSeasonState();
}

class _AdmissionsSeasonState extends State<AdmissionsSeason> {
  int _month = 0;

  int? _count(dynamic value) {
    if (value is num &&
        value.isFinite &&
        value >= 0 &&
        value == value.round()) {
      return value.toInt();
    }
    return null;
  }

  String _number(int? value) {
    if (value == null) return 'Chưa rõ';
    return value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  String _timestamp(dynamic value) {
    final parsed = value is String ? DateTime.tryParse(value) : null;
    if (parsed == null) return 'Chưa rõ';
    final vn = parsed.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(vn.day)}/${two(vn.month)}/${vn.year} ${two(vn.hour)}:${two(vn.minute)} (VN)';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.vd;
    final rawTargets = widget.season['target'];
    final targets = List<int?>.generate(
      12,
      (i) => rawTargets is List && i < rawTargets.length
          ? _count(rawTargets[i])
          : null,
    );
    final knownTargets = targets.whereType<int>().toList();
    final total = knownTargets.length != 12
        ? null
        : knownTargets.fold<int>(0, (sum, n) => sum + n);
    final rawMonths = widget.season['months'];
    final available = widget.season['unknown'] != true && rawMonths is Map;
    final key = '2026-${(_month + 1).toString().padLeft(2, '0')}';
    final dynamic month = available ? rawMonths[key] : null;
    final cd15 = month is Map ? _count(month['cd15']) : null;
    final other = month is Map ? _count(month['other']) : null;
    final dossiers = widget.season['dossiers'];
    final dossierTotal = available && dossiers is Map
        ? _count(dossiers['total'])
        : null;
    final assigned = available && dossiers is Map
        ? _count(dossiers['assigned'])
        : null;
    final missing =
        dossierTotal != null && assigned != null && assigned <= dossierTotal
        ? dossierTotal - assigned
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chỉ tiêu nhập học 2027',
            style: TextStyle(
              color: c.ink,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Dự thảo · Chưa có kết quả 2027',
            style: TextStyle(color: c.inkMuted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _total(
                  total == null ? 'Chưa đủ 12 tháng' : 'Cả năm',
                  total,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _total('Mục tiêu T${_month + 1}', targets[_month]),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Chọn tháng để đối chiếu',
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
              final cols = box.maxWidth >= 310 * scale
                  ? 4
                  : box.maxWidth >= 220 * scale
                  ? 3
                  : 2;
              final peak = knownTargets.fold<int>(0, (a, b) => a > b ? a : b);
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (int i = 0; i < 12; i++)
                    SizedBox(
                      width: (box.maxWidth - (cols - 1) * 6) / cols,
                      child: _monthButton(i, targets[i], peak),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Divider(color: c.hairline),
          Text(
            'Tham chiếu IMS 2026 · Tháng ${_month + 1}',
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _stat('CD15', _number(cd15)),
          _stat('Khác', _number(other)),
          const SizedBox(height: 8),
          Text(
            'Hồ sơ IMS 2026',
            style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
          ),
          _stat('Tổng hồ sơ', _number(dossierTotal)),
          _stat('Có cán bộ tư vấn', _number(assigned)),
          _stat('Thiếu cán bộ tư vấn', _number(missing)),
          const SizedBox(height: 8),
          Text(
            'Cập nhật IMS · ${_timestamp(widget.season['as_of'])}',
            style: TextStyle(color: c.inkMuted, fontSize: 12),
          ),
          Text(
            'Số liệu năm 2026 chỉ dùng để tham chiếu.',
            style: TextStyle(color: c.inkMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _total(String label, int? value) {
    final c = context.vd;
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: c.inkMuted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _number(value),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: c.primary,
                fontSize: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthButton(int index, int? value, int peak) {
    final c = context.vd;
    final active = index == _month;
    final month = 'Tháng ${index + 1}';
    void select() => setState(() => _month = index);
    return Semantics(
      button: true,
      selected: active,
      label: '$month · ${_number(value)}',
      onTap: select,
      excludeSemantics: true,
      child: Material(
        color: active ? c.primary : c.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: select,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 11),
            child: Column(
              children: [
                Text(
                  month,
                  style: TextStyle(
                    color: active ? c.onPrimary : c.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 6),
                if (value != null)
                  LinearProgressIndicator(
                    value: peak == 0 ? 0 : value / peak,
                    color: active ? c.onPrimary : c.primary,
                    backgroundColor: active
                        ? c.onPrimary.withValues(alpha: .26)
                        : c.hairline,
                    borderRadius: BorderRadius.circular(4),
                  )
                else
                  const Text('—'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    final c = context.vd;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(color: c.inkMuted)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: c.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
