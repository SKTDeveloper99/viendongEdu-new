import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/models/crm_money_tuition.dart';
import 'package:viendongedu2_flutter/screens/tuition_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';

const _noSlip = 'Phòng Kế toán chưa lập phiếu học phí HK261';
const _notApplicable = 'Lớp của bạn không áp dụng học phí theo học kỳ.';

Future<void> _show(
  WidgetTester tester,
  Map<String, dynamic> summary, {
  List<Map<String, dynamic>> payments = const [],
}) async {
  AppSession.instance.emsToken = 'test-token';
  CrmApiService.client = MockClient((request) async {
    final body = request.url.path.endsWith('/tuition')
        ? {'mssv': 'TEST2600001', 'summary': summary, 'payments': payments}
        : {'mssv': 'TEST2600001', 'computable': false};
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
  await tester.pumpWidget(MaterialApp(home: TuitionScreen(key: UniqueKey())));
  await tester.pumpAndSettle();
  expect(find.textContaining('Đang đối chiếu'), findsNothing);
}

Color? _colorOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

void main() {
  tearDown(() => CrmApiService.client = http.Client());

  group('CrmTuitionSummary.fromJson', () {
    test('reads state and labels', () {
      final s = CrmTuitionSummary.fromJson({
        'tuition_state': 'figure',
        'labels': {
          'total': 'T',
          'paid': 'P',
          'left': 'L',
          'left_tone': 'neutral',
        },
      });
      expect(s.tuitionState, 'figure');
      expect(s.labels?.total, 'T');
      expect(s.labels?.paid, 'P');
      expect(s.labels?.left, 'L');
      expect(s.labels?.leftTone, 'neutral');
    });

    test('older server and odd values are tolerated', () {
      final old = CrmTuitionSummary.fromJson({'money_known': true});
      expect(old.tuitionState, isNull);
      expect(old.labels, isNull);
      expect(old.showsFigure, isTrue);
      final odd = CrmTuitionSummary.fromJson({
        'tuition_state': 'what',
        'labels': {'left_tone': 'purple', 'total': 5},
      });
      expect(odd.tuitionState, isNull);
      expect(odd.labels?.leftTone, isNull);
      final bad = CrmTuitionSummary.fromJson({'labels': 'x'});
      expect(bad.labels, isNull);
    });
  });

  testWidgets('figure state shows the numbers and default captions', (
    tester,
  ) async {
    await _show(tester, {
      'tuition_state': 'figure',
      'money_known': true,
      'owedTotal': 5000000,
      'paid': 2000000,
      'balance': 3000000,
    });
    expect(find.text('5.000.000 đ'), findsOneWidget);
    expect(find.text('3.000.000 đ'), findsOneWidget);
    expect(find.text('Tổng học phí phải đóng'), findsOneWidget);
    expect(find.text('Đã đóng'), findsOneWidget);
    expect(find.text('Còn lại'), findsOneWidget);
  });

  testWidgets('labels replace captions; danger tone colours the left amount', (
    tester,
  ) async {
    await _show(tester, {
      'tuition_state': 'figure',
      'money_known': true,
      'owedTotal': 5000000,
      'paid': 2000000,
      'balance': 3000000,
      'labels': {
        'total': 'Tổng học phí từ khi nhập học',
        'paid': 'Đã đóng và được miễn giảm',
        'left': 'Còn phải đóng',
        'left_tone': 'danger',
      },
    });
    expect(find.text('Tổng học phí từ khi nhập học'), findsOneWidget);
    expect(find.text('Đã đóng và được miễn giảm'), findsOneWidget);
    expect(find.text('Còn phải đóng'), findsOneWidget);
    expect(find.text('Còn lại'), findsNothing);
    final paidColor = _colorOf(tester, '2.000.000 đ');
    expect(_colorOf(tester, '3.000.000 đ'), isNot(paidColor));
  });

  testWidgets('neutral tone does not use the danger colour', (tester) async {
    await _show(tester, {
      'tuition_state': 'figure',
      'money_known': true,
      'owedTotal': 100,
      'paid': 150,
      'balance': -50,
      'labels': {'left': 'Đã đóng dư', 'left_tone': 'neutral'},
    });
    expect(find.text('-50 đ'), findsOneWidget);
    // danger was the old colour for this amount
    await _show(tester, {
      'tuition_state': 'figure',
      'money_known': true,
      'owedTotal': 100,
      'paid': 40,
      'balance': 60,
      'labels': {'left_tone': 'danger'},
    });
    final danger = _colorOf(tester, '60 đ');
    await _show(tester, {
      'tuition_state': 'figure',
      'money_known': true,
      'owedTotal': 100,
      'paid': 150,
      'balance': -50,
      'labels': {'left_tone': 'neutral'},
    });
    expect(_colorOf(tester, '-50 đ'), isNot(danger));
  });

  testWidgets('chua_lap_phieu shows the server sentence, no figures', (
    tester,
  ) async {
    await _show(tester, {
      'tuition_state': 'chua_lap_phieu',
      'money_known': false,
      'money_unknown_reason': _noSlip,
      'owedTotal': null,
    });
    expect(find.text(_noSlip), findsOneWidget);
    expect(find.text('Tổng học phí phải đóng'), findsNothing);
    expect(find.text('Đã đóng'), findsNothing);
    expect(find.textContaining(' đ'), findsNothing);
  });

  testWidgets('chua_lap_phieu without a sentence falls back', (tester) async {
    await _show(tester, {
      'tuition_state': 'chua_lap_phieu',
      'money_known': false,
    });
    expect(
      find.text('Phòng Kế toán chưa lập phiếu học phí học kỳ này'),
      findsOneWidget,
    );
  });

  testWidgets('khong_ap_dung shows one quiet line and still lists receipts', (
    tester,
  ) async {
    await _show(
      tester,
      {'tuition_state': 'khong_ap_dung', 'money_known': false},
      payments: [
        {
          'so_tien': 1000,
          'loai_phieu_thu': 'Học phí',
          'ngay_nop': '2026-09-01',
        },
      ],
    );
    expect(find.text(_notApplicable), findsOneWidget);
    expect(find.text('Tổng học phí phải đóng'), findsNothing);
    expect(find.text('Còn lại'), findsNothing);
    expect(find.text('1.000 đ'), findsOneWidget);
  });

  testWidgets('older server: figure unchanged; unknown shows the reason', (
    tester,
  ) async {
    await _show(tester, {
      'money_known': true,
      'owedTotal': 900,
      'paid': 400,
      'balance': 500,
    });
    expect(find.text('900 đ'), findsOneWidget);
    expect(find.text('Tổng học phí phải đóng'), findsOneWidget);
    await _show(tester, {
      'money_known': false,
      'money_unknown_reason': _noSlip,
    });
    expect(find.text(_noSlip), findsOneWidget);
    await _show(tester, {'money_known': false});
    expect(find.text('0 đ'), findsNothing);
  });

  testWidgets('a null amount inside a figure row prints a dash', (
    tester,
  ) async {
    await _show(tester, {
      'tuition_state': 'figure',
      'money_known': true,
      'owedTotal': 900,
      'paid': null,
      'balance': null,
    });
    expect(find.text('—'), findsNWidgets(2));
  });
}
