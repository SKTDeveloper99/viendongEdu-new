import 'package:flutter/material.dart';

import '../../theme/vd_tokens.dart';

/// Mức độ hoàn thành after Duyệt (server LAW T-68, owner 2026-11-29), the
/// app half of `public/js/task-score.js`. The server decides everything: it
/// attaches `score`, `score_state` and `can_score` to each piece of
/// `GET /v1/tasks/:id` only for a viewer who may review the task
/// (`attachToTask` in lib/tasks/score-service.js), with `can_score` true only
/// for the person who gave that Duyệt and never for own work, daily/weekly
/// reports, duty reports or review-off work. Nothing here re-derives a rule.

/// The 12 one-press marks; 11 is "10+".
const scoreMarks = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
const scoreTenPlus = 11;

/// The owner's table (migration 193, rule 1), used only when the task came
/// without `score_levels`.
const defaultScoreLevels = <Map<String, Object>>[
  {
    'level_code': 'VUOT_MUC',
    'label': 'Vượt mức',
    'min_score': 11,
    'max_score': 11,
    'kpi_points': 2,
  },
  {
    'level_code': 'TOT',
    'label': 'Tốt',
    'min_score': 9,
    'max_score': 10,
    'kpi_points': 1,
  },
  {
    'level_code': 'DAT',
    'label': 'Đạt',
    'min_score': 7,
    'max_score': 8,
    'kpi_points': 0,
  },
  {
    'level_code': 'CHUA_DAT',
    'label': 'Chưa đạt',
    'min_score': 5,
    'max_score': 6,
    'kpi_points': -1,
  },
  {
    'level_code': 'KHONG_DAT',
    'label': 'Không đạt',
    'min_score': 0,
    'max_score': 4,
    'kpi_points': -2,
  },
];

/// Server reason codes meaning "this piece is never scored": no "Chưa chấm".
const scoreNotCounted = {
  'review_off',
  'report_task',
  'duty_report',
  'no_approver',
  'not_done',
  'not_approved',
  'not_found',
  'own_work',
};

int _int(Object? v) {
  if (v is num) return v.toInt();
  final t = '${v ?? ''}'.trim();
  if (t == '10+') return scoreTenPlus;
  return int.tryParse(t) ?? 0;
}

String _str(Object? v) => v == null ? '' : '$v'.trim();

String scoreText(int n) => n == scoreTenPlus ? '10+' : '$n';

String pointsText(Object? p) {
  final n = _int(p);
  return n > 0 ? '+$n' : '$n';
}

List<Map> scoreLevelsOf(Map? task) {
  final l = task?['score_levels'];
  return l is List && l.isNotEmpty
      ? l.whereType<Map>().toList()
      : defaultScoreLevels;
}

Map? levelFor(int n, List<Map> levels) {
  for (final l in levels) {
    if (n >= _int(l['min_score']) && n <= _int(l['max_score'])) return l;
  }
  return null;
}

/// "8 · Đạt · KPI 0", "10+ · Vượt mức · KPI +2".
String scoreChipText(Map s) {
  final text = _scoreTextOf(s);
  final pts = _str(s['points_text']).isNotEmpty
      ? _str(s['points_text'])
      : pointsText(s['kpi_points']);
  final label = _labelOf(s);
  return '$text${label.isEmpty ? '' : ' · $label'} · KPI $pts';
}

String _scoreTextOf(Map s) =>
    _str(s['text']).isNotEmpty ? _str(s['text']) : scoreText(_int(s['score']));

String _labelOf(Map s) =>
    _str(s['label']).isNotEmpty ? _str(s['label']) : _str(s['level_code']);

/// What a saved score says in a snack (as the web's toast). Never prints
/// "null": a field the server left out falls back, and an answer with no
/// score at all still says it was saved.
String scoreSavedText(Map<String, dynamic> r) {
  final s = r['score'];
  if (s is! Map || (s['score'] == null && _str(s['text']).isEmpty)) {
    return 'Đã lưu mức độ.';
  }
  final rep = r['replaced'];
  if (rep is Map && (rep['score'] != null || _str(rep['text']).isNotEmpty)) {
    final label = _labelOf(s);
    return 'Đã sửa mức độ: ${_scoreTextOf(rep)} → ${_scoreTextOf(s)}'
        '${label.isEmpty ? '' : ' · $label'}';
  }
  return 'Đã chấm ${scoreChipText(s)}';
}

enum ScoreShow { none, chip, unscored, picker, prescore }

/// What a person's card shows, from the server's fields only: nothing when
/// the server attached none (the viewer is not a reviewer, e.g. the scored
/// person), the chip when scored, the picker for the approver who has not
/// scored yet, "Chưa chấm" for another reviewer while it is not scored.
///
/// Before Duyệt (server `can_prescore`, owner 2026-12-05): on a handed-in
/// piece the picker only holds the level; Duyệt saves it.
ScoreShow scoreShowOf(Map a) {
  final st = '${a['status']}';
  if ((st == 'submitted' || st == 'in_review') && a['can_prescore'] == true) {
    return ScoreShow.prescore;
  }
  if ('${a['status']}' != 'done' || !a.containsKey('score_state')) {
    return ScoreShow.none;
  }
  if (a['score'] is Map) return ScoreShow.chip;
  if (a['can_score'] == true) return ScoreShow.picker;
  return scoreNotCounted.contains('${a['score_state']}')
      ? ScoreShow.none
      : ScoreShow.unscored;
}

Color scoreTone(VdTokens vd, Object? levelCode) => switch ('$levelCode') {
  'KHONG_DAT' => vd.danger,
  'CHUA_DAT' => vd.warning,
  'TOT' => vd.success,
  'VUOT_MUC' => vd.primary,
  _ => vd.inkMuted,
};

/// The chip on a person: "8 · Đạt · KPI 0"; a tap (approver only) opens the
/// picker to change it.
class ScoreChip extends StatelessWidget {
  final Map score;
  final VoidCallback? onTap;
  const ScoreChip({super.key, required this.score, this.onTap});

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final c = scoreTone(vd, score['level_code']);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.military_tech_outlined, size: 14, color: c),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              scoreChipText(score),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c,
              ),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.edit_outlined, size: 14, color: c),
          ],
        ],
      ),
    );
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      label: 'Mức độ ${scoreChipText(score)}. Bấm để sửa',
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('score-chip'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: chip,
      ),
    );
  }
}

/// The one-press picker 0…10 and 10+ for one approved person.
class ScorePicker extends StatelessWidget {
  final String name;
  final List<Map> levels;

  /// The saved score (null: not scored yet).
  final Map? current;
  final bool busy;
  final String? error;
  final ValueChanged<int> onPick;
  final VoidCallback? onClose;

  /// Before Duyệt: nothing is saved by a press. [pending] is the level held
  /// (null: none yet); pressing it again lets go of it.
  final bool prescore;
  final int? pending;
  const ScorePicker({
    super.key,
    required this.name,
    required this.levels,
    required this.onPick,
    this.current,
    this.busy = false,
    this.error,
    this.onClose,
    this.prescore = false,
    this.pending,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final cur = prescore
        ? pending
        : (current == null ? null : _int(current!['score']));
    final curLevel = cur == null ? null : levelFor(cur, levels);
    final state = prescore
        ? (cur == null
              ? 'Chưa chọn mức · chọn một mức rồi bấm Duyệt để lưu (có thể bỏ qua)'
              : 'Đã chọn ${scoreText(cur)} · ${curLevel?['label'] ?? ''} · '
                    'KPI ${pointsText(curLevel?['kpi_points'])} · sẽ lưu khi bấm '
                    'Duyệt · bấm lại mức này để bỏ chọn')
        : cur == null
        ? 'Chưa chấm · bấm một mức để lưu (có thể bỏ qua)'
        : 'Đã chấm ${scoreText(cur)} · ${curLevel?['label'] ?? ''} · '
              'KPI ${pointsText(curLevel?['kpi_points'])} · bấm mức khác để sửa';
    final legend =
        (levels.toList()..sort(
              (a, b) => _int(a['min_score']).compareTo(_int(b['min_score'])),
            ))
            .map((l) {
              final lo = _int(l['min_score']);
              final hi = _int(l['max_score']);
              final r = lo == hi
                  ? scoreText(lo)
                  : '${scoreText(lo)}–${scoreText(hi)}';
              return '$r ${_str(l['label'])} (${pointsText(l['kpi_points'])})';
            })
            .join(' · ');
    return Container(
      key: const ValueKey('score-picker'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: vd.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: vd.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name.isEmpty
                      ? 'Mức độ hoàn thành'
                      : 'Mức độ hoàn thành · $name',
                  style: TextStyle(fontWeight: FontWeight.w600, color: vd.ink),
                ),
              ),
              if (busy)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              if (onClose != null && !busy)
                IconButton(
                  tooltip: 'Đóng',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in scoreMarks)
                _mark(vd, n, n == cur, levelFor(n, levels)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            error ?? state,
            style: TextStyle(
              fontSize: 12,
              color: error != null ? vd.danger : vd.inkMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(legend, style: TextStyle(fontSize: 11, color: vd.inkMuted)),
        ],
      ),
    );
  }

  Widget _mark(VdTokens vd, int n, bool on, Map? level) {
    final c = scoreTone(vd, level?['level_code']);
    return Semantics(
      button: true,
      selected: on,
      label:
          '${scoreText(n)}, ${level?['label'] ?? ''}, KPI ${pointsText(level?['kpi_points'])}',
      excludeSemantics: true,
      child: SizedBox(
        width: 44,
        height: 40,
        child: Material(
          color: on ? c : vd.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: c),
          ),
          child: InkWell(
            key: ValueKey('score-${scoreText(n)}'),
            borderRadius: BorderRadius.circular(8),
            onTap: busy || (on && !prescore) ? null : () => onPick(n),
            child: Center(
              child: Text(
                scoreText(n),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: on ? vd.surface : c,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
