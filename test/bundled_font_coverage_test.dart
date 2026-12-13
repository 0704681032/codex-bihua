import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bihua/features/dictionary/domain/character_entry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Guards "no text ever needs a font the app did not ship".
///
/// The bundled Noto Sans SC subset is the only font with Chinese glyphs. Any
/// other character makes the web engine download a fallback font from
/// fonts.gstatic.com while the page is running; when that fails (no proxy)
/// the text renders as tofu or not at all. So every non-ASCII character the
/// app can put on screen must be in both bundled weights. When this fails,
/// re-run `tools/build_font_subset.py` (it must also list the new source).
void main() {
  test('bundled fonts cover every non-ASCII character the app can display',
      () {
    final codePoints = _displayedCodePoints();

    for (final name in <String>['NotoSansSC-Regular.ttf', 'NotoSansSC-Bold.ttf']) {
      final covered =
          _coveredCodePoints(File('assets/fonts/$name').readAsBytesSync());
      final missing = codePoints.keys
          .where((codePoint) => !covered.contains(codePoint))
          .toList()
        ..sort();

      expect(
        missing,
        isEmpty,
        reason: List.generate(
          missing.length,
          (i) {
            final codePoint = missing[i];
            return 'U+${codePoint.toRadixString(16).toUpperCase().padLeft(4, '0')} '
                '"${String.fromCharCode(codePoint)}" in ${codePoints[codePoint]}';
          },
        ).join('\n'),
      );
    }
  });

  // Otherwise the guard above could pass by never seeing any string.
  test('comment stripper drops comments and keeps string literals', () {
    const source = r'''
      // ⚠️ line comment with 'a quote'
      /* block /* nested */ comment */
      const a = '字//不是注释 \' 引号';
      const b = "「」";
      final c = r'raw\';
    ''';

    final code = _withoutComments(source);

    expect(code, isNot(contains('⚠')));
    expect(code, isNot(contains('comment')));
    expect(code, contains(r"'字//不是注释 \' 引号'"));
    expect(code, contains('"「」"'));
    expect(code, contains(r"r'raw\'"));
  });
}

/// Non-ASCII code points the UI can show, each with where it comes from.
///
/// Stroke shards go through [CharacterEntry.fromJson] because that is what
/// the page renders (it normalises some characters); everything else is read
/// as raw text because it is displayed verbatim.
///
/// This must stay within what `tools/build_font_subset.py` puts in its
/// corpus, otherwise re-running it could not fix a failure here.
Map<int, String> _displayedCodePoints() {
  final origins = <int, String>{};

  void collect(Object? node, String origin) {
    if (node is Map) {
      for (final value in node.values) {
        collect(value, origin);
      }
    } else if (node is List) {
      for (final value in node) {
        collect(value, origin);
      }
    } else if (node is String) {
      for (final rune in node.runes) {
        if (rune > 0x7E) {
          origins.putIfAbsent(rune, () => origin);
        }
      }
    }
  }

  Object? decoded(File file) => jsonDecode(file.readAsStringSync());

  for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (file.path.endsWith('.dart')) {
      collect(_withoutComments(file.readAsStringSync()), file.path);
    }
  }
  for (final name in <String>['chars_index.json', 'radicals.json']) {
    collect(decoded(File('assets/data/$name')), 'assets/data/$name');
  }
  for (final file in _shards('assets/data/shards')) {
    final origin = 'assets/data/shards (${file.uri.pathSegments.last})';
    for (final raw in decoded(file) as List<dynamic>) {
      final entry = CharacterEntry.fromJson(
        Map<String, dynamic>.from(raw as Map<dynamic, dynamic>),
      );
      collect(<String>[
        entry.char,
        entry.pinyin,
        entry.radical,
        ...entry.examples,
        ...entry.strokeNames,
      ], origin);
    }
  }
  for (final file in _shards('assets/data/references')) {
    collect(decoded(file), file.path);
  }
  return origins;
}

List<File> _shards(String directory) => Directory(directory)
    .listSync()
    .whereType<File>()
    .where((file) => file.path.endsWith('.json'))
    .toList();

/// [source] minus its comments.
///
/// Dart identifiers are ASCII, so every non-ASCII character outside a comment
/// belongs to a string literal the app can show. (Comments are different:
/// a "⚠️" in a doc comment is no reason to grow the font.)
String _withoutComments(String source) {
  final out = StringBuffer();
  var i = 0;
  while (i < source.length) {
    final quote = _opensString(source, i);
    if (quote != null) {
      // Keep string literals whole: "//" inside one is not a comment.
      final raw = i > 0 && source[i - 1] == 'r';
      i += quote.length;
      out.write(quote);
      while (i < source.length && !source.startsWith(quote, i)) {
        if (!raw && source[i] == r'\') {
          out.write(source[i]);
          i += 1;
        }
        out.write(source[i]);
        i += 1;
      }
      out.write(quote);
      i += quote.length;
    } else if (source.startsWith('//', i)) {
      final lineEnd = source.indexOf('\n', i);
      i = lineEnd < 0 ? source.length : lineEnd;
    } else if (source.startsWith('/*', i)) {
      var depth = 1;
      i += 2;
      while (i < source.length && depth > 0) {
        if (source.startsWith('/*', i)) {
          depth += 1;
          i += 2;
        } else if (source.startsWith('*/', i)) {
          depth -= 1;
          i += 2;
        } else {
          i += 1;
        }
      }
    } else {
      out.write(source[i]);
      i += 1;
    }
  }
  return out.toString();
}

String? _opensString(String source, int i) {
  for (final quote in <String>["'''", '"""', "'", '"']) {
    if (source.startsWith(quote, i)) {
      return quote;
    }
  }
  return null;
}

/// Code points [ttf] maps to a real glyph, read from its `cmap` table.
Set<int> _coveredCodePoints(Uint8List ttf) {
  final data = ByteData.sublistView(ttf);
  final tableCount = data.getUint16(4);
  var cmap = -1;
  for (var i = 0; i < tableCount; i += 1) {
    final record = 12 + i * 16;
    if (String.fromCharCodes(ttf, record, record + 4) == 'cmap') {
      cmap = data.getUint32(record + 8);
    }
  }
  expect(cmap, greaterThanOrEqualTo(0), reason: 'font has no cmap table');

  final covered = <int>{};
  final subtableCount = data.getUint16(cmap + 2);
  for (var i = 0; i < subtableCount; i += 1) {
    final subtable = cmap + data.getUint32(cmap + 4 + i * 8 + 4);
    switch (data.getUint16(subtable)) {
      case 4:
        _readFormat4(data, subtable, covered);
      case 12:
        _readFormat12(data, subtable, covered);
    }
  }
  return covered;
}

void _readFormat4(ByteData data, int base, Set<int> covered) {
  final segments = data.getUint16(base + 6) ~/ 2;
  final endCodes = base + 14;
  final startCodes = endCodes + segments * 2 + 2;
  final idDeltas = startCodes + segments * 2;
  final idRangeOffsets = idDeltas + segments * 2;

  for (var segment = 0; segment < segments; segment += 1) {
    final start = data.getUint16(startCodes + segment * 2);
    final end = data.getUint16(endCodes + segment * 2);
    final rangeOffset = data.getUint16(idRangeOffsets + segment * 2);
    final delta = data.getUint16(idDeltas + segment * 2);
    // 0xFFFF is the mandatory final sentinel, not a mapped character.
    for (var codePoint = start; codePoint <= end && codePoint != 0xFFFF; codePoint += 1) {
      var glyph = 0;
      if (rangeOffset == 0) {
        glyph = (codePoint + delta) & 0xFFFF;
      } else {
        final address = idRangeOffsets + segment * 2 + rangeOffset + (codePoint - start) * 2;
        glyph = data.getUint16(address);
        if (glyph != 0) {
          glyph = (glyph + delta) & 0xFFFF;
        }
      }
      if (glyph != 0) {
        covered.add(codePoint);
      }
    }
  }
}

void _readFormat12(ByteData data, int base, Set<int> covered) {
  final groups = data.getUint32(base + 12);
  for (var group = 0; group < groups; group += 1) {
    final record = base + 16 + group * 12;
    if (data.getUint32(record + 8) == 0) {
      continue;
    }
    for (var codePoint = data.getUint32(record);
        codePoint <= data.getUint32(record + 4);
        codePoint += 1) {
      covered.add(codePoint);
    }
  }
}
