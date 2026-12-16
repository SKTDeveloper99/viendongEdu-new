import 'package:flutter/material.dart';

import '../../components/vd_loader.dart';
import '../../services/crm_api_service.dart' show EmsException;
import '../../theme/vd_tokens.dart';
import '../../utils/snack.dart';
import '../nhom/small_group_screens.dart' show PeoplePicker;
import 'nickname_api.dart';

/// "Biệt danh": the names I use for colleagues, the same list as on Viva web.
/// Add one (pick a person, type the word), change it, or take it off. They
/// show as quick picks on Giao việc.
class NicknameScreen extends StatefulWidget {
  const NicknameScreen({super.key});

  @override
  State<NicknameScreen> createState() => _NicknameScreenState();
}

class _NicknameScreenState extends State<NicknameScreen> {
  List<Map<String, dynamic>>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await NicknameApi.list();
      if (mounted) {
        setState(() {
          _rows = r;
          _error = null;
        });
      }
    } on EmsException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save(String userId, String nickname) async {
    try {
      await NicknameApi.set(userId, nickname);
      await _load();
    } on EmsException catch (e) {
      if (mounted) showErrorSnack(context, e.message);
    }
  }

  Future<void> _add() async {
    final r = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const PeoplePicker(title: 'Đặt biệt danh cho ai?', single: true),
      ),
    );
    if (r == null || r.isEmpty || !mounted) return;
    final id = r.keys.first;
    final nick = await _ask(r[id] ?? '', '');
    if (nick != null) await _save(id, nick);
  }

  Future<String?> _ask(String name, String current) {
    final ctrl = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Biệt danh của $name'),
        content: TextField(
          key: const ValueKey('nick-field'),
          controller: ctrl,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(hintText: 'VD: anh Ba'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            key: const ValueKey('nick-save'),
            onPressed: () {
              final v = ctrl.text.trim();
              Navigator.pop(ctx, v.isEmpty ? null : v);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final rows = _rows;
    return Scaffold(
      backgroundColor: vd.bg,
      appBar: AppBar(title: const Text('Biệt danh')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('nick-add'),
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Thêm'),
      ),
      body: _error != null
          ? Center(child: Text(_error!))
          : rows == null
          ? const Center(child: VdLoader())
          : rows.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Chưa có biệt danh nào. Đặt biệt danh để chọn nhanh '
                  'người nhận khi giao việc.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: vd.inkMuted),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final r in rows)
                  ListTile(
                    key: ValueKey('nick-${r['person_user_id']}'),
                    title: Text('${r['nickname']}'),
                    subtitle: Text('${r['full_name'] ?? ''}'),
                    onTap: () async {
                      final n = await _ask(
                        '${r['full_name'] ?? ''}',
                        '${r['nickname']}',
                      );
                      if (n != null) await _save('${r['person_user_id']}', n);
                    },
                    trailing: IconButton(
                      tooltip: 'Bỏ biệt danh',
                      icon: const Icon(Icons.close),
                      onPressed: () async {
                        try {
                          await NicknameApi.clear('${r['person_user_id']}');
                          await _load();
                        } on EmsException catch (e) {
                          if (context.mounted) {
                            showErrorSnack(context, e.message);
                          }
                        }
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}
