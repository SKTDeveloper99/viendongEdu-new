import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';

/// One photo of a [PhotoViewer]: it downloads only when its page is reached.
class ViewerPhoto {
  const ViewerPhoto({
    required this.name,
    required this.type,
    required this.load,
    this.heroTag,
  });

  final String name;

  /// MIME type, handed to the phone's own viewer.
  final String type;

  /// Fetches the file (a cached copy is fine); called once per page and retry.
  final Future<File> Function() load;

  /// Same tag on the thumbnail gives the open/close flight.
  final Object? heroTag;
}

/// Hands a saved file to the phone's own viewer (open_filex).
Future<void> openFileOutside(
  BuildContext context,
  String path,
  String type,
) async {
  final r = await OpenFilex.open(path, type: type);
  if (!context.mounted || r.type == ResultType.done) return;
  showErrorSnack(
    context,
    r.type == ResultType.noAppToOpen
        ? 'Máy chưa có ứng dụng mở loại tệp này.'
        : 'Không mở được tệp.',
  );
}

/// Full-screen photo gallery: swipe between photos, pinch to zoom, counter
/// and file name in the bar.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.photos, this.initialIndex = 0})
    : assert(photos.length > 0);

  final List<ViewerPhoto> photos;
  final int initialIndex;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _controller;
  late int _index;
  final _loads = <int, Future<File>>{};

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.photos.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<File> _fileOf(int i) => _loads.putIfAbsent(i, widget.photos[i].load);

  Future<void> _openOutside() async {
    final photo = widget.photos[_index];
    try {
      final file = await _fileOf(_index);
      if (!mounted) return;
      await openFileOutside(context, file.path, photo.type);
    } catch (_) {
      if (mounted) showErrorSnack(context, 'Không mở được tệp.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final black = vd.scrim.withAlpha(255);
    final many = widget.photos.length > 1;
    return Theme(
      data: Theme.of(context).copyWith(
        appBarTheme: AppBarTheme(
          backgroundColor: black,
          foregroundColor: vd.onPrimary,
          surfaceTintColor: black,
        ),
      ),
      child: Scaffold(
        backgroundColor: black,
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.photos[_index].name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
              if (many)
                Text(
                  '${_index + 1}/${widget.photos.length}',
                  key: const ValueKey('photo-counter'),
                  style: const TextStyle(fontSize: 12),
                ),
            ],
          ),
          actions: [
            IconButton(
              key: const ValueKey('photo-open-outside'),
              tooltip: 'Mở bằng ứng dụng khác',
              icon: const Icon(Icons.open_in_new),
              onPressed: _openOutside,
            ),
          ],
        ),
        body: PageView.builder(
          controller: _controller,
          itemCount: widget.photos.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => _PhotoPage(
            photo: widget.photos[i],
            load: () => _fileOf(i),
            retry: () => setState(() {
              _loads.remove(i);
            }),
          ),
        ),
      ),
    );
  }
}

class _PhotoPage extends StatelessWidget {
  const _PhotoPage({
    required this.photo,
    required this.load,
    required this.retry,
  });

  final ViewerPhoto photo;
  final Future<File> Function() load;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return FutureBuilder<File>(
      future: load(),
      builder: (ctx, snap) {
        if (snap.hasError) {
          return _Notice(
            vd: vd,
            text: 'Không tải được ảnh này.',
            action: 'Thử lại',
            onPressed: retry,
          );
        }
        final file = snap.data;
        if (file == null) {
          return Center(child: CircularProgressIndicator(color: vd.onPrimary));
        }
        Widget image = Image.file(
          file,
          fit: BoxFit.contain,
          // HEIC / SVG on Android: the phone's own viewer may know it.
          errorBuilder: (c, _, _) => _Notice(
            vd: vd,
            text: 'Máy không hiển thị được ảnh này trong ứng dụng.',
            action: 'Mở bằng ứng dụng khác',
            onPressed: () => openFileOutside(c, file.path, photo.type),
          ),
        );
        if (photo.heroTag != null) {
          image = Hero(tag: photo.heroTag!, child: image);
        }
        return InteractiveViewer(
          maxScale: 5,
          child: SizedBox.expand(child: Center(child: image)),
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.vd,
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final VdTokens vd;
  final String text;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: vd.onPrimary),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: onPressed, child: Text(action)),
        ],
      ),
    ),
  );
}
