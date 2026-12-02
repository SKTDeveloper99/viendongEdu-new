import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/core/network/ems_exception.dart';
import 'package:viendongedu2_flutter/data/student_exam_repository.dart';
import 'package:viendongedu2_flutter/features/student_exam/student_exam_view_model.dart';
import 'package:viendongedu2_flutter/models/crm_student_exams.dart';

CrmStudentExam _e(String id, String sem, int day) => CrmStudentExam(
  examId: id,
  examDate: DateTime(2026, 11, day),
  semesterCode: sem,
  subjectName: 'Môn $id',
);

class _FakeRepo extends StudentExamRepository {
  final asked = <String?>[];
  Future<CachedExams> Function(String? semester) onExams;
  _FakeRepo(this.onExams);

  @override
  Future<CachedExams> exams({String? semester}) {
    asked.add(semester);
    return onExams(semester);
  }
}

CachedExams _ok(List<CrmStudentExam> exams, {bool fresh = true}) => (
  data: CrmStudentExamsView(semesterCode: '', exams: exams),
  savedAt: DateTime(2026, 11, 1, 9),
  fresh: fresh,
);

void main() {
  final all = [_e('a', '252', 3), _e('b', '261', 9), _e('c', '261', 5)];

  test('load sorts newest first and lists semesters newest first', () async {
    final vm = StudentExamViewModel(_FakeRepo((_) async => _ok(all)));
    await vm.load();
    expect(vm.loading, isFalse);
    expect(vm.exams.map((e) => e.exam.examId), ['b', 'c', 'a']);
    expect(vm.semesters.map((s) => s.hkma), ['261', '252']);
    expect(vm.selectedHkma, '');
    expect(vm.staleAt, isNull);
  });

  test('an offline copy is labelled stale with its save time', () async {
    final vm = StudentExamViewModel(
      _FakeRepo((_) async => _ok(all, fresh: false)),
    );
    await vm.load();
    expect(vm.staleAt, DateTime(2026, 11, 1, 9));
  });

  test(
    'selecting a semester reads it; selecting all needs no request',
    () async {
      final repo = _FakeRepo(
        (s) async =>
            s == null ? _ok(all) : _ok([_e('b', '261', 9), _e('d', '261', 1)]),
      );
      final vm = StudentExamViewModel(repo);
      await vm.load();
      await vm.select('261');
      expect(repo.asked, [null, '261']);
      expect(vm.exams.map((e) => e.exam.examId), ['b', 'd']);
      await vm.select('');
      expect(repo.asked, [null, '261']);
      expect(vm.exams.map((e) => e.exam.examId), ['a', 'b', 'd']);
    },
  );

  test(
    'a failed semester read empties the list and sets the message',
    () async {
      final vm = StudentExamViewModel(
        _FakeRepo((s) async {
          if (s != null) throw EmsException('Lỗi thử nghiệm');
          return _ok(all);
        }),
      );
      await vm.load();
      await vm.select('252');
      expect(vm.error, 'Lỗi thử nghiệm');
      expect(vm.exams, isEmpty);
      expect(vm.switchingSemester, isFalse);
    },
  );

  test('a failed first load sets the message and no semesters', () async {
    final vm = StudentExamViewModel(
      _FakeRepo((_) async => throw EmsException('Lỗi thử nghiệm')),
    );
    await vm.load();
    expect(vm.error, 'Lỗi thử nghiệm');
    expect(vm.loading, isFalse);
    expect(vm.semesters, isEmpty);
  });

  test('a 401 sets the auth flag and leaves the screen as it was', () async {
    final vm = StudentExamViewModel(
      _FakeRepo((_) async => throw EmsException('x', statusCode: 401)),
    );
    await vm.load();
    expect(vm.authError, isNotNull);
    expect(vm.loading, isTrue);
    expect(vm.error, isNull);
  });

  test('an older answer never overwrites a newer one', () async {
    var calls = 0;
    final vm = StudentExamViewModel(
      _FakeRepo((_) async {
        final n = ++calls;
        if (n == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return _ok([_e('old', '251', 1)]);
        }
        return _ok(all);
      }),
    );
    final a = vm.load();
    final b = vm.load();
    await Future.wait([a, b]);
    expect(vm.exams.map((e) => e.exam.examId), ['b', 'c', 'a']);
  });
}
