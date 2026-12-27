import 'package:flutter/material.dart';

import '../../services/crm_api_service.dart' show EmsException;
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import '../work/due_time.dart' show vnWallOfIso;
import '../work/file_pick.dart';
import '../work/hand_in_sheet.dart' show PickedFile;
import '../work/open_attachment.dart';
import 'nhom_api.dart';

/// Which picker the "Thêm tệp" sheet asked for: photo, camera or any file.
enum NhomPick { photo, camera, file }

Future<List<PickedFile>> _defaultPick(NhomPick kind) => switch (kind) {
  NhomPick.photo => pickPhotoFilesForHandIn(),
  NhomPick.camera => takePhotoFile(),
  NhomPick.file => pickFilesForHandIn(),
};

/// The group's Tệp shelf (tab "Tệp"): newest first, add, open, remove.
class NhomFilesTab extends StatefulWidget {
  final String spaceId;
  final List<Map<String, dynamic>> files;
  final Future<void> Function() onChanged;
  final Future<List<PickedFile>> Function(NhomPick kind)? pick;

  const NhomFilesTab({
    super.key,
    required this.spaceId,
    required this.files,
    required this.onChanged,
    this.pick,
  });

  @override
  State<NhomFilesTab> createState() => _NhomFilesTabState();
}

class _NhomFilesTabState extends State<NhomFilesTab> {
  String? _progress;

  String _size(Object? raw) {
    final n = int.tryParse('${raw ?? ''}');
    if (n == null) return '';
    if (n < 1024) return '$n B';
    if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(0)} KB';
    return '${(n / 1048576).toStringAsFixed(1)} MB';
  }

  String _when(Object? raw) {
    final d = vnWallOfIso(raw);
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _add() async {
    final kind = await showModalBottomSheet<NhomPick>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in const [
              (NhomPick.photo, Icons.photo_library_outlined, 'Chọn ảnh'),
              (NhomPick.camera, Icons.photo_camera_outlined, 'Chụp ảnh'),
              (NhomPick.file, Icons.attach_file, 'Chọn tệp'),
            ])
              ListTile(
                leading: Icon(o.$2),
                title: Text(o.$3),
                onTap: () => Navigator.pop(c, o.$1),
              ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    try {
      final picked = await (widget.pick ?? _defaultPick)(kind);
      for (var i = 0; i < picked.length; i++) {
        final f = picked[i];
        setState(() => _progress = 'Đang gửi tệp ${i + 1}/${picked.length}');
        await NhomApi.addFile(
          widget.spaceId,
          await f.read(),
          filename: f.name,
          onProgress: (sent, total) {
            if (!mounted || total <= 0) return;
            setState(
              () => _progress =
                  'Đang gửi tệp ${i + 1}/${picked.length} · ${sent * 100 ~/ total}%',
            );
          },
        );
      }
    } catch (e) {
      if (mounted) {
        showErrorSnack(
          context,
          e is EmsException ? e.message : 'Không kết nối được máy chủ.',
        );
      }
    }
    if (mounted) setState(() => _progress = null);
    await widget.onChanged();
  }

  Future<void> _remove(Map<String, dynamic> f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xoá tệp này khỏi nhóm?'),
        content: Text('${f['filename'] ?? ''}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Thôi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await NhomApiFileShelf.removeFile(widget.spaceId, '${f['id']}');
    } catch (e) {
      if (mounted) {
        showErrorSnack(
          context,
          e is EmsException ? e.message : 'Không kết nối được máy chủ.',
        );
      }
    }
    await widget.onChanged();
  }

  Widget _row(VdTokens vd, Map<String, dynamic> f) {
    final versions = int.tryParse('${f['version_count'] ?? 1}') ?? 1;
    final who = '${f['uploader_name'] ?? ''}'.trim();
    final bits = [
      if (who.isNotEmpty) who,
      _when(f['created_at']),
      _size(f['size_bytes']),
      if (versions > 1) 'v$versions',
    ].where((s) => s.isNotEmpty).join(' · ');
    final name = '${f['filename'] ?? ''}';
    return ListTile(
      key: ValueKey('shelf-${f['id']}'),
      leading: Icon(Icons.insert_drive_file_outlined, color: vd.inkMuted),
      title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(bits, style: TextStyle(color: vd.inkMuted)),
      trailing: f['can_remove'] == true
          ? PopupMenuButton<String>(
              key: ValueKey('shelf-menu-${f['id']}'),
              onSelected: (_) => _remove(f),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'remove', child: Text('Xoá tệp')),
              ],
            )
          : null,
      onTap: () => openServerFile(
        context,
        '/spaces/${widget.spaceId}/files/${f['id']}',
        name: name,
        type: '${f['mime_type'] ?? ''}',
        key: '${f['id']}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final rows = [...widget.files]
      ..sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              FilledButton.icon(
                key: const ValueKey('shelf-add'),
                onPressed: _progress == null ? _add : null,
                icon: const Icon(Icons.add),
                label: const Text('Thêm tệp'),
              ),
              if (_progress != null) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(_progress!, style: TextStyle(color: vd.inkMuted)),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onChanged,
            child: rows.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            'Nhóm chưa có tệp nào.',
                            style: TextStyle(color: vd.inkMuted),
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [for (final f in rows) _row(vd, f)],
                  ),
          ),
        ),
      ],
    );
  }
}
