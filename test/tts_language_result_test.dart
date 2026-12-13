import 'package:bihua/features/detail/presentation/detail_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android reports a missing voice by value, never by throwing', () {
    expect(isTtsLanguageResultAccepted(1), isTrue);
    expect(isTtsLanguageResultAccepted(0), isFalse);
  });

  test('web answers 1 whether or not a Chinese voice exists', () {
    expect(isTtsLanguageResultAccepted(1), isTrue);
  });

  test('boolean answers are honoured', () {
    expect(isTtsLanguageResultAccepted(true), isTrue);
    expect(isTtsLanguageResultAccepted(false), isFalse);
  });

  test('a null result only happens where failure would have thrown', () {
    expect(isTtsLanguageResultAccepted(null), isTrue);
  });
}
