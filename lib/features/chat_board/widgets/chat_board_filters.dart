import 'package:flutter/material.dart';

/// Search box and the "who was asked" chips.
class ChatBoardFilters extends StatelessWidget {
  final String target;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onTarget;
  const ChatBoardFilters({
    super.key,
    required this.target,
    required this.onSearch,
    required this.onTarget,
  });

  static const targets = {
    '': 'Tất cả',
    'pdt': 'Phòng Đào tạo',
    'general': 'Chung',
    'khoa': 'Khoa',
    'ketoan': 'Kế toán',
    'teacher': 'Giảng viên',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: TextField(
          onChanged: onSearch,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Tìm sinh viên, MSSV, chủ đề',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (final t in targets.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(t.value),
                  selected: target == t.key,
                  onSelected: (_) => onTarget(t.key),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
