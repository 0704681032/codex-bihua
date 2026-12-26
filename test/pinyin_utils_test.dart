import 'package:bihua/features/dictionary/application/pinyin_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('pinyin_utils', () {
    test('stripTones normalizes tone marks, digits, and ü/u:', () {
      expect(stripTones('zhōng'), 'zhong');
      expect(stripTones('lǜ'), 'lv');
      expect(stripTones('lu:4'), 'lv');
      expect(stripTones('bi3'), 'bi');
      expect(stripTones('ḿ'), 'm');
    });

    test('toneOf extracts 1..4 and defaults to 5 for neutral/unmarked', () {
      expect(toneOf('bā'), 1);
      expect(toneOf('bá'), 2);
      expect(toneOf('bǎ'), 3);
      expect(toneOf('bà'), 4);
      expect(toneOf('ba'), 5);
      expect(toneOf('bi3'), 3);
      expect(toneOf('lǜ'), 4);
    });

    test('comparePinyin orders alphabetically then by tone 1..4..5', () {
      final list = <String>['bà', 'ā', 'ba', 'bā', 'bǎ', 'bá', 'zì', 'a'];
      list.sort(comparePinyin);
      expect(list, <String>['ā', 'a', 'bā', 'bá', 'bǎ', 'bà', 'ba', 'zì']);
    });

    test('matchesPinyinQuery supports toneless, lv/lu/lü, and explicit tone', () {
      expect(matchesPinyinQuery('zhōng', 'zhong'), isTrue);
      expect(matchesPinyinQuery('zhǒng', 'zhong'), isTrue);
      expect(matchesPinyinQuery('zhōng', 'zhòng'), isFalse);
      expect(matchesPinyinQuery('lǜ', 'lv'), isTrue);
      expect(matchesPinyinQuery('lǜ', 'lu'), isTrue);
      expect(matchesPinyinQuery('lǜ', 'lü'), isTrue);
      expect(matchesPinyinQuery('bǐ', 'bi3'), isTrue);
      expect(matchesPinyinQuery('bì', 'bi3'), isFalse);
    });

    test('looksLikePinyinQuery identifies pure pinyin input', () {
      expect(looksLikePinyinQuery('huo'), isTrue);
      expect(looksLikePinyinQuery('huo3'), isTrue);
      expect(looksLikePinyinQuery('zhōng'), isTrue);
      expect(looksLikePinyinQuery('火'), isFalse);
      expect(looksLikePinyinQuery('123'), isFalse);
      expect(looksLikePinyinQuery(''), isFalse);
    });
  });
}
