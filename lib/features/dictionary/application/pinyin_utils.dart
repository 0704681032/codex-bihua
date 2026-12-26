/// 汉语拼音规范化、声调提取、排序与搜索匹配工具。
const Map<String, String> _toneToBase = <String, String>{
  'ā': 'a', 'á': 'a', 'ǎ': 'a', 'à': 'a',
  'ē': 'e', 'é': 'e', 'ě': 'e', 'è': 'e',
  'ī': 'i', 'í': 'i', 'ǐ': 'i', 'ì': 'i',
  'ō': 'o', 'ó': 'o', 'ǒ': 'o', 'ò': 'o',
  'ū': 'u', 'ú': 'u', 'ǔ': 'u', 'ù': 'u',
  'ǖ': 'v', 'ǘ': 'v', 'ǚ': 'v', 'ǜ': 'v', 'ü': 'v',
  'ḿ': 'm',
};

const Map<String, int> _toneMarks = <String, int>{
  'ā': 1, 'ē': 1, 'ī': 1, 'ō': 1, 'ū': 1, 'ǖ': 1,
  'á': 2, 'é': 2, 'í': 2, 'ó': 2, 'ú': 2, 'ǘ': 2, 'ḿ': 2,
  'ǎ': 3, 'ě': 3, 'ǐ': 3, 'ǒ': 3, 'ǔ': 3, 'ǚ': 3,
  'à': 4, 'è': 4, 'ì': 4, 'ò': 4, 'ù': 4, 'ǜ': 4,
};

/// 去掉声调与末尾数字声调（如 `zhōng` -> `zhong`，`lǜ` -> `lv`，`bi3` -> `bi`）。
String stripTones(String pinyin) {
  final buffer = StringBuffer();
  final lowered = pinyin.trim().toLowerCase();
  for (var i = 0; i < lowered.length; i += 1) {
    final ch = lowered[i];
    if (ch == 'u' && i + 1 < lowered.length && lowered[i + 1] == ':') {
      buffer.write('v');
      i += 1;
      continue;
    }
    buffer.write(_toneToBase[ch] ?? ch);
  }
  return buffer.toString().replaceFirst(RegExp(r'[1-5]+$'), '');
}

/// 返回音节的声调（1..4）；轻声或无声调返回 5。
int toneOf(String pinyin) {
  final trimmed = pinyin.trim().toLowerCase();
  for (var i = 0; i < trimmed.length; i += 1) {
    final tone = _toneMarks[trimmed[i]];
    if (tone != null) {
      return tone;
    }
  }
  final digitMatch = RegExp(r'([1-5])$').firstMatch(trimmed);
  if (digitMatch != null) {
    return int.parse(digitMatch.group(1)!);
  }
  return 5;
}

/// 按汉语拼音字母序 + 声调（1→2→3→4→轻声）排序，避免 Unicode 码点把 `ā` 排到 `z` 后。
int comparePinyin(String a, String b) {
  final baseDiff = stripTones(a).compareTo(stripTones(b));
  if (baseDiff != 0) {
    return baseDiff;
  }
  final toneDiff = toneOf(a).compareTo(toneOf(b));
  if (toneDiff != 0) {
    return toneDiff;
  }
  return a.compareTo(b);
}

bool _hasExplicitTone(String query) {
  final trimmed = query.trim().toLowerCase();
  if (RegExp(r'[1-5]$').hasMatch(trimmed)) {
    return true;
  }
  for (var i = 0; i < trimmed.length; i += 1) {
    if (_toneMarks.containsKey(trimmed[i])) {
      return true;
    }
  }
  return false;
}

/// 筛选弹层匹配：无调查询同时匹配该音节各声调（并支持 `lv`/`lu`/`lü` 匹配 `lǜ`）。
bool matchesPinyinQuery(String option, String rawQuery) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) {
    return true;
  }
  final optBase = stripTones(option);
  final queryBase = stripTones(query);
  if (queryBase.isEmpty) {
    return false;
  }

  final baseMatched = optBase.contains(queryBase) ||
      (queryBase.contains('u') && optBase.contains(queryBase.replaceAll('u', 'v')));
  if (!baseMatched) {
    return false;
  }
  if (_hasExplicitTone(query)) {
    return toneOf(option) == toneOf(query);
  }
  return true;
}

/// 精确音节匹配（用于首页搜索框直接输入拼音查字，如 `huo` 或 `huo3`）。
bool matchesExactPinyinSyllable(String option, String rawQuery) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) {
    return false;
  }
  final optBase = stripTones(option);
  final queryBase = stripTones(query);
  if (queryBase.isEmpty) {
    return false;
  }
  final sameBase = optBase == queryBase ||
      (queryBase.contains('u') && optBase == queryBase.replaceAll('u', 'v'));
  if (!sameBase) {
    return false;
  }
  if (_hasExplicitTone(query)) {
    return toneOf(option) == toneOf(query);
  }
  return true;
}

/// 判断输入是否为纯拼音查询（不含汉字，至少 1 个字母，仅含字母/声调元音/ü/末尾声调数字）。
bool looksLikePinyinQuery(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  final hasLetter = RegExp(r'[a-zA-Zāáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜü]')
      .hasMatch(trimmed);
  if (!hasLetter) {
    return false;
  }
  return RegExp(r'^[a-zA-Zāáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜü:]+[1-5]?$').hasMatch(trimmed);
}
