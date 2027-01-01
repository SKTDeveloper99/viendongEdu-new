import 'package:flutter/material.dart';

import '../../../theme/vd_tokens.dart';
import '../tiep_nhan_staff_errors.dart';
import '../tiep_nhan_staff_models.dart';

/// Find a person by name (the server needs two letters).
class StaffPeopleSearch extends StatefulWidget {
  final Future<List<StaffPerson>> Function(String q) search;
  final String? selected;
  final ValueChanged<String> onSelect;
  final String label;
  const StaffPeopleSearch({
    super.key,
    required this.search,
    required this.selected,
    required this.onSelect,
    this.label = 'Tìm người nhận theo tên',
  });

  @override
  State<StaffPeopleSearch> createState() => _StaffPeopleSearchState();
}

class _StaffPeopleSearchState extends State<StaffPeopleSearch> {
  List<StaffPerson> _people = const [];
  String? _error;
  int _request = 0;

  Future<void> _search(String q) async {
    final request = ++_request;
    var people = const <StaffPerson>[];
    String? error;
    if (q.trim().length >= 2) {
      try {
        people = await widget.search(q.trim());
      } catch (e) {
        error = staffErrorText(e);
      }
    }
    if (!mounted || request != _request) return;
    setState(() {
      _people = people;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        onChanged: _search,
        decoration: InputDecoration(
          labelText: widget.label,
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      for (final p in _people)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(p.name),
          subtitle: p.role.isEmpty ? null : Text(p.role),
          trailing: widget.selected == p.id
              ? Icon(Icons.check_circle, color: context.vd.success)
              : null,
          onTap: () => widget.onSelect(p.id),
        ),
      const SizedBox(height: 12),
    ],
  );
}
