/// 将新华字典原始释义文本清洗并拆分为「简要现代释义」「字源」「完整条目」。
class FormattedDefinition {
  const FormattedDefinition({
    required this.summaryLines,
    required this.fullLines,
    this.etymology,
  });

  final List<String> summaryLines;
  final List<String> fullLines;
  final String? etymology;
}

final RegExp _dividerRe = RegExp(r'^[\u2500\u2014\-_=]{3,}$');
final RegExp _emptyNumberRe = RegExp(r'^[\u2460-\u2469\u2488-\u2491]\s*$');
final RegExp _etymologyRe = RegExp(
  r'\(((?:象形|形声|会意|指事|转注|假借)[^)]*)\)',
);
final RegExp _numberedStartRe = RegExp(
  r'^(?:[\u2460-\u2469\u2488-\u2491]|\d+\.|【|（|\(|〈)',
);
final RegExp _sentenceEndRe = RegExp(
  r'[。！？；：\u201d）)]$|^[①②③④⑤⑥⑦⑧⑨⑩⒈⒉⒊⒋⒌⒍⒎⒏⒐]',
);

FormattedDefinition formatChineseDefinition(String char, String raw) {
  final normalized = raw
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll('\u3000', ' ');

  final cleanedLines = <String>[];
  String? etymology;

  for (final rawLine in normalized.split('\n')) {
    var line = rawLine.trim().replaceAll(RegExp(r' {2,}'), ' ');
    if (line.isEmpty ||
        _dividerRe.hasMatch(line) ||
        _emptyNumberRe.hasMatch(line) ||
        line == char) {
      continue;
    }

    // 清理字典抓取残留的孤立半边引号或截断尾部。
    if (!line.contains('\u201c') && line.contains('\u201d')) {
      line = line.replaceAll('\u201d', '');
    }
    if (!line.contains('』') && line.contains('『')) {
      line = line.replaceAll('『', '');
    }
    line = line.replaceFirst(RegExp(r'[（(][^）)]*$'), '').trim();
    if (line.isEmpty ||
        line == char ||
        (line.startsWith('又如') && line.length <= 6)) {
      continue;
    }

    // 提取字源括号说明（如「(形声。从木,且声。本义木筏)」）。
    final etyMatch = _etymologyRe.firstMatch(line);
    if (etyMatch != null && etymology == null) {
      final inner = etyMatch.group(1)?.trim() ?? '';
      if (inner.length >= 4) {
        etymology = inner;
      }
      // 若整行基本只是「异体字 + 字源 + 无调拼音」，不把它当普通释义行重复展示。
      final remainder = line
          .replaceRange(etyMatch.start, etyMatch.end, '')
          .replaceAll(RegExp(r'[a-zA-Z\s]+'), '')
          .trim();
      if (remainder.length <= 2) {
        continue;
      }
    }

    // 合并被硬换行拆断的句子（如「使\n法兰克王国...」）。
    if (cleanedLines.isNotEmpty) {
      final prev = cleanedLines.last;
      final shouldMerge = !_sentenceEndRe.hasMatch(prev) &&
          !_numberedStartRe.hasMatch(line) &&
          !_isModernHeader(line, char) &&
          (prev.length >= 18 || prev.length <= 2 || prev.contains('【'));
      if (shouldMerge) {
        cleanedLines[cleanedLines.length - 1] = '$prev$line';
        continue;
      }
    }

    cleanedLines.add(line);
  }

  // 提取现代释义段（从「字 + 带调拼音」头行开始，遇到「【」百科扩展词条为止）。
  final modernLines = <String>[];
  var inModern = false;
  for (final line in cleanedLines) {
    if (_isModernHeader(line, char)) {
      inModern = true;
      modernLines.add(line);
      continue;
    }
    if (inModern) {
      if (line.startsWith('【')) {
        break;
      }
      modernLines.add(line);
    }
  }

  final hasModernSenses = modernLines.length >= 2;
  final summaryLines = <String>[
    if (hasModernSenses)
      ...modernLines.take(6)
    else
      ...cleanedLines.take(6),
  ];

  // 去重构建完整条目列表（现代释义置顶，其余紧随）。
  final seen = <String>{};
  final fullLines = <String>[];
  void addUnique(String line) {
    if (seen.add(line)) {
      fullLines.add(line);
    }
  }

  for (final line in modernLines) {
    addUnique(line);
  }
  if (etymology != null) {
    addUnique('字源：$etymology');
  }
  for (final line in cleanedLines) {
    addUnique(line);
  }

  if (summaryLines.isEmpty && etymology != null) {
    summaryLines.add(etymology);
  }

  return FormattedDefinition(
    summaryLines: summaryLines,
    fullLines: fullLines,
    etymology: etymology,
  );
}

bool _isModernHeader(String line, String char) {
  final escaped = RegExp.escape(char);
  return RegExp(
    '^$escaped(?:（[^）]+）)?\\s*[a-zāáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜü]+',
  ).hasMatch(line);
}
