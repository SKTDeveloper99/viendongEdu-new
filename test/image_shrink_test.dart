import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/ems_upload.dart';
import 'package:viendongedu2_flutter/services/image_shrink.dart';

/// A noisy picture so JPEG cannot squash it to nothing.
Uint8List _jpeg(int w, int h, {int quality = 100}) {
  final r = Random(7);
  final im = img.Image(width: w, height: h);
  for (final p in im) {
    p.setRgb(r.nextInt(256), r.nextInt(256), r.nextInt(256));
  }
  return Uint8List.fromList(img.encodeJpg(im, quality: quality));
}

void main() {
  test('a big photo is cut to the size cap and gets much smaller', () {
    final big = _jpeg(3000, 2000);
    expect(big.length, greaterThan(ImageShrink.keepBelowBytes));
    final out = ImageShrink.shrinkSyncForTest(big, 'Ảnh 1.JPG')!;
    final back = img.decodeImage(Uint8List.fromList(out.bytes))!;
    expect(back.width, ImageShrink.maxEdge);
    expect(back.height, closeTo(1365, 2));
    expect(out.bytes.length, lessThan(big.length));
    expect(out.filename, 'Ảnh 1.jpg');
  });

  test('a tall photo is cut on its height', () {
    final out = ImageShrink.shrinkSyncForTest(_jpeg(1500, 3000), 'a.jpeg')!;
    final back = img.decodeImage(Uint8List.fromList(out.bytes))!;
    expect(back.height, ImageShrink.maxEdge);
  });

  test('a small photo is sent as it is', () {
    final small = _jpeg(200, 200, quality: 60);
    expect(small.length, lessThan(ImageShrink.keepBelowBytes));
    expect(ImageShrink.shrinkSyncForTest(small, 'a.jpg'), isNull);
  });

  test(
    'a file that is not a picture, or not readable, is left alone',
    () async {
      final junk = Uint8List.fromList(List.filled(2 * 1024 * 1024, 1));
      expect(ImageShrink.shrinkSyncForTest(junk, 'a.jpg'), isNull);
      expect(ImageShrink.applies('scan.pdf'), isFalse);
      expect(ImageShrink.applies('x.HEIC'), isFalse);
      final r = await ImageShrink.shrink(junk, 'a.jpg');
      expect(r.bytes, same(junk));
      expect(r.filename, 'a.jpg');
    },
  );

  test('a PNG with transparency stays a PNG', () {
    final im = img.Image(width: 3000, height: 100, numChannels: 4);
    final r = Random(3);
    for (final p in im) {
      p.setRgba(r.nextInt(256), r.nextInt(256), r.nextInt(256), 128);
    }
    final png = Uint8List.fromList(img.encodePng(im));
    final out = ImageShrink.shrinkSyncForTest(png, 'a.png')!;
    expect(out.filename, 'a.png');
    expect(img.decodePng(Uint8List.fromList(out.bytes))!.width, 2048);
  });

  test('EmsUpload sends the shrunk photo, a PDF untouched', () async {
    AppSession.instance.emsToken = 'tok';
    final big = _jpeg(3000, 2000);
    final pdf = Uint8List.fromList(utf8.encode('%PDF-1.4 ${'x' * 3000}'));
    final sent = <int>[];
    CrmApiService.client = MockClient.streaming((req, body) async {
      sent.add((await body.toBytes()).length);
      return http.StreamedResponse(
        Stream.value(utf8.encode('{"ok":true}')),
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(() {
      CrmApiService.client = http.Client();
      AppSession.instance.emsToken = null;
    });
    await EmsUpload.file('/app/gate-upload', bytes: big, filename: 'p.jpg');
    await EmsUpload.file('/app/gate-upload', bytes: pdf, filename: 'd.pdf');
    expect(sent[0], lessThan(big.length));
    expect(sent[1], greaterThan(pdf.length)); // multipart wrapper only
    expect(sent[1], lessThan(pdf.length + 600));
  });

  test('shrinkImages: false keeps the original bytes', () async {
    AppSession.instance.emsToken = 'tok';
    final big = _jpeg(3000, 2000);
    var size = 0;
    CrmApiService.client = MockClient.streaming((req, body) async {
      size = (await body.toBytes()).length;
      return http.StreamedResponse(
        Stream.value(utf8.encode('{"ok":true}')),
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(() {
      CrmApiService.client = http.Client();
      AppSession.instance.emsToken = null;
    });
    await EmsUpload.files(
      '/x',
      files: [(bytes: big, filename: 'p.jpg')],
      shrinkImages: false,
    );
    expect(size, greaterThan(big.length));
  });
}
