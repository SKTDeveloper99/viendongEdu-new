/// When a task was given and when it begins (server LAW T-69, owner
/// 2026-11-29), worded as the web's public/js/task-dates.js. The server sends
/// `task.start_on`: `{from: 'line', day, end_day}` for a piece of a Lịch tuần
/// line, `{from: 'given', day}` for anything else.
library;

const _dow = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];

String _two(int n) => n.toString().padLeft(2, '0');

/// "2026-11-12" → "T5 12/11/2026" (the web's tdDay, public/js/task-dates.js).
String startDayLabel(Object? ymd) {
  final s = '${ymd ?? ''}';
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return '';
  final d = DateTime.tryParse('${s}T00:00:00Z');
  if (d == null) return '';
  return '${_dow[d.weekday % 7]} ${s.substring(8)}/${s.substring(5, 7)}/'
      '${s.substring(0, 4)}';
}

/// LAW T-69: "Bắt đầu: T5 12/11/2026 → T4 13/01/2027" for a piece of a Lịch
/// tuần line (`task.start_on.from == 'line'`); '' for anything else, whose
/// start is the day it was given (the "Giao" line already says it).
String startOnLabel(Map task) {
  final s = task['start_on'];
  if (s is! Map || s['from'] != 'line') return '';
  final day = '${s['day'] ?? ''}';
  final first = startDayLabel(day);
  if (first.isEmpty) return '';
  final end = '${s['end_day'] ?? ''}';
  final span = end.compareTo(day) > 0 && startDayLabel(end).isNotEmpty
      ? ' → ${startDayLabel(end)}'
      : '';
  return 'Bắt đầu: $first$span';
}

/// "Giao: 29/11/2026 19:22 · Cao đẳng Viễn Đông" (the web's tdGivenHtml),
/// in Vietnam time whatever the phone's zone; '' without `created_at`.
String givenLabel(Map task) {
  final raw = '${task['created_at'] ?? ''}'.trim();
  final at = DateTime.tryParse(raw);
  if (at == null) return '';
  // A time with a zone (Z, +07:00) is turned into Vietnam time; one without
  // is already Vietnam wall time and is read as it stands.
  final zoned = RegExp(
    r'[T ]\d{2}:\d{2}(:\d{2}(\.\d+)?)?\s*(Z|[+-]\d{2}(:?\d{2})?)$',
    caseSensitive: false,
  ).hasMatch(raw);
  final d = zoned ? at.toUtc().add(const Duration(hours: 7)) : at;
  final by = '${task['created_by_name'] ?? ''}'.trim();
  return 'Giao: ${_two(d.day)}/${_two(d.month)}/${d.year} '
      '${_two(d.hour)}:${_two(d.minute)}${by.isEmpty ? '' : ' · $by'}';
}
