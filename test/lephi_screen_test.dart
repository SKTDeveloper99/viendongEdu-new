// Lệ phí (student fees) screen — characterization. Written against the old
// lib/features/lephi/lephi_screen.dart; only the import path changed after the move
// to lib/features/lephi. Fixtures fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/features/lephi/lephi_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';

const _json = {'content-type': 'application/json; charset=utf-8'};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance.emsToken = 'test-token';
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance.emsToken = null;
  });

  Future<void> open(
    WidgetTester t,
    http.Client client, {
    bool settle = true,
  }) async {
    CrmApiService.client = client;
    await t.pumpWidget(
      MaterialApp(
        routes: {'/login': (_) => const Scaffold(body: Text('LOGIN'))},
        home: const LePhiScreen(),
      ),
    );
    if (settle) {
      await t.pumpAndSettle();
    } else {
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }
  }

  MockClient fees(Map<String, dynamic> body) => MockClient(
    (_) async => http.Response(jsonEncode(body), 200, headers: _json),
  );

  testWidgets('shows the server totals and every fee row as sent', (t) async {
    await open(
      t,
      fees({
        'totals': {'le_phi_khac': 1500000, 'mien_giam_khen_thuong': -25000},
        'items': [
          {
            'loai_phieu_thu': 'Lệ phí thử nghiệm',
            'semester_code': '261',
            'so_tien': 1500000,
            'ngay_nop': '2026-03-05T05:00:00Z',
            'ghi_chu': 'Ghi chú thử',
          },
          {'so_tien': null},
        ],
      }),
    );
    expect(find.text('Lệ phí'), findsOneWidget);
    expect(find.text('Lệ phí khác'), findsOneWidget);
    expect(find.text('1.500.000 đ'), findsNWidgets(2)); // total + row
    expect(find.text('Miễn giảm/khen thưởng: -25.000 đ'), findsOneWidget);
    expect(find.text('Lệ phí thử nghiệm'), findsOneWidget);
    expect(find.text('261'), findsOneWidget);
    expect(find.text('Ghi chú thử'), findsOneWidget);
    expect(find.text('Chưa xác định'), findsOneWidget); // unknown row amount
    expect(find.text('–'), findsWidgets); // missing type/semester/date
    expect(find.textContaining('Có phiếu thu cần rà soát'), findsNothing);
  });

  testWidgets('a zero waiver line is hidden', (t) async {
    await open(
      t,
      fees({
        'totals': {'le_phi_khac': 0, 'mien_giam_khen_thuong': 0},
        'items': [
          {'loai_phieu_thu': 'X', 'so_tien': 10},
        ],
      }),
    );
    expect(find.textContaining('Miễn giảm'), findsNothing);
  });

  testWidgets('a contaminated paid side shows the review warning', (t) async {
    await open(
      t,
      fees({
        'totals': {'le_phi_khac': 1, 'paid_side_contaminated': true},
        'items': [
          {'loai_phieu_thu': 'X', 'so_tien': 1},
        ],
      }),
    );
    expect(find.textContaining('Có phiếu thu cần rà soát'), findsOneWidget);
  });

  testWidgets('no items reads "Không có lệ phí"', (t) async {
    await open(t, fees({'totals': {}, 'items': []}));
    expect(find.text('Không có lệ phí'), findsOneWidget);
  });

  testWidgets('a failure shows the message and "Thử lại" reloads', (t) async {
    var calls = 0;
    await open(
      t,
      MockClient((_) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            '{"message":"Lỗi thử nghiệm"}',
            422,
            headers: _json,
          );
        }
        return http.Response(
          jsonEncode({
            'totals': {'le_phi_khac': 5},
            'items': [
              {'loai_phieu_thu': 'Sau khi thử lại', 'so_tien': 5},
            ],
          }),
          200,
          headers: _json,
        );
      }),
    );
    expect(find.text('Lỗi thử nghiệm'), findsOneWidget);
    await t.tap(find.text('Thử lại'));
    await t.pumpAndSettle();
    expect(find.text('Sau khi thử lại'), findsOneWidget);
    expect(find.text('Lỗi thử nghiệm'), findsNothing);
  });

  testWidgets('a 401 signs out to the login screen', (t) async {
    await open(
      t,
      MockClient(
        (_) async => http.Response('{"error":"x"}', 401, headers: _json),
      ),
      settle: false,
    );
    await t.runAsync(() async {
      while (AppSession.instance.hasEms) {
        await Future<void>.delayed(Duration.zero);
      }
    });
    await t.pumpAndSettle();
    expect(find.text('LOGIN'), findsOneWidget);
  });
}
