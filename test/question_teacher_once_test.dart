// "Đặt câu hỏi" → Giảng viên: one row per teacher even when the server
// lists the teacher once per subject. Fixtures fictional.
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/services/crm_questions_api.dart';

void main() {
  test('a teacher of two subjects is one picker row', () {
    final t = QuestionTarget.fromJson({
      'target_type': 'teacher',
      'label': 'Giảng viên',
      'teachers': [
        {'teacher_id': 7, 'name': 'GV Thử', 'subject_name': 'Môn A'},
        {'teacher_id': 7, 'name': 'GV Thử', 'subject_name': 'Môn B'},
        {'teacher_id': 8, 'name': 'GV Khác', 'subject_name': null},
      ],
    });
    expect(t.teachers.map((x) => x.id), ['7', '8']);
    expect(t.teachers.first.subject, 'Môn A, Môn B');
    expect(t.teachers.last.subject, isNull);
  });
}
