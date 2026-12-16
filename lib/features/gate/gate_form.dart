import 'package:flutter/foundation.dart';

/// The form a gate v2 carries (CRM `lib/app/gate-fields.js`): the field list
/// the server sent and this phone's own check of the answers. The server
/// checks again; this check only saves a round trip and words the refusal.
///
/// A field type this build does not know is [GateFieldType.unknown]: the
/// screen shows "Cập nhật ứng dụng để hoàn tất" for it and never locks the
/// person (a gate holding one is always dismissible).
enum GateFieldType {
  text,
  date,
  idNumber,
  choiceOne,
  choiceMany,
  yesNo,
  agree,
  photo,
  file,
  readConfirm,
  unknown,
}

GateFieldType gateFieldTypeOf(Object? raw) => switch (raw) {
  'text' => GateFieldType.text,
  'date' => GateFieldType.date,
  'id_number' => GateFieldType.idNumber,
  'choice_one' => GateFieldType.choiceOne,
  'choice_many' => GateFieldType.choiceMany,
  'yes_no' => GateFieldType.yesNo,
  'agree' => GateFieldType.agree,
  'photo' => GateFieldType.photo,
  'file' => GateFieldType.file,
  'read_confirm' => GateFieldType.readConfirm,
  _ => GateFieldType.unknown,
};

class GateOption {
  final String value;
  final String label;
  const GateOption(this.value, this.label);
}

class GateField {
  final String id;
  final GateFieldType type;
  final String label;
  final String? help;
  final bool required;
  final int maxLen;
  final bool multiline;
  final List<GateOption> options;

  /// choice_many: how many options may be ticked.
  final int minPick;
  final int maxPick;

  /// date: first and last allowed day (`YYYY-MM-DD`), when the server set them.
  final String? minDay;
  final String? maxDay;

  const GateField({
    required this.id,
    required this.type,
    required this.label,
    this.help,
    this.required = true,
    this.maxLen = 500,
    this.multiline = false,
    this.options = const [],
    this.minPick = 0,
    this.maxPick = 999,
    this.minDay,
    this.maxDay,
  });

  /// Always succeeds: a malformed field becomes an unknown one.
  factory GateField.parse(Object? raw) {
    if (raw is! Map) {
      return const GateField(
        id: '',
        type: GateFieldType.unknown,
        label: '',
        required: false,
      );
    }
    final type = gateFieldTypeOf(raw['type']);
    final opts = raw['options'];
    String? day(Object? v) => v is String && v.isNotEmpty ? v : null;
    return GateField(
      id: '${raw['id'] ?? ''}',
      type: type,
      label: '${raw['label'] ?? ''}',
      help: raw['help'] is String && (raw['help'] as String).isNotEmpty
          ? raw['help'] as String
          : null,
      required: raw['required'] != false,
      maxLen: raw['max_len'] is int ? raw['max_len'] as int : 500,
      multiline: raw['multiline'] == true,
      options: opts is List
          ? [
              for (final o in opts)
                if (o is Map) GateOption('${o['value']}', '${o['label']}'),
            ]
          : const [],
      minPick: type == GateFieldType.choiceMany && raw['min'] is int
          ? raw['min'] as int
          : 0,
      maxPick: type == GateFieldType.choiceMany && raw['max'] is int
          ? raw['max'] as int
          : 999,
      minDay: type == GateFieldType.date ? day(raw['min']) : null,
      maxDay: type == GateFieldType.date ? day(raw['max']) : null,
    );
  }

  bool get isFile => type == GateFieldType.photo || type == GateFieldType.file;
}

/// What a person picked for a photo / file field once it is uploaded.
class GateUploaded {
  final String fileId;
  final String name;
  const GateUploaded(this.fileId, this.name);
}

/// The answers being typed. Values: text/date/id/choice_one → String,
/// choice_many → `List<String>`, yes_no/agree/read_confirm → bool,
/// photo/file → [GateUploaded]. Lives as long as the form is open.
class GateFormController extends ChangeNotifier {
  final List<GateField> fields;
  final Map<String, Object?> values = {};
  final Map<String, String> errors = {};
  final Set<String> uploading = {};

  GateFormController(this.fields);

  /// Reads the gate map the server sent; null when it has no usable form.
  static GateFormController? fromGate(Map<String, dynamic> gate) {
    final raw = gate['fields'];
    if (gate['kind'] != 'form' || raw is! List || raw.isEmpty) return null;
    return GateFormController([for (final f in raw) GateField.parse(f)]);
  }

  /// A field this build cannot show: the whole form becomes dismissible and
  /// cannot be sent (the server would be missing that answer).
  bool get hasUnknown => fields.any((f) => f.type == GateFieldType.unknown);

  bool get busy => uploading.isNotEmpty;

  void set(String id, Object? value) {
    if (value == null || (value is String && value.isEmpty)) {
      values.remove(id);
    } else {
      values[id] = value;
    }
    errors.remove(id);
    notifyListeners();
  }

  void setUploading(String id, bool on) {
    on ? uploading.add(id) : uploading.remove(id);
    notifyListeners();
  }

  void fail(Map<String, String> byField) {
    errors
      ..clear()
      ..addAll(byField);
    notifyListeners();
  }

  /// The phone's own check. Fills [errors]; true when every field is fine.
  bool validate() {
    errors.clear();
    for (final f in fields) {
      final msg = _check(f, values[f.id]);
      if (msg != null) errors[f.id] = msg;
    }
    notifyListeners();
    return errors.isEmpty;
  }

  static final _idRe = RegExp(r'^[0-9A-Za-z]{6,20}$');

  String? _check(GateField f, Object? v) {
    final empty = v == null || (v is List && v.isEmpty);
    switch (f.type) {
      case GateFieldType.unknown:
        return 'Cập nhật ứng dụng để hoàn tất';
      case GateFieldType.agree:
        return v == true ? null : 'Cần đồng ý để tiếp tục';
      case GateFieldType.readConfirm:
        return v == true ? null : 'Cần xác nhận đã đọc';
      case GateFieldType.yesNo:
        return v is bool || !f.required ? null : 'Cần chọn Có hoặc Không';
      default:
        break;
    }
    if (empty) return f.required ? 'Cần trả lời mục này' : null;
    switch (f.type) {
      case GateFieldType.text:
        return '$v'.trim().length > f.maxLen
            ? 'Tối đa ${f.maxLen} ký tự'
            : null;
      case GateFieldType.idNumber:
        return _idRe.hasMatch('$v'.replaceAll(RegExp(r'[\s.\-]'), ''))
            ? null
            : 'Số giấy tờ chưa đúng (6–20 chữ và số)';
      case GateFieldType.date:
        final d = '$v';
        if (f.minDay != null && d.compareTo(f.minDay!) < 0) {
          return 'Ngày quá sớm';
        }
        if (f.maxDay != null && d.compareTo(f.maxDay!) > 0) {
          return 'Ngày quá muộn';
        }
        return null;
      case GateFieldType.choiceMany:
        final n = (v as List).length;
        if (n < f.minPick) return 'Chọn ít nhất ${f.minPick}';
        if (n > f.maxPick) return 'Chọn nhiều nhất ${f.maxPick}';
        return null;
      default:
        return null;
    }
  }

  /// The body of `POST /app/gate-answer`'s `answers`. Call after [validate].
  Map<String, Object?> answers() => {
    for (final f in fields)
      if (values[f.id] != null)
        f.id: switch (values[f.id]) {
          GateUploaded u => {'file_id': u.fileId},
          final other => other,
        },
  };
}
