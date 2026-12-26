import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dictionary_providers.dart';
import '../domain/character_entry.dart';

/// 最近查看的汉字（去重置顶，最多保留 12 字）。
class RecentCharsController extends StateNotifier<List<String>> {
  RecentCharsController() : super(const <String>[]);

  static const int maxCount = 12;

  void record(String char) {
    final trimmed = char.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final next = <String>[
      trimmed,
      for (final existing in state)
        if (existing != trimmed) existing,
    ];
    state = next.length > maxCount ? next.sublist(0, maxCount) : next;
  }

  void clear() {
    state = const <String>[];
  }
}

final recentCharsProvider =
    StateNotifierProvider<RecentCharsController, List<String>>(
        (ref) => RecentCharsController());

final recentCharacterEntriesProvider =
    FutureProvider<List<CharacterEntry>>((ref) async {
  final chars = ref.watch(recentCharsProvider);
  if (chars.isEmpty) {
    return const <CharacterEntry>[];
  }
  return ref.watch(dictionaryRepositoryProvider).searchByChars(chars);
});
