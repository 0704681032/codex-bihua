import 'package:bihua/features/detail/application/definition_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatChineseDefinition puts modern senses first and cleans artifacts',
      () {
    const raw = '''
査 (形声。从木,且声。本义木筏) cha
 同本义。同楂” 
 有巨查浮于西海。--晋·王嘉《拾遗记·唐尧》
 查 
 查 chá
 ①检查了解仔细地验看～收。
 ②调查；了解～访。
 ③翻检～资料。又见zhā。
 【查理曼】使
 法兰克王国变为查理曼帝国。
''';

    final formatted = formatChineseDefinition('查', raw);

    expect(formatted.etymology, '形声。从木,且声。本义木筏');
    expect(formatted.summaryLines.first, '查 chá');
    expect(formatted.summaryLines, contains('①检查了解仔细地验看～收。'));
    expect(formatted.summaryLines.any((l) => l.contains('【查理曼】')), isFalse);

    expect(formatted.fullLines, contains('同本义。同楂'));
    expect(
      formatted.fullLines,
      contains('【查理曼】使法兰克王国变为查理曼帝国。'),
    );
  });

  test('formatChineseDefinition drops empty numbered lines and broken tails',
      () {
    const raw = '''
(象形。甲骨文字形象火焰『字部首之一。本义物体燃烧所发的光、焰和热)
 又如火链(
 火huǒ
 ⒈物体燃烧时所发的光和焰。
 ⒉
 ⒊
''';

    final formatted = formatChineseDefinition('火', raw);
    expect(formatted.etymology, contains('象形'));
    expect(formatted.etymology, isNot(contains('『')));
    expect(formatted.summaryLines, <String>[
      '火huǒ',
      '⒈物体燃烧时所发的光和焰。',
    ]);
    expect(formatted.fullLines.any((l) => l.contains('又如火链')), isFalse);
  });
}
