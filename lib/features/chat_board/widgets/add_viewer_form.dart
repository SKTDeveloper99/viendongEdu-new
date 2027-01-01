import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../../tiep_nhan_staff/tiep_nhan_staff_models.dart';
import '../../tiep_nhan_staff/widgets/people_search.dart';
import '../chat_board_thread_view_model.dart';

/// Pick a person, give a reason. A failure keeps both.
class AddViewerForm extends StatefulWidget {
  final ChatBoardThreadViewModel vm;
  const AddViewerForm({super.key, required this.vm});

  @override
  State<AddViewerForm> createState() => _AddViewerFormState();
}

class _AddViewerFormState extends State<AddViewerForm> {
  final _reason = TextEditingController();
  final _names = <String, String>{};
  String? _selected;
  String? _error;

  /// A new key empties the search box after a success.
  int _round = 0;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<List<StaffPerson>> _search(String q) async => [
    for (final p in await widget.vm.people(q))
      StaffPerson(
        p.userId,
        _names[p.userId] = p.fullName,
        [p.roleLabel, p.unit].where((s) => s.isNotEmpty).join(' · '),
      ),
  ];

  bool get _ready {
    final n = _reason.text.trim().length;
    return _selected != null && n >= 3 && n <= 500 && !widget.vm.busy;
  }

  Future<void> _add() async {
    if (!_ready) return;
    setState(() => _error = null);
    final error = await widget.vm.share(_selected!, _reason.text.trim());
    if (!mounted) return;
    setState(() {
      _error = error;
      if (error != null) return;
      _selected = null;
      _reason.clear();
      _round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Thêm người được xem',
          style: TextStyle(fontWeight: FontWeight.w700, color: vd.ink),
        ),
        const SizedBox(height: 8),
        StaffPeopleSearch(
          key: ValueKey(_round),
          label: 'Tìm người theo tên',
          search: _search,
          selected: _selected,
          onSelect: (id) => setState(() => _selected = id),
        ),
        if (_selected != null)
          Text(
            'Đã chọn: ${_names[_selected] ?? ''}',
            style: TextStyle(color: vd.ink),
          ),
        const SizedBox(height: 8),
        TextField(
          controller: _reason,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          scrollPadding: const EdgeInsets.only(bottom: 100),
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Lý do (bắt buộc, ít nhất 3 ký tự)',
            border: OutlineInputBorder(),
          ),
        ),
        if (_error != null) Text(_error!, style: TextStyle(color: vd.danger)),
        FilledButton(
          onPressed: _ready ? _add : null,
          child: Text(widget.vm.busy ? 'Đang gửi…' : 'Cho xem'),
        ),
      ],
    );
  }
}
