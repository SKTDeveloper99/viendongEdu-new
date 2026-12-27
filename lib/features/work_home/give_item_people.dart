import 'package:flutter/material.dart';

import '../nhom/small_group_screens.dart' show PeoplePicker;
import 'give_items.dart' show GiveItem;

// "Nhiều đầu việc": each job may name its own people; a job that names none
// goes to the people chosen for the whole form (the CRM's lib/tasks).

/// Who receives this job.
Iterable<String> giveReceivers(GiveItem item, Iterable<String> formPeople) =>
    item.people.isEmpty ? formPeople : item.people.keys;

/// Distinct people the form reaches.
int givePeopleCount(List<GiveItem> items, Iterable<String> formPeople) =>
    items.isEmpty
    ? formPeople.length
    : {for (final item in items) ...giveReceivers(item, formPeople)}.length;

/// Most people on one job: above one, "Mỗi người một việc" is a choice.
int giveLargestTeam(List<GiveItem> items, Iterable<String> formPeople) =>
    items.isEmpty
    ? formPeople.length
    : items
          .map((item) => giveReceivers(item, formPeople).toSet().length)
          .reduce((a, b) => a > b ? a : b);

/// People receiving every job: they have no job left to be a partner of.
Set<String> giveAlwaysReceivers(
  List<GiveItem> items,
  Iterable<String> formPeople,
) => items.isEmpty
    ? formPeople.toSet()
    : items
          .map((item) => giveReceivers(item, formPeople).toSet())
          .reduce((a, b) => a.intersection(b));

/// The form's partners without those who now receive every job.
Map<String, String> givePartners(
  List<GiveItem> items,
  Map<String, String> formPeople,
  Map<String, String> partners,
) {
  final all = giveAlwaysReceivers(items, formPeople.keys);
  return {...partners}..removeWhere((id, _) => all.contains(id));
}

/// "Người nhận" on one row of "Nhiều đầu việc".
class GiveItemPeople extends StatelessWidget {
  final int index;
  final GiveItem item;
  final bool enabled;
  final VoidCallback onChanged;
  const GiveItemPeople({
    super.key,
    required this.index,
    required this.item,
    required this.enabled,
    required this.onChanged,
  });

  Future<void> _pick(BuildContext context) async {
    final r = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => PeoplePicker(
          title: 'Người nhận đầu việc ${index + 1}',
          exclude: item.people.keys.toSet(),
        ),
      ),
    );
    if (r == null) return;
    item.people = {...item.people, ...r};
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final names = item.people.values;
    final who = names.isEmpty
        ? 'người đã chọn ở trên'
        : names.length > 2
        ? '${names.length} người'
        : names.join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          key: ValueKey('give-item-people-$index'),
          onPressed: enabled ? () => _pick(context) : null,
          icon: const Icon(Icons.person_add_alt),
          label: Text('Người nhận: $who'),
        ),
        if (names.isNotEmpty)
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final e in item.people.entries)
                InputChip(
                  key: ValueKey('give-item-person-$index-${e.key}'),
                  label: Text(e.value),
                  onDeleted: enabled
                      ? () {
                          item.people = {...item.people}..remove(e.key);
                          onChanged();
                        }
                      : null,
                ),
              TextButton(
                key: ValueKey('give-item-people-clear-$index'),
                onPressed: enabled
                    ? () {
                        item.people = {};
                        onChanged();
                      }
                    : null,
                child: const Text('Dùng người ở trên'),
              ),
            ],
          ),
      ],
    );
  }
}
