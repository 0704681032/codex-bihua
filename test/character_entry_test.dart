import 'package:bihua/features/dictionary/domain/character_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a no-break space in the dictionary gloss becomes a plain space', () {
    // The bundled font has no glyph for U+00A0; on the web it would make the
    // engine fetch a fallback font, which renders as tofu when unreachable.
    final entry = CharacterEntry.fromJson(<String, dynamic>{
      'char': '丈',
      'pinyin': 'zhang4',
      'radical': '一',
      'strokeCount': 3,
      'examples': <String>['man, husband;\u00A0unit of length\u00A0'],
    });

    expect(entry.examples, <String>['man, husband; unit of length']);
    expect(
      (entry.toJson()['examples'] as List<dynamic>).single,
      isNot(contains('\u00A0')),
    );
  });

  test('examples without special spaces are only trimmed', () {
    final entry = CharacterEntry.fromJson(<String, dynamic>{
      'examples': <String>[' fire ', '', '  '],
    });

    expect(entry.examples, <String>['fire']);
  });
}
