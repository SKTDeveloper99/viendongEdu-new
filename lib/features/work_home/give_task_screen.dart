import 'package:flutter/material.dart';

import '../../services/crm_api_service.dart' show EmsException;
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import '../work/file_pick.dart';
import '../work/hand_in_sheet.dart';
import '../work/work_switch.dart';
import '../work/piece_screen.dart';
import '../work/work_api.dart';
import 'give_v2.dart';
import 'give_extras.dart';
import 'give_item_people.dart';
import 'give_items.dart';
import 'partner_field.dart';

class GiveTaskScreen extends StatefulWidget {
  final PickFiles? pickPhotos;
  final PickFiles? pickFiles;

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
  final _options = GiveOptions();
  final _extras = GiveExtras();
  final _items = <GiveItem>[];
  String? _batchId;
  DateTime? _due;
  bool _busy = false;
  final _requestId = newRequestId();
  final _files = <PickedFile>[];
  final _sent = <PickedFile>{};
  String? _taskId;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    for (final item in _items) {
      item.dispose();
    }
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
      final count = givePeopleCount(_items, _people.keys);
      showSuccessSnack(context, 'Đã giao việc cho $count người.');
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
      due: _items.isEmpty ? _due : null,
      items: giveItemRows(_items),
      people: _people.keys.toList(),
      partners: _partners.keys.toList(),
      options: _v2 ? _options : null,
      extras: _v2 ? _extras : null,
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
            _items.any((item) => item.touched) ||
            !_options.isDefault ||
            !_extras.isDefault ||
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
    final ok =
        (_items.isEmpty
            ? _people.isNotEmpty && _title.text.trim().isNotEmpty
            : giveItemsReady(_items, _people.keys)) &&
        !_busy;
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
          GivePeopleButton(
            people: _people,
            partners: _partners,
            enabled: !created,
            onSelected: (r) => setState(() => _people = {..._people, ...r}),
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
            receivers: giveAlwaysReceivers(_items, _people.keys),
            enabled: !created,
            onChanged: (m) => setState(() => _partners = m),
          ),
          const SizedBox(height: 12),
          if (_items.isEmpty)
            GiveSingleDueField(
              due: _due,
              enabled: !created,
              onChanged: (d) => setState(() => _due = d),
            ),
          if (_v2) ...[
            const SizedBox(height: 12),
            GiveOptionsField(
              options: _options,
              peopleCount: giveLargestTeam(_items, _people.keys),
              enabled: !created,
              onChanged: () => setState(() {}),
            ),
            GiveItemsField(
              items: _items,
              enabled: !created,
              // As the server: a receiver of every job is no partner.
              onChanged: () => setState(
                () => _partners = givePartners(_items, _people, _partners),
              ),
            ),
            GiveExtrasField(
              extras: _extras,
              receivers: _people,
              enabled: !created,
              onPeople: (m) => setState(() => _people = {..._people, ...m}),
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
          GiveSendButton(
            busy: _busy,
            created: created,
            files: _files.length,
            unsent: left,
            onPressed: ok ? _send : null,
          ),
        ],
      ),
    );
  }
}
