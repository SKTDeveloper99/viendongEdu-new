import 'package:flutter/services.dart';

const _richMarker = '<!--task-rich-v1-->';

String richDescription(String text) {
  if (!text.contains('**') &&
      !text.split('\n').any((line) => line.startsWith('- '))) {
    return text;
  }
  final lines = text.split('\n');
  final out = <String>[];
  final bullets = <String>[];
  void flushBullets() {
    if (bullets.isNotEmpty) {
      out.add(
        '<ul>${bullets.map((line) => '<li>${_format(line)}</li>').join()}</ul>',
      );
      bullets.clear();
    }
  }

  for (final line in lines) {
    if (line.startsWith('- ')) {
      bullets.add(line.substring(2));
    } else {
      flushBullets();
      out.add(_format(line));
    }
  }
  flushBullets();
  return '$_richMarker${out.join('<br>')}';
}

String _format(String text) {
  final escaped = text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
  return escaped.replaceAllMapped(
    RegExp(r'\*\*(.*?)\*\*'),
    (m) => '<b>${m[1]}</b>',
  );
}

TextEditingValue boldSelection(TextEditingValue v) {
  final selection = v.selection;
  final start = selection.isValid ? selection.start : v.text.length;
  final end = selection.isValid ? selection.end : v.text.length;
  final selected = v.text.substring(start, end);
  final replacement = '**$selected**';
  final text = v.text.replaceRange(start, end, replacement);
  final cursor = start + (selected.isEmpty ? 2 : replacement.length);
  return v.copyWith(
    text: text,
    selection: TextSelection.collapsed(offset: cursor),
    composing: TextRange.empty,
  );
}

TextEditingValue bulletLines(TextEditingValue v) {
  final text = v.text;
  final selection = v.selection.isValid
      ? v.selection
      : TextSelection.collapsed(offset: text.length);
  final start = selection.start;
  final end = selection.end;
  final lineStart = text.lastIndexOf('\n', start == 0 ? 0 : start - 1) + 1;
  final newline = text.indexOf('\n', end);
  final lineEnd = newline < 0 ? text.length : newline;
  final segment = text.substring(lineStart, lineEnd);
  final lines = segment.split('\n');
  final toggleOff = lines.every((line) => line.startsWith('- '));
  final changed = lines
      .map((line) => toggleOff ? line.substring(2) : '- $line')
      .join('\n');
  final updated = text.replaceRange(lineStart, lineEnd, changed);
  final delta = changed.length - segment.length;
  return v.copyWith(
    text: updated,
    selection: TextSelection(
      baseOffset:
          selection.baseOffset +
          (selection.baseOffset >= lineStart ? (toggleOff ? -2 : 2) : 0),
      extentOffset:
          selection.extentOffset +
          (selection.extentOffset >= lineStart
              ? (toggleOff ? delta : changed.length - segment.length)
              : 0),
    ),
    composing: TextRange.empty,
  );
}
