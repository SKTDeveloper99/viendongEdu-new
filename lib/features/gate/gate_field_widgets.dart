import 'package:flutter/material.dart';

import '../../theme/vd_tokens.dart';
import 'gate_form.dart';

/// A person's pick for a photo / file field: what to upload.
typedef GatePicked = ({String name, List<int> bytes});

/// Asks the person for a photo (camera or library) or a file; null = cancelled.
typedef GatePick = Future<GatePicked?> Function(GateField field, bool camera);

/// One field of a gate form, drawn by its type. Reads and writes its value
/// through [controller]; [onPick] starts a photo / file upload.
class GateFieldView extends StatelessWidget {
  final GateField field;
  final GateFormController controller;
  final void Function(GateField field, bool camera) onPick;

  const GateFieldView({
    super.key,
    required this.field,
    required this.controller,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final vd = context.vd;
    final error = controller.errors[field.id];
    final body = switch (field.type) {
      GateFieldType.text || GateFieldType.idNumber => _GateTextInput(
        field: field,
        controller: controller,
      ),
      GateFieldType.date => _dateRow(context),
      GateFieldType.choiceOne => _choiceOne(context),
      GateFieldType.choiceMany => _choiceMany(context),
      GateFieldType.yesNo => _yesNo(context),
      GateFieldType.agree || GateFieldType.readConfirm => _tick(context),
      GateFieldType.photo || GateFieldType.file => _filePick(context),
      GateFieldType.unknown => Text(
        'Cập nhật ứng dụng để hoàn tất',
        style: TextStyle(color: vd.warning, fontSize: 14),
      ),
    };
    // A tick shows its own label next to the box.
    final ownLabel =
        field.type == GateFieldType.agree ||
        field.type == GateFieldType.readConfirm;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!ownLabel && field.type != GateFieldType.unknown)
            Text.rich(
              TextSpan(
                text: field.label,
                children: [
                  if (!field.required)
                    TextSpan(
                      text: '  (không bắt buộc)',
                      style: TextStyle(
                        color: vd.inkMuted,
                        fontWeight: FontWeight.w400,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              style: TextStyle(
                color: vd.ink,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          if (field.help != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                field.help!,
                style: TextStyle(color: vd.inkMuted, fontSize: 12),
              ),
            ),
          const SizedBox(height: 6),
          body,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                error,
                key: Key('gate-error-${field.id}'),
                style: TextStyle(color: vd.danger, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  static String _show(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? _parse(String? iso) => iso == null
      ? null
      : DateTime.tryParse(iso.length == 10 ? '${iso}T00:00:00' : iso);

  Widget _dateRow(BuildContext context) {
    final vd = context.vd;
    final v = controller.values[field.id] as String?;
    return OutlinedButton.icon(
      key: Key('gate-date-${field.id}'),
      icon: const Icon(Icons.calendar_today, size: 18),
      label: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          v == null ? 'Chọn ngày' : _show(v),
          style: TextStyle(color: v == null ? vd.inkMuted : vd.ink),
        ),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        alignment: Alignment.centerLeft,
      ),
      onPressed: () async {
        final today = DateTime.now();
        final first = _parse(field.minDay) ?? DateTime(1900);
        final last = _parse(field.maxDay) ?? DateTime(today.year + 5, 12, 31);
        var initial = _parse(v) ?? DateTime(today.year - 18, 1, 1);
        if (initial.isBefore(first)) initial = first;
        if (initial.isAfter(last)) initial = last;
        final d = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: first,
          lastDate: last,
          initialEntryMode: DatePickerEntryMode.input,
        );
        if (d != null) controller.set(field.id, _iso(d));
      },
    );
  }

  Widget _choiceOne(BuildContext context) {
    final v = controller.values[field.id] as String?;
    return Column(
      children: [
        for (final o in field.options)
          InkWell(
            key: Key('gate-opt-${field.id}-${o.value}'),
            onTap: () => controller.set(field.id, o.value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(
                    v == o.value
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: v == o.value
                        ? context.vd.primary
                        : context.vd.inkMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      o.label,
                      style: TextStyle(color: context.vd.ink, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _choiceMany(BuildContext context) {
    final v = [...((controller.values[field.id] as List?) ?? const [])];
    return Column(
      children: [
        for (final o in field.options)
          InkWell(
            key: Key('gate-opt-${field.id}-${o.value}'),
            onTap: () {
              v.contains(o.value) ? v.remove(o.value) : v.add(o.value);
              controller.set(field.id, List<String>.from(v));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(
                    v.contains(o.value)
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    color: v.contains(o.value)
                        ? context.vd.primary
                        : context.vd.inkMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      o.label,
                      style: TextStyle(color: context.vd.ink, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _yesNo(BuildContext context) {
    final v = controller.values[field.id];
    Widget chip(String text, bool yes) => Expanded(
      child: Padding(
        padding: EdgeInsets.only(right: yes ? 8 : 0),
        child: ChoiceChip(
          key: Key('gate-${yes ? 'yes' : 'no'}-${field.id}'),
          label: SizedBox(
            width: double.infinity,
            child: Text(text, textAlign: TextAlign.center),
          ),
          selected: v == yes,
          onSelected: (_) => controller.values[field.id] == yes
              ? controller.set(field.id, null)
              : controller.set(field.id, yes),
        ),
      ),
    );
    return Row(children: [chip('Có', true), chip('Không', false)]);
  }

  Widget _tick(BuildContext context) {
    final on = controller.values[field.id] == true;
    return InkWell(
      key: Key('gate-tick-${field.id}'),
      onTap: () => controller.set(field.id, on ? null : true),
      child: Row(
        children: [
          Icon(
            on ? Icons.check_box : Icons.check_box_outline_blank,
            color: on ? context.vd.primary : context.vd.inkMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              field.label,
              style: TextStyle(color: context.vd.ink, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filePick(BuildContext context) {
    final vd = context.vd;
    final v = controller.values[field.id];
    final busy = controller.uploading.contains(field.id);
    final photo = field.type == GateFieldType.photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (v is GateUploaded)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Icon(Icons.check_circle, color: vd.success, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    v.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: vd.ink, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        if (busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: LinearProgressIndicator(),
          )
        else
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                key: Key('gate-pick-${field.id}'),
                icon: Icon(
                  photo ? Icons.photo_library_outlined : Icons.attach_file,
                  size: 18,
                ),
                label: Text(
                  v is GateUploaded
                      ? 'Chọn lại'
                      : photo
                      ? 'Chọn ảnh'
                      : 'Chọn tệp',
                ),
                onPressed: () => onPick(field, false),
              ),
              if (photo)
                OutlinedButton.icon(
                  key: Key('gate-camera-${field.id}'),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Chụp ảnh'),
                  onPressed: () => onPick(field, true),
                ),
            ],
          ),
      ],
    );
  }
}

class _GateTextInput extends StatefulWidget {
  final GateField field;
  final GateFormController controller;
  const _GateTextInput({required this.field, required this.controller});

  @override
  State<_GateTextInput> createState() => _GateTextInputState();
}

class _GateTextInputState extends State<_GateTextInput> {
  late final TextEditingController _text = TextEditingController(
    text: '${widget.controller.values[widget.field.id] ?? ''}',
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    final id = f.type == GateFieldType.idNumber;
    return TextField(
      key: Key('gate-input-${f.id}'),
      controller: _text,
      maxLines: f.multiline ? 4 : 1,
      minLines: f.multiline ? 3 : 1,
      maxLength: id ? 24 : f.maxLen,
      keyboardType: f.multiline
          ? TextInputType.multiline
          : id
          ? TextInputType.visiblePassword
          : TextInputType.text,
      autocorrect: !id,
      enableSuggestions: !id,
      textCapitalization: id
          ? TextCapitalization.characters
          : TextCapitalization.sentences,
      decoration: InputDecoration(
        filled: true,
        fillColor: context.vd.surfaceAlt,
        counterText: '',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      onChanged: (v) => widget.controller.set(f.id, v),
    );
  }
}
