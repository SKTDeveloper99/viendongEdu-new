// Nhóm table photo cells: thumbnails asked with ?size=thumb, at most three
// at a time (the DataTable builds every row at once), and reused from the
// phone on the next opening. Fixtures fictional.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/nhom/table_file_cell.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';
import 'package:viendongedu2_flutter/services/ems_upload.dart';

void main() {
  late Directory dir;
  late String root;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('thumbs');
    root = EmsUpload.filesRoot;
    EmsUpload.filesRoot = dir.path;
  });
  tearDown(() async {
    EmsUpload.filesRoot = root;
    EmsApiService.client = http.Client();
    await dir.delete(recursive: true);
  });

  test(
    'eight photo cells: ?size=thumb, three at a time, then from disk',
    () async {
      var inFlight = 0, most = 0;
      final asked = <Uri>[];
      EmsApiService.client = MockClient((req) async {
        asked.add(req.url);
        inFlight++;
        most = inFlight > most ? inFlight : most;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        inFlight--;
        return http.Response.bytes([1, 2, 3], 200);
      });
      const api = CellFilesApi('s1', 'l1', 'r1', 'c1');
      final files = [
        for (var i = 0; i < 8; i++) {'id': 'f$i', 'name': 'anh$i.jpg'},
      ];
      final first = CellThumbs();
      await Future.wait([for (final f in files) first.of(api, f)]);
      expect(asked, hasLength(8));
      expect(most, lessThanOrEqualTo(3));
      expect(asked.every((u) => u.queryParameters['size'] == 'thumb'), isTrue);

      // The table opened again (a new screen): nothing asked again.
      final again = CellThumbs();
      final f0 = await again.of(api, files.first);
      expect(asked, hasLength(8));
      expect(f0.readAsBytesSync(), [1, 2, 3]);
    },
  );
}
