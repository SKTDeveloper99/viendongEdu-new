import 'package:flutter/material.dart';

import '../../services/crm_api_service.dart' show EmsException;
import '../../services/ems_upload.dart';
import '../../utils/snack.dart';
import '../common/photo_viewer.dart';

/// Opens one file of a piece for the giver or the receiver: downloaded with
/// the person's session into the app cache, a photo in the app, anything
/// else handed to the phone's viewer (open_filex).
Future<void> openAttachment(BuildContext context, String taskId, Map f) async {
  final id = '${f['id'] ?? ''}';
  if (id.isEmpty) return;
  final name = '${f['filename'] ?? 'tep'}';
  final given = '${f['mime_type'] ?? ''}';
  final type = given.isEmpty || given == 'application/octet-stream'
      ? EmsUpload.typeOf(name)
      : given;
  await openServerFile(
    context,
    '/v1/tasks/$taskId/attachments/$id',
    name: name,
    type: type,
    key: id,
  );
}

/// Downloads [path] with the person's session, then shows it: a photo in the
/// app (the viewer downloads it itself, with a spinner and a retry), anything
/// else in the phone's own viewer. Used by a piece's files and by a Nhóm
/// table's "Tệp / ảnh" cell. With [gallery] a photo opens that list instead of
/// one photo, starting at [startAt] ([gallery] must then include this photo).
Future<void> openServerFile(
  BuildContext context,
  String path, {
  required String name,
  required String type,
  required String key,
  List<ViewerPhoto>? gallery,
  int startAt = 0,
}) async {
  if (type.startsWith('image/')) {
    await openPhotoViewer(
      context,
      gallery ??
          [
            ViewerPhoto(
              name: name,
              type: type,
              load: () => EmsUpload.download(path, filename: name, key: key),
            ),
          ],
      startAt: startAt,
    );
    return;
  }
  try {
    final file = await EmsUpload.download(path, filename: name, key: key);
    if (!context.mounted) return;
    await openFileOutside(context, file.path, type);
  } on EmsException catch (e) {
    if (context.mounted) showErrorSnack(context, e.message);
  } catch (_) {
    if (context.mounted) showErrorSnack(context, 'Không mở được tệp.');
  }
}

/// Opens the in-app gallery on [photos], starting at [startAt].
Future<void> openPhotoViewer(
  BuildContext context,
  List<ViewerPhoto> photos, {
  int startAt = 0,
}) => Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => PhotoViewer(photos: photos, initialIndex: startAt),
  ),
);
