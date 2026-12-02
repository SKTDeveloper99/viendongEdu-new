import 'package:flutter/foundation.dart';

import '../../components/student_exam_card.dart';
import '../../core/network/ems_exception.dart';
import '../../data/student_exam_repository.dart';
import '../../models/student_notice.dart';

typedef ExamSemester = ({String hkma, String hkten});

/// State of the student "Lịch thi" screen: every exam, the semester shown,
/// and the stale/notice lines. Exam values are kept exactly as sent.
class StudentExamViewModel extends ChangeNotifier {
  final StudentExamRepository _repository;
  StudentExamViewModel(this._repository);

  // Bản toàn bộ lịch sử (không lọc học kỳ) — dùng để dựng danh sách học kỳ
  // trong dropdown và làm nội dung của lựa chọn "Tất cả".
  List<ExamItem> _allExams = [];
  // Những gì đang hiện trên màn — bằng _allExams khi _selectedHkma rỗng
  // ("Tất cả"), hoặc kết quả một lần gọi lọc riêng theo học kỳ đã chọn.
  List<ExamItem> _displayExams = [];
  List<ExamSemester> _semesters = [];
  String _selectedHkma = ''; // '' = Tất cả các học kỳ
  bool _loading = true;
  bool _switchingSemester = false;
  String? _error;
  Object? _authError;
  int _request = 0;
  bool _disposed = false;
  DateTime? _staleAt;
  DateTime? _allStaleAt;
  List<StudentNotice> _notices = const [];

  List<ExamItem> get exams => _displayExams;
  List<ExamSemester> get semesters => _semesters;
  String get selectedHkma => _selectedHkma;
  bool get loading => _loading;
  bool get switchingSemester => _switchingSemester;
  String? get error => _error;
  DateTime? get staleAt => _staleAt;
  List<StudentNotice> get notices => _notices;

  /// Set after a 401: the view signs out (the screen stays as it was).
  Object? get authError => _authError;

  static List<ExamItem> _sorted(Iterable<ExamItem> items) =>
      items.toList()..sort((a, b) {
        final da = a.ngayThi ?? DateTime(0);
        final db = b.ngayThi ?? DateTime(0);
        return db.compareTo(da);
      });

  // Load every semester; explicit selections make their own filtered read.
  Future<void> load() async {
    final request = ++_request;
    _loading = true;
    _error = null;
    _authError = null;
    _notify();
    try {
      final r = await _repository.exams();
      final view = r.data;
      final exams = _sorted(view.exams.map(ExamItem.new));

      // Lấy danh sách học kỳ duy nhất, giữ thứ tự mới → cũ
      final seen = <String>{};
      final semesters =
          exams
              .map((e) => (hkma: e.hkma, hkten: e.hkten))
              .where((s) => s.hkma.isNotEmpty && seen.add(s.hkma))
              .toList()
            ..sort((a, b) => b.hkma.compareTo(a.hkma));

      if (_disposed || request != _request) return;
      _staleAt = r.fresh ? null : r.savedAt;
      _allStaleAt = _staleAt;
      _notices = view.notices;
      _allExams = exams;
      _displayExams = exams;
      _semesters = semesters;
      _selectedHkma = '';
      _switchingSemester = false;
      _loading = false;
    } catch (e) {
      if (_disposed || request != _request) return;
      if (e is EmsException && e.statusCode == 401) {
        _authError = e;
      } else {
        _loading = false;
        _switchingSemester = false;
        _error = crmErrorMessage(e);
      }
    }
    _notify();
  }

  /// Pull-to-refresh: reload everything, or the semester being shown.
  Future<void> refresh() =>
      _selectedHkma.isEmpty ? load() : select(_selectedHkma);

  // Reload the selected semester; never relabel the previous semester's data.
  Future<void> select(String hkma) async {
    final request = ++_request;
    _selectedHkma = hkma;
    _error = null;
    _authError = null;
    _switchingSemester = false;
    if (hkma.isEmpty) {
      _displayExams = _allExams;
      _staleAt = _allStaleAt;
      _notify();
      return;
    }
    _switchingSemester = true;
    _notify();
    try {
      final r = await _repository.exams(semester: hkma);
      if (_disposed || request != _request) return;
      _staleAt = r.fresh ? null : r.savedAt;
      _allStaleAt ??= _staleAt;
      _displayExams = _sorted(r.data.exams.map(ExamItem.new));
      final seenIds = <String>{};
      _allExams = [..._allExams.where((e) => e.hkma != hkma), ..._displayExams]
          .where((e) => e.exam.examId.isEmpty || seenIds.add(e.exam.examId))
          .toList();
      _switchingSemester = false;
    } catch (e) {
      if (_disposed || request != _request) return;
      if (e is EmsException && e.statusCode == 401) {
        _authError = e;
      } else {
        _switchingSemester = false;
        _displayExams = [];
        _error = crmErrorMessage(e);
      }
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
