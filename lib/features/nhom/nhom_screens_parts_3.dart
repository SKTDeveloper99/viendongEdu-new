part of 'nhom_screens.dart';

/// A post on Bảng tin: its words, photos and files.
extension _NhomScreenStatePart3 on _NhomScreenState {
  Future<void> _post() async {
    final text = _postCtrl.text.trim();
    if ((text.isEmpty && _postPicks.isEmpty && _postSent.isEmpty) || _posting) {
      return;
    }
    _set(() => _posting = true);
    try {
      // Files first, one by one; each that arrives leaves the picks, so a
      // resend after a failure sends only what is left.
      final total = _postPicks.length;
      while (_postPicks.isNotEmpty) {
        final f = _postPicks.first;
        final at = total - _postPicks.length + 1;
        _set(() => _postProgress = 'Đang gửi tệp $at/$total…');
        String name;
        try {
          final r = await NhomApi.addFile(
            widget.spaceId,
            await f.read(),
            filename: f.name,
            onProgress: (sent, all) {
              if (!mounted || all <= 0) return;
              final pct = (sent * 100 ~/ all).clamp(0, 100);
              _set(() => _postProgress = 'Đang gửi tệp $at/$total · $pct%');
            },
          );
          name = '${(r['file'] as Map?)?['filename'] ?? f.name}';
        } on EmsException catch (e) {
          // Bytes the group already holds: the post points at that file.
          final have = e.statusCode == 409
              ? shelfNameOfDuplicate(e.message, f.name)
              : null;
          if (have == null) {
            throw EmsException(
              '${f.name}: ${e.message} Bài chưa đăng; bấm gửi lại.',
              statusCode: e.statusCode,
            );
          }
          name = have;
        }
        if (!mounted) return;
        _set(() {
          _postPicks = _postPicks.sublist(1);
          if (!_postSent.contains(name)) _postSent = [..._postSent, name];
        });
      }
      if (mounted) _set(() => _postProgress = null);
      final body = joinPostFiles(text, _postSent);
      final r = await NhomApi.post(
        widget.spaceId,
        body,
        urgent: false,
        requestId: _postIds.forContent(body),
      );
      _postIds.sent();
      _postCtrl.clear();
      _postSent = [];
      if (mounted) {
        showSuccessSnack(
          context,
          r['urgent_error'] != null
              ? 'Đã đăng; chưa đổ chuông: ${r['urgent_error']}'
              : (_postUrgent ? 'Đã đăng và đổ chuông cả nhóm.' : 'Đã đăng.'),
        );
        _set(() => _postUrgent = false);
      }
      await _load();
    } catch (e) {
      if (mounted) await _guard(context, e, (m) => showErrorSnack(context, m));
    } finally {
      if (mounted) {
        _set(() {
          _posting = false;
          _postProgress = null;
        });
      }
    }
  }

  /// "Đính kèm": Chụp ảnh, Ảnh or Tệp, added to the post being written.
  Future<void> _attach() async {
    final pick = await showModalBottomSheet<PickFiles>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Chụp ảnh'),
              onTap: () => Navigator.pop(ctx, widget.takePhoto),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn ảnh'),
              onTap: () => Navigator.pop(ctx, widget.pickPhotos),
            ),
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: const Text('Chọn tệp'),
              onTap: () => Navigator.pop(ctx, widget.pickFiles),
            ),
          ],
        ),
      ),
    );
    if (pick == null) return;
    List<PickedFile> got;
    try {
      got = await pick();
    } catch (_) {
      if (mounted) {
        showErrorSnack(
          context,
          'Không mở được máy ảnh hoặc thư viện. Kiểm tra quyền của ứng dụng.',
        );
      }
      return;
    }
    if (!mounted || got.isEmpty) return;
    final big = got
        .where((f) => (f.size ?? 0) > EmsUpload.maxFileBytes)
        .toList();
    final ok = got.where((f) => !big.contains(f)).toList();
    final room = postFilesMax - _postPicks.length - _postSent.length;
    _set(() => _postPicks = [..._postPicks, ...ok.take(room < 0 ? 0 : room)]);
    if (big.isNotEmpty) {
      showErrorSnack(context, 'Tệp quá lớn (tối đa 25 MB mỗi tệp).');
    } else if (ok.length > room) {
      showErrorSnack(context, 'Mỗi tin tối đa $postFilesMax tệp.');
    }
  }

  List<Widget> _postBody(VdTokens vd, Map<String, dynamic> p) {
    final parts = splitPostFiles(plainDescription(p['body']));
    return [
      if (parts.text.isNotEmpty)
        Text(parts.text, style: TextStyle(color: vd.ink)),
      if (parts.files.isNotEmpty)
        PostFiles(
          spaceId: widget.spaceId,
          names: parts.files,
          shelf: _shelf,
          thumbs: _thumbs,
        ),
    ];
  }
}
