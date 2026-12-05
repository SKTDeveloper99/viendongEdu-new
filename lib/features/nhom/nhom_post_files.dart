import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../services/ems_upload.dart';
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import '../common/photo_viewer.dart';
import '../work/open_attachment.dart';

/// Photos and files on a Nhóm post, the app half of the web's compose box
/// (CRM `public/js/pages/nhom/feed.js`). Posts are text on the server: each
/// file goes to the group's Tệp shelf (`POST /spaces/:id/files`) and the post
/// names them on its last line, "📎 Tệp: a.pdf · b.jpg". The feed turns that
/// line back into photos and file buttons.
const postFilesMark = '📎 Tệp: ';

/// At most this many files on one post (the web's limit).
const postFilesMax = 10;

/// A post's words and the file names of its last line (none: [body] as is).
({String text, List<String> files}) splitPostFiles(String body) {
  final at = body.lastIndexOf(postFilesMark);
  if (at < 0 || body.substring(at).contains('\n')) {
    return (text: body, files: const []);
  }
  final names = [
    for (final n in body.substring(at + postFilesMark.length).split(' · '))
      if (n.trim().isNotEmpty) n.trim(),
  ];
  if (names.isEmpty) return (text: body, files: const []);
  return (text: body.substring(0, at).trimRight(), files: names);
}

/// The body to post: the words, then the files' line.
String joinPostFiles(String text, List<String> names) => names.isEmpty
    ? text
    : '${text.isEmpty ? '' : '$text\n'}$postFilesMark${names.join(' · ')}';

const _imageExt = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif'};

bool isImageName(String name) {
  final dot = name.lastIndexOf('.');
  return dot >= 0 && _imageExt.contains(name.substring(dot + 1).toLowerCase());
}

/// The name a refused upload already has on the shelf, or null when the
/// refusal is something else. The server refuses bytes the group already
/// holds (409) and names the file; the post can simply point at it.
String? shelfNameOfDuplicate(String message, String sentName) {
  if (message.contains('giống hệt phiên bản')) return sentName;
  final m = RegExp('đã có trong nhóm với tên “(.+)”').firstMatch(message);
  return m?.group(1);
}

/// The feed's photos: one download per file id on this screen, at most
/// [parallel] at a time (the feed builds every post at once), kept on the
/// phone across openings.
class PostFileThumbs {
  PostFileThumbs({this.parallel = 3});
  final int parallel;
  final _got = <String, Future<File>>{};
  int _running = 0;
  final _queue = <Completer<void>>[];

  Future<File> of(String spaceId, String fileId, String name) =>
      _got.putIfAbsent(fileId, () => _limited(spaceId, fileId, name));

  Future<File> _limited(String spaceId, String fileId, String name) async {
    if (_running >= parallel) {
      final turn = Completer<void>();
      _queue.add(turn);
      await turn.future; // a finished download hands its slot over
    } else {
      _running++;
    }
    try {
      return await EmsUpload.download(
        '/spaces/$spaceId/files/$fileId',
        filename: name,
        key: fileId,
        reuse: true,
      );
    } finally {
      if (_queue.isNotEmpty) {
        _queue.removeAt(0).complete();
      } else {
        _running--;
      }
    }
  }
}

/// The files of one post: photos as squares, anything else as a button with
/// its name. A tap opens the file (a photo in the app). [shelf] is the
/// group's Tệp shelf by file name; a name no longer there says so.
class PostFiles extends StatelessWidget {
  final String spaceId;
  final List<String> names;
  final Map<String, Map<String, dynamic>> shelf;
  final PostFileThumbs thumbs;
  const PostFiles({
    super.key,
    required this.spaceId,
    required this.names,
    required this.shelf,
    required this.thumbs,
  });

  void _open(BuildContext context, String name) {
    final f = shelf[name];
    if (f == null) {
      showErrorSnack(context, 'Tệp này không còn trong nhóm.');
      return;
    }
    final given = '${f['mime_type'] ?? ''}';
    final photos = _photos();
    final at = photos.indexOf(name);
    openServerFile(
      context,
      '/spaces/$spaceId/files/${f['id']}',
      name: name,
      type: given.isEmpty || given == 'application/octet-stream'
          ? EmsUpload.typeOf(name)
          : given,
      key: '${f['id']}',
      gallery: at < 0 ? null : [for (final n in photos) _viewerPhoto(n)],
      startAt: at < 0 ? 0 : at,
    );
  }

  List<String> _photos() => [
    for (final n in names)
      if (isImageName(n) && shelf[n] != null) n,
  ];

  /// Hero tag shared by a photo's thumbnail and the viewer.
  Object _heroOf(String n) => 'post-photo-${identityHashCode(this)}/$n';

  ViewerPhoto _viewerPhoto(String n) {
    final id = '${shelf[n]!['id']}';
    return ViewerPhoto(
      name: n,
      type: EmsUpload.typeOf(n),
      heroTag: _heroOf(n),
      load: () => thumbs.of(spaceId, id, n),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final photos = _photos();
    final others = [
      for (final n in names)
        if (!photos.contains(n)) n,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final n in photos)
                  Semantics(
                    button: true,
                    label: 'Ảnh $n. Bấm để xem',
                    excludeSemantics: true,
                    child: InkWell(
                      key: ValueKey('post-photo-$n'),
                      onTap: () => _open(context, n),
                      borderRadius: BorderRadius.circular(8),
                      child: _photo(vd, n),
                    ),
                  ),
              ],
            ),
          ),
        for (final n in others)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              key: ValueKey('post-file-$n'),
              onPressed: () => _open(context, n),
              icon: const Icon(Icons.attach_file, size: 18),
              label: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
      ],
    );
  }

  Widget _photo(VdTokens vd, String name) {
    final size = names.length == 1 ? 180.0 : 104.0;
    final blank = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: vd.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: vd.hairline),
      ),
      child: Icon(Icons.image_outlined, color: vd.inkFaint),
    );
    return FutureBuilder<File>(
      future: thumbs.of(spaceId, '${shelf[name]!['id']}', name),
      builder: (_, snap) => snap.hasData
          ? Hero(
              tag: _heroOf(name),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  snap.data!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  cacheWidth: 360,
                  errorBuilder: (_, _, _) => blank,
                ),
              ),
            )
          : blank,
    );
  }
}
