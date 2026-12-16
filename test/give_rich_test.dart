import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_relative_lib_imports
import '../lib/features/work_home/give_rich.dart';

void main() {
  group('richDescription', () {
    test('leaves plain text unchanged', () {
      expect(richDescription('plain\ntext'), 'plain\ntext');
    });
    test('formats bold', () {
      expect(richDescription('**đậm**'), '<!--task-rich-v1--><b>đậm</b>');
    });
    test('formats consecutive bullets', () {
      expect(
        richDescription('- một\n- hai'),
        '<!--task-rich-v1--><ul><li>một</li><li>hai</li></ul>',
      );
    });
    test('escapes markup', () {
      expect(
        richDescription('- <script>x</script>'),
        '<!--task-rich-v1--><ul><li>&lt;script&gt;x&lt;/script&gt;</li></ul>',
      );
    });
    test('formats mixed lines', () {
      expect(
        richDescription('đầu\n- **một**\n- hai\ncuối'),
        '<!--task-rich-v1-->đầu<br><ul><li><b>một</b></li><li>hai</li></ul><br>cuối',
      );
    });
  });

  test('boldSelection wraps selection or inserts markers', () {
    expect(
      boldSelection(
        const TextEditingValue(
          text: 'hello',
          selection: TextSelection(baseOffset: 1, extentOffset: 4),
        ),
      ).text,
      'h**ell**o',
    );
    final inserted = boldSelection(
      const TextEditingValue(
        text: 'abc',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    expect(inserted.text, 'a****bc');
    expect(inserted.selection.baseOffset, 3);
  });

  test('bulletLines adds and toggles bullets', () {
    const source = TextEditingValue(
      text: 'one\ntwo',
      selection: TextSelection(baseOffset: 0, extentOffset: 7),
    );
    final bulleted = bulletLines(source);
    expect(bulleted.text, '- one\n- two');
    expect(bulletLines(bulleted).text, 'one\ntwo');
  });
}
