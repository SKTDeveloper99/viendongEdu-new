// Deadlines read in Vietnam's time wherever the phone is. Run also with TZ set
// to another country: TZ=Australia/Sydney flutter test test/vn_time_label_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/features/work/work_api.dart';

void main() {
  test('a server time is shown in Vietnam time', () {
    expect(dueLabel('2027-01-15T03:00:00.000Z'), 'hạn 10:00 15/01');
    expect(dueLabel('2027-01-15T23:30:00+07:00'), 'hạn 23:30 15/01');
    expect(whenLabel('2027-01-15T20:00:00Z'), '03:00 16/01');
  });
  test('a time just picked on the phone stays as picked; empty is empty', () {
    final picked = DateTime(2027, 1, 15, 17).toIso8601String();
    expect(dueLabel(picked), 'hạn 17:00 15/01');
    expect(dueLabel(null), '');
  });
}
