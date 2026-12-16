import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:image/image.dart' as img;

/// Makes a phone photo small enough to send: a camera hands over 3–8 MB; the
/// school needs a legible picture, not every pixel. Used by [EmsUpload.files]
/// for every JPEG / PNG / WebP it sends.
///
/// Rules: the longest side is cut to [maxEdge] (never enlarged); the picture
/// is turned upright by its EXIF tag first (re-saving drops the tag); a
/// picture that is already small ([keepBelowBytes]) and not too big is sent
/// as it is; a result that is not smaller than the original is dropped for the
/// original. A file this cannot read (HEIC, a damaged file) is sent unchanged:
/// shrinking never makes an upload fail.
abstract final class ImageShrink {
  static const int maxEdge = 2048;
  static const int keepBelowBytes = 800 * 1024;
  static const int jpegQuality = 85;

  static const _exts = {'jpg', 'jpeg', 'png', 'webp'};

  static bool applies(String filename) {
    final dot = filename.lastIndexOf('.');
    return dot >= 0 &&
        _exts.contains(filename.substring(dot + 1).toLowerCase());
  }

  /// The bytes and file name to send. Runs the decode off the UI isolate.
  static Future<({List<int> bytes, String filename})> shrink(
    List<int> bytes,
    String filename,
  ) async {
    if (!applies(filename)) return (bytes: bytes, filename: filename);
    try {
      final out = await compute(_shrinkSync, (
        bytes: Uint8List.fromList(bytes),
        filename: filename,
      ));
      return out ?? (bytes: bytes, filename: filename);
    } catch (_) {
      return (bytes: bytes, filename: filename);
    }
  }

  @visibleForTesting
  static ({List<int> bytes, String filename})? shrinkSyncForTest(
    Uint8List bytes,
    String filename,
  ) => _shrinkSync((bytes: bytes, filename: filename));

  static ({List<int> bytes, String filename})? _shrinkSync(
    ({Uint8List bytes, String filename}) job,
  ) {
    try {
      var image = img.decodeImage(job.bytes);
      if (image == null) return null;
      final longest = image.width > image.height ? image.width : image.height;
      if (longest <= maxEdge && job.bytes.length <= keepBelowBytes) return null;
      image = img.bakeOrientation(image);
      if (longest > maxEdge) {
        image = image.width >= image.height
            ? img.copyResize(image, width: maxEdge)
            : img.copyResize(image, height: maxEdge);
      }
      final dot = job.filename.lastIndexOf('.');
      final stem = dot < 0 ? job.filename : job.filename.substring(0, dot);
      final png = image.hasAlpha && job.filename.toLowerCase().endsWith('.png');
      final out = png
          ? img.encodePng(image)
          : img.encodeJpg(image, quality: jpegQuality);
      if (out.length >= job.bytes.length && longest <= maxEdge) return null;
      return (bytes: out, filename: png ? job.filename : '$stem.jpg');
    } catch (_) {
      return null;
    }
  }
}
