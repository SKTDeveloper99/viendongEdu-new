import 'package:flutter/material.dart';

import '../../services/crm_api_service.dart' show EmsException;
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import '../nhom/small_group_screens.dart';
import '../work/file_pick.dart';
import '../work/hand_in_sheet.dart';
import '../work/work_switch.dart';
import '../work/piece_screen.dart';
import '../work/work_api.dart';
import 'give_v2.dart';
import 'partner_field.dart';

/// "+ Giao việc": a new piece of work to one or more people, with files.
///
/// The piece is made first (one `client_request_id` per form, so a resend is
/// answered once), then each file goes up on the piece the way the web sends
/// it. A file that fails keeps the form open: "Gửi lại tệp" sends only the
/// files not yet on the piece, never a second piece.
class GiveTaskScreen extends StatefulWidget {
  final PickFiles? pickPhotos;
  final PickFiles? pickFiles;

  /// People already chosen (user id → name), e.g. from a person's page.
  final Map<String, String> people;
  const GiveTaskScreen({
    super.key,
    this.pickPhotos,
    this.pickFiles,
    this.people = const {},
  });

  @override
  State<GiveTaskScreen> createState() => _GiveTaskScreenState();
}

class _GiveTaskScreenState extends State<GiveTaskScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  late Map<String, String> _people = {...widget.people};
  Map<String, String> _partners = {};
  final _options = GiveOptions(); // Build 2 only (server switch)
  String? _batchId; // set when "Mỗi người một việc" made a đợt
  DateTime? _due;
  bool _busy = false;
  final _requestId = newRequestId(); // same id on a resend: made once
  final _files = <PickedFile>[];
  final _sent = <PickedFile>{};
  String? _taskId; // set once the piece exists

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  bool get _v2 => WorkSwitch.v2.value;
  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      _taskId ??= await _create();
      for (final f in _files) {
        if (_sent.contains(f)) continue;
        final bytes = await f.read();
        if (_batchId != null) {
          await GiveV2Api.attachToBatch(_batchId!, bytes, filename: f.name);
        } else {
          await WorkApi.attachToPiece(_taskId!, bytes, filename: f.name);
        }
        _sent.add(f);
      }
      if (!mounted) return;
      showSuccessSnack(context, 'Đã giao việc cho ${_people.length} người.');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => PieceScreen(taskId: _taskId!)),
      );
    } on EmsException catch (e) {
      if (!mounted) return;
      showErrorSnack(
        context,
        _taskId == null
            ? e.message
            : 'Đã giao việc, nhưng chưa gửi được tệp: ${e.message}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _create() async {
    final r = await GiveV2Api.give(
      title: _title.text.trim(),
      description: _desc.text.trim(),
      due: _due,
      people: _people.keys.toList(),
      partners: _partners.keys.toList(),
      options: _v2 ? _options : null,
      requestId: _requestId,
    );
    _batchId = r.batchId;
    return r.taskId;
  }

  Future<void> _attach() async {
    final picked = await pickAttachments(
      context,
      pickPhotos: widget.pickPhotos ?? pickPhotoFilesForHandIn,
      pickFiles: widget.pickFiles ?? pickFilesForHandIn,
    );
    if (mounted && picked.isNotEmpty) setState(() => _files.addAll(picked));
  }

  bool get _dirty => _taskId != null
      ? _files.any((f) => !_sent.contains(f))
      : _title.text.trim().isNotEmpty ||
            _desc.text.trim().isNotEmpty ||
            _due != null ||
            _files.isNotEmpty ||
            _partners.isNotEmpty ||
            !_options.isDefault ||
            _people.length != widget.people.length;

  Future<void> _back(bool didPop, Object? _) async {
    if (didPop) return;
    if (_dirty && !await askDropDraft(context)) return;
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: _back,
    child: _form(context),
  );

  Widget _form(BuildContext context) {
    final vd = context.vd;
    final created = _taskId != null;
    final ok = _people.isNotEmpty && _title.text.trim().isNotEmpty && !_busy;
    final left = _files.where((f) => !_sent.contains(f)).length;
    return Scaffold(
      backgroundColor: vd.bg,
      appBar: AppBar(title: const Text('Giao việc')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GiveTextFields(
            title: _title,
            desc: _desc,
            enabled: !created,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: created
                ? null
                : () async {
                    final r = await Navigator.push<Map<String, String>>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PeoplePicker(
                          title: 'Giao cho ai?',
                          exclude: _partners.keys.toSet(),
                        ),
                      ),
                    );
                    if (r != null) setState(() => _people = {..._people, ...r});
                  },
            icon: const Icon(Icons.person_add_alt),
            label: Text(
              _people.isEmpty ? 'Chọn người nhận' : _people.values.join(', '),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_v2) ...[
            const SizedBox(height: 8),
            NicknameQuickPick(
              chosen: _people.keys.toSet(),
              enabled: !created,
              onPick: (id, name) =>
                  setState(() => _people = {..._people, id: name}),
            ),
          ],
          const SizedBox(height: 12),
          PartnerField(
            partners: _partners,
            receivers: _people.keys.toSet(),
            enabled: !created,
            onChanged: (m) => setState(() => _partners = m),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: created ? null : _pickDue,
            icon: const Icon(Icons.event),
            label: Text(
              _due == null
                  ? 'Chọn hạn (ngày và giờ)'
                  : 'Hạn ${dueWallLabel(_due!)}',
            ),
          ),
          if (_v2) ...[
            const SizedBox(height: 12),
            GiveOptionsField(
              options: _options,
              peopleCount: _people.length,
              enabled: !created,
              onChanged: () => setState(() {}),
            ),
          ],
          const SizedBox(height: 12),
          for (final f in _files)
            GiveFileTile(
              name: f.name,
              sent: _sent.contains(f),
              busy: _busy,
              onRemove: () => setState(() => _files.remove(f)),
            ),
          OutlinedButton.icon(
            key: const ValueKey('give-attach'),
            onPressed: _busy ? null : _attach,
            icon: const Icon(Icons.attach_file),
            label: Text(_files.isEmpty ? 'Đính kèm tệp' : 'Đính kèm thêm'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const ValueKey('give-send'),
            onPressed: ok ? _send : null,
            child: Text(
              _busy
                  ? 'Đang giao…'
                  : created
                  ? 'Gửi lại $left tệp chưa gửi'
                  : _files.isEmpty
                  ? 'Giao việc'
                  : 'Giao việc kèm ${_files.length} tệp',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDue() async {
    final d = await pickDueDateTime(context, initial: _due);
    if (d != null) setState(() => _due = d);
  }
}
