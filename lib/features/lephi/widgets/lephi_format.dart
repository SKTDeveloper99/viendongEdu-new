/// Amounts and dates exactly as the server sent them (law 7): the unknown
/// amount reads "Chưa xác định", never a made-up zero.
String fmtAmount(int? amount) {
  if (amount == null) return 'Chưa xác định';
  final s = amount.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return '${amount < 0 ? '-' : ''}${buf.toString()} đ';
}

String fmtDate(DateTime? d) => d == null
    ? '–'
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
