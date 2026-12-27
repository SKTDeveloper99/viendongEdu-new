/// A deadline with a time of day, in Vietnam wall time whatever the phone's
/// zone (the server stores one instant; the web's form sends
/// `YYYY-MM-DDTHH:mm`). A [DateTime] here is read as the wall clock only.
library;

import 'package:flutter/material.dart';

import '../../components/time_wheel_sheet.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// `2026-12-20T17:00:00+07:00`: the value the server's `due_at` takes.
String vnDueIso(DateTime wall) =>
    '${wall.year}-${_two(wall.month)}-${_two(wall.day)}T'
    '${_two(wall.hour)}:${_two(wall.minute)}:00+07:00';

/// The wall clock in Vietnam of an ISO instant from the server; null when
/// it is empty or unreadable.
DateTime? vnWallOfIso(Object? iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  if (d == null) return null;
  return d.toUtc().add(const Duration(hours: 7));
}

/// Vietnam's clock wherever the phone is; a time without a zone is one just
/// picked on the phone and stays as it is.
DateTime? vnWallOrPicked(Object? iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null || !d.isUtc ? d : d.add(const Duration(hours: 7));
}

/// "17:00 20/12/2026" (the time first, as the phone's lists say it).
String dueWallLabel(DateTime wall) =>
    '${_two(wall.hour)}:${_two(wall.minute)} ${_two(wall.day)}/'
    '${_two(wall.month)}/${wall.year}';

/// Day, then time. Starts on [initial] (or two days ahead at 17:00); the
/// first day offered is today. Null when the person backs out of either step.
Future<DateTime?> pickDueDateTime(
  BuildContext context, {
  DateTime? initial,
}) async {
  final now = DateTime.now();
  final base = initial ?? DateTime(now.year, now.month, now.day + 2, 17);
  final today = DateTime(now.year, now.month, now.day);
  final last = DateTime(now.year + 2, 12, 31);
  final day = await showDatePicker(
    context: context,
    initialDate: base.isBefore(today) ? today : base,
    firstDate: today,
    lastDate: base.isAfter(last) ? DateTime(base.year + 1, 12, 31) : last,
  );
  if (day == null || !context.mounted) return null;
  final time = await pickTimeOfDay(
    context,
    initial: TimeOfDay(hour: base.hour, minute: base.minute),
  );
  if (time == null) return null;
  return DateTime(day.year, day.month, day.day, time.hour, time.minute);
}
