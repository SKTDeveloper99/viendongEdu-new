import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/vd_tokens.dart';

/// Picks a time of day by scrolling hours and minutes (24 h, every 5 minutes)
/// or with one tap on a usual time. Replaces Material's clock dial, which
/// people could not work out. Null when closed without "Chọn".
Future<TimeOfDay?> pickTimeOfDay(
  BuildContext context, {
  required TimeOfDay initial,
}) => showModalBottomSheet<TimeOfDay>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  // A drag belongs to the wheels.
  enableDrag: false,
  builder: (_) => _TimeWheelSheet(initial: initial),
);

String _two(int n) => n.toString().padLeft(2, '0');

class _TimeWheelSheet extends StatefulWidget {
  final TimeOfDay initial;
  const _TimeWheelSheet({required this.initial});

  @override
  State<_TimeWheelSheet> createState() => _TimeWheelSheetState();
}

class _TimeWheelSheetState extends State<_TimeWheelSheet> {
  static const _usual = [
    TimeOfDay(hour: 8, minute: 0),
    TimeOfDay(hour: 11, minute: 30),
    TimeOfDay(hour: 17, minute: 0),
    TimeOfDay(hour: 21, minute: 0),
  ];

  /// Every 5 minutes, and the minute it already had.
  late final List<int> _minutes = {
    for (var m = 0; m < 60; m += 5) m,
    widget.initial.minute,
  }.toList()..sort();
  late int _hour = widget.initial.hour;
  late int _minute = widget.initial.minute;
  late final _hours = FixedExtentScrollController(initialItem: _hour);
  late final _mins = FixedExtentScrollController(
    initialItem: _minutes.indexOf(_minute),
  );

  @override
  void dispose() {
    _hours.dispose();
    _mins.dispose();
    super.dispose();
  }

  void _to(FixedExtentScrollController c, int item) => c.animateToItem(
    item,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  void _use(TimeOfDay t) {
    setState(() {
      _hour = t.hour;
      _minute = t.minute;
    });
    _hours.jumpToItem(t.hour);
    _mins.jumpToItem(_minutes.indexOf(t.minute));
  }

  Widget _wheel(
    String name,
    FixedExtentScrollController c,
    List<int> values,
    int value,
    ValueChanged<int> onPick,
  ) {
    final vd = context.vd;
    final at = values.indexOf(value);
    return Semantics(
      label: name,
      value: _two(value),
      increasedValue: at + 1 < values.length ? _two(values[at + 1]) : null,
      decreasedValue: at > 0 ? _two(values[at - 1]) : null,
      onIncrease: at + 1 < values.length ? () => c.jumpToItem(at + 1) : null,
      onDecrease: at > 0 ? () => c.jumpToItem(at - 1) : null,
      excludeSemantics: true,
      child: SizedBox(
        width: 96,
        child: CupertinoPicker.builder(
          key: ValueKey('time-$name'),
          scrollController: c,
          itemExtent: 48,
          onSelectedItemChanged: (i) => onPick(values[i]),
          childCount: values.length,
          itemBuilder: (_, i) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _to(c, i),
            child: Center(
              child: Text(
                _two(values[i]),
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: values[i] == value ? vd.primary : vd.inkMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Chọn giờ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: vd.ink,
              ),
            ),
            Text(
              'Kéo lên xuống để đổi giờ và phút',
              textAlign: TextAlign.center,
              style: TextStyle(color: vd.inkMuted),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 192,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _wheel(
                    'Giờ',
                    _hours,
                    [for (var h = 0; h < 24; h++) h],
                    _hour,
                    (h) => setState(() => _hour = h),
                  ),
                  Text(
                    ':',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: vd.ink,
                    ),
                  ),
                  _wheel(
                    'Phút',
                    _mins,
                    _minutes,
                    _minute,
                    (m) => setState(() => _minute = m),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                for (final t in _usual)
                  ActionChip(
                    label: Text('${_two(t.hour)}:${_two(t.minute)}'),
                    onPressed: () => _use(t),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('time-ok'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.pop(
                context,
                TimeOfDay(hour: _hour, minute: _minute),
              ),
              child: Text('Chọn ${_two(_hour)}:${_two(_minute)}'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Đóng'),
            ),
          ],
        ),
      ),
    );
  }
}
