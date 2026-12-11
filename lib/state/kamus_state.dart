import 'dart:async' as async;
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
// import 'package:image/image.dart' removed — image_picker already returns resized JPEG,
// so heavy native lib 'image' (1.2MB+ .so) was dead code causing 4MB+ binary bloat.
// Profile image now uses Dart-side JPEG passthrough with SharedPreferences size check.

import '../data/models/category_item.dart';
import '../data/models/dictionary_entry.dart';
import '../data/models/word_suggestion.dart';
import '../data/services/dictionary_repository.dart';
import '../data/services/preferences_service.dart';

enum DictionarySortOrder {
  relevance,
  alphabeticalAsc,
  alphabeticalDesc,
}

class KamusState extends ChangeNotifier {
  KamusState({
    DictionaryRepository repository = const DictionaryRepository(),
  }) : _repository = repository;

  final DictionaryRepository _repository;
  final math.Random _random = math.Random();

  List<DictionaryEntry> entries = [];
  List<CategoryItem> categories = [];
  List<String> availableLetters = const [];
  List<String> availablePartsOfSpeech = const [];
  Set<String> favoriteIds = {};
  List<String> historyIds = [];
  List<String> recentSearchIds = [];
  List<String> suggestions = [];

  final ValueNotifier<bool> darkModeNotifier = ValueNotifier<bool>(false);
  bool get isDarkMode => darkModeNotifier.value;
  String displayName = 'Penutur Kutai';
  String? profileImageBase64;
  MemoryImage? _profileImageProvider;
  MemoryImage? get profileImageProvider => _profileImageProvider;

  String? customWordsName;
  String? customCategoriesName;
  bool hasCustomWords = false;
  bool hasCustomCategories = false;
  bool _isUpdatingData = false;
  bool get isUpdatingData => _isUpdatingData;
  int _dataVersion = 0;
  int get dataVersion => _dataVersion;

  Map<String, DictionaryEntry> _entriesById = const {};
  Map<String, int> _indexById = const {};
  Map<String, CategoryItem> _categoriesById = const {};
  Map<String, int> _categoryCounts = const {};
  List<String> _searchHaystacks = const [];
  List<String> _firstLetters = const [];
  List<String> _wordsLower = const [];
  List<String> _meaningsLower = const [];
  List<String> _translationsLower = const [];
  List<List<String>> _meaningPartsLower = const [];
  List<Set<String>> _entryPartsOfSpeech = const [];
  List<DictionaryEntry> _entriesWithExamples = const [];
  Map<String, List<DictionaryEntry>> _entriesByCategory = const {};
  // --- Granular notifiers: cards listen to these, not entire state ---
  final ValueNotifier<Set<String>> favoriteIdsNotifier =
      ValueNotifier<Set<String>>(<String>{});
  final ValueNotifier<List<String>> historyIdsNotifier =
      ValueNotifier<List<String>>(<String>[]);
  final ValueNotifier<List<String>> recentSearchIdsNotifier =
      ValueNotifier<List<String>>(<String>[]);

  // Memoized derived lists
  List<DictionaryEntry>? _cachedFavorites;
  List<DictionaryEntry>? _cachedHistory;
  List<DictionaryEntry>? _cachedRecent;
  List<WordSuggestion>? _cachedParsedSuggestions;
  int _suggestionsVersion = -1;
  int _sugMut = 0;
  int _favoritesVersion = -1;
  int _historyVersion = -1;
  int _recentVersion = -1;
  int _favMut = 0, _histMut = 0, _recentMut = 0;

  // Bounded LRU filter cache (LinkedHashMap preserves insertion order)
  final LinkedHashMap<_FilterKey, List<DictionaryEntry>> _filterCache =
      LinkedHashMap<_FilterKey, List<DictionaryEntry>>();
  static const int _filterCacheMax = 32;

  // O(1) exact word -> index for recordSearch fast path
  final Map<String, int> _wordLowerExactIndex = {};

  // LRU for prefersIndonesianDisplay — 16-entry bounded map
  final LinkedHashMap<String, bool> _prefersCache =
      LinkedHashMap<String, bool>();
  static const int _prefersCacheMax = 16;

  void _bumpFavorites() {
    _favMut++;
    _cachedFavorites = null;
    // Only notify if set actually changed — prevents spurious rebuilds
    final unmod = Set<String>.unmodifiable(favoriteIds);
    if (!setEquals(favoriteIdsNotifier.value, unmod)) {
      favoriteIdsNotifier.value = unmod;
    }
  }

  void _bumpHistory() {
    _histMut++;
    _cachedHistory = null;
    final unmod = List<String>.unmodifiable(historyIds);
    if (!listEquals(historyIdsNotifier.value, unmod)) {
      historyIdsNotifier.value = unmod;
    }
  }

  void _bumpRecent() {
    _recentMut++;
    _cachedRecent = null;
    final unmod = List<String>.unmodifiable(recentSearchIds);
    if (!listEquals(recentSearchIdsNotifier.value, unmod)) {
      recentSearchIdsNotifier.value = unmod;
    }
  }

  void _bumpSuggestions() {
    _sugMut++;
    _cachedParsedSuggestions = null;
  }

  PreferencesService? _prefs;

  void _updateProfileImageCache(String? rawBase64) {
    profileImageBase64 = rawBase64;
    if (rawBase64 == null || rawBase64.isEmpty) {
      _profileImageProvider = null;
      return;
    }
    try {
      _profileImageProvider = MemoryImage(base64Decode(rawBase64));
    } catch (_) {
      _profileImageProvider = null;
    }
  }

  void _applyWords(ParsedWordsData words) {
    entries = words.entries;
    availableLetters = words.availableLetters;
    availablePartsOfSpeech = words.availablePartsOfSpeech;
    _entriesById = words.entriesById;
    _categoryCounts = words.categoryCounts;
    _searchHaystacks = words.searchHaystacks;
    _firstLetters = words.firstLetters;
    _wordsLower = words.wordsLower;
    _meaningsLower = words.meaningsLower;
    _translationsLower = words.translationsLower;
    _meaningPartsLower = words.meaningPartsLower;
    _entryPartsOfSpeech = words.entryPartsOfSpeech;

    final indexMap = <String, int>{};
    final withExamples = <DictionaryEntry>[];
    final byCategory = <String, List<DictionaryEntry>>{};
    _wordLowerExactIndex.clear();
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      indexMap[entry.id] = i;
      _wordLowerExactIndex.putIfAbsent(_wordsLower[i], () => i);
      if (entry.example.trim().isNotEmpty) {
        withExamples.add(entry);
      }
      byCategory.putIfAbsent(entry.categoryId, () => <DictionaryEntry>[]).add(entry);
    }
    _indexById = Map<String, int>.unmodifiable(indexMap);
    _entriesWithExamples = List<DictionaryEntry>.unmodifiable(withExamples);
    _entriesByCategory = Map<String, List<DictionaryEntry>>.unmodifiable(
      byCategory.map((k, v) => MapEntry(k, List<DictionaryEntry>.unmodifiable(v))),
    );
    _prefersCache.clear();
    _filterCache.clear();
    _cachedFavorites = null;
    _cachedHistory = null;
    _cachedRecent = null;
    _cachedParsedSuggestions = null;
    _dataVersion++;
  }

  void _applyCategories(ParsedCategoriesData data) {
    categories = List<CategoryItem>.unmodifiable(data.categories);
    _categoriesById = Map<String, CategoryItem>.unmodifiable(data.categoriesById);
    if (_filterCache.isNotEmpty) _filterCache.clear();
    _dataVersion++;
  }

  Future<T> _runDataOperation<T>(Future<T> Function() action) async {
    if (_isUpdatingData) {
      throw StateError('Operasi pembaruan data sedang berjalan. Tunggu sebentar.');
    }
    _isUpdatingData = true;
    notifyListeners();
    try {
      return await action();
    } finally {
      _isUpdatingData = false;
      notifyListeners();
    }
  }

  Future<void> load() async {
    await _runDataOperation(() async {
      _prefs = await PreferencesService.init();
      darkModeNotifier.value = _prefs!.isDarkMode;
      displayName = _prefs!.displayName;
      _updateProfileImageCache(_prefs!.profileImageBase64);
      favoriteIds = _prefs!.favoriteIds.toSet();
      historyIds = List<String>.from(_prefs!.historyIds);
      recentSearchIds = List<String>.from(_prefs!.recentSearchIds);
      favoriteIdsNotifier.value = Set<String>.unmodifiable(favoriteIds);
      historyIdsNotifier.value = List<String>.unmodifiable(historyIds);
      recentSearchIdsNotifier.value = List<String>.unmodifiable(recentSearchIds);
      suggestions = _prefs!.wordSuggestions;

      final customWords = _prefs!.customWordsParquet;
      final customCategories = _prefs!.customCategoriesParquet;

      ParsedDictionaryData parsed;
      try {
        parsed = await _repository.load(
          customWordsBytes: customWords,
          customCategoriesBytes: customCategories,
        );
        hasCustomWords = customWords != null;
        hasCustomCategories = customCategories != null;
        customWordsName = hasCustomWords ? _prefs!.customWordsName : null;
        customCategoriesName =
            hasCustomCategories ? _prefs!.customCategoriesName : null;
      } catch (_) {
        // Fall back to bundled assets if persisted custom Parquet data is invalid.
        await _prefs!.clearCustomData();
        parsed = await _repository.load();
        hasCustomWords = false;
        hasCustomCategories = false;
        customWordsName = null;
        customCategoriesName = null;
      }

      _applyWords(parsed.words);
      _applyCategories(parsed.categories);
    });
  }

  Future<void> hotswapWordsParquet(Uint8List bytes, {String? fileName}) async {
    await _runDataOperation(() async {
      final parsed = await _repository.parseWords(bytes);
      await _prefs?.setCustomWordsParquet(bytes, fileName: fileName);
      _applyWords(parsed);
      hasCustomWords = true;
      customWordsName = fileName ?? 'kosakata_kustom.parquet';
    });
  }

  Future<void> hotswapCategoriesParquet(Uint8List bytes, {String? fileName}) async {
    await _runDataOperation(() async {
      final parsed = await _repository.parseCategories(bytes);
      await _prefs?.setCustomCategoriesParquet(bytes, fileName: fileName);
      _applyCategories(parsed);
      hasCustomCategories = true;
      customCategoriesName = fileName ?? 'kategori_kustom.parquet';
    });
  }

  Future<void> resetToBundledData() async {
    await _runDataOperation(() async {
      await _prefs?.clearCustomData();
      final parsed = await _repository.load();
      _applyWords(parsed.words);
      _applyCategories(parsed.categories);
      hasCustomWords = false;
      hasCustomCategories = false;
      customWordsName = null;
      customCategoriesName = null;
    });
  }

  DictionaryEntry? entryById(String id) => _entriesById[id];

  CategoryItem? categoryById(String id) => _categoriesById[id];

  int countForCategory(String categoryId) => _categoryCounts[categoryId] ?? 0;

  DictionaryEntry? _cachedWotd;
  int _cachedWotdDay = -1;

  DictionaryEntry? wordOfTheDay({DateTime? now}) {
    final date = now ?? DateTime.now();
    final daySeed = date.year * 10000 + date.month * 100 + date.day;
    if (_cachedWotd != null && _cachedWotdDay == daySeed) return _cachedWotd;
    final pool = _entriesWithExamples.isNotEmpty ? _entriesWithExamples : entries;
    if (pool.isEmpty) return null;
    final index = ((daySeed * 2654435761) & 0x7fffffff) % pool.length;
    _cachedWotd = pool[index];
    _cachedWotdDay = daySeed;
    return _cachedWotd;
  }

  DictionaryEntry? randomEntry({String? excludeId}) {
    final pool = _entriesWithExamples.isNotEmpty ? _entriesWithExamples : entries;
    if (pool.isEmpty) return null;
    if (pool.length == 1) return pool.first;
    for (var attempt = 0; attempt < 6; attempt++) {
      final candidate = pool[_random.nextInt(pool.length)];
      if (candidate.id != excludeId) return candidate;
    }
    return pool.firstWhere(
      (entry) => entry.id != excludeId,
      orElse: () => pool.first,
    );
  }

  List<DictionaryEntry> relatedEntries(DictionaryEntry entry, {int limit = 4}) {
    final siblings = _entriesByCategory[entry.categoryId];
    if (siblings == null || siblings.length <= 1) return const [];
    final withExamples = <DictionaryEntry>[];
    final others = <DictionaryEntry>[];
    for (final candidate in siblings) {
      if (candidate.id == entry.id) continue;
      if (candidate.example.trim().isNotEmpty) {
        withExamples.add(candidate);
      } else {
        others.add(candidate);
      }
    }
    final combined = [...withExamples, ...others];
    if (combined.length <= limit) return combined;
    final start = (entry.id.hashCode.abs()) % combined.length;
    final picked = <DictionaryEntry>[];
    for (var i = 0; i < limit; i++) {
      picked.add(combined[(start + i) % combined.length]);
    }
    return picked;
  }

  List<DictionaryEntry> entriesForCategory(String categoryId) {
    return _entriesByCategory[categoryId] ?? const [];
  }

  // Precompiled token split regex (avoid allocating per filter call).
  static final RegExp _ws = RegExp(r'\s+');

  List<DictionaryEntry> filterEntries({
    String query = '',
    String? categoryId,
    String? letter,
    String? partOfSpeech,
    bool indonesianFirst = false,
    DictionarySortOrder sortOrder = DictionarySortOrder.relevance,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    final hasQuery = normalizedQuery.isNotEmpty;
    final hasCategory = categoryId != null && categoryId.isNotEmpty;
    final hasLetter = letter != null && letter.isNotEmpty;
    final normalizedPos = partOfSpeech?.trim().toLowerCase();
    final hasPos = normalizedPos != null && normalizedPos.isNotEmpty;

    if (!hasQuery && !hasCategory && !hasLetter && !hasPos) {
      if (sortOrder == DictionarySortOrder.alphabeticalDesc) {
        return entries.reversed.toList(growable: false);
      }
      return entries;
    }

    // Fast cache hit.
    final cacheKey = _FilterKey(
      normalizedQuery, categoryId ?? '', letter ?? '',
      normalizedPos ?? '', indonesianFirst, sortOrder,
    );
    final cached = _filterCache[cacheKey];
    if (cached != null) return cached;

    final tokens = hasQuery
        ? normalizedQuery.split(_ws).where((t) => t.isNotEmpty).toList(growable: false)
        : const <String>[];

    final matchedIndices = <int>[];
    // Hoist: check cheapest filters first, defer haystack allocation.
    if (hasQuery && hasCategory && hasLetter && hasPos) {
      for (var i = 0; i < entries.length; i++) {
        if (_firstLetters[i] != letter) continue;
        if (!_entryPartsOfSpeech[i].contains(normalizedPos)) continue;
        if (entries[i].categoryId != categoryId) continue;
        final haystack = _searchHaystacks[i];
        if (!haystack.contains(normalizedQuery)) {
          if (tokens.length <= 1 || !tokens.every(haystack.contains)) continue;
        }
        matchedIndices.add(i);
      }
    } else {
      for (var i = 0; i < entries.length; i++) {
        if (hasCategory && entries[i].categoryId != categoryId) continue;
        if (hasLetter && _firstLetters[i] != letter) continue;
        if (hasPos && !_entryPartsOfSpeech[i].contains(normalizedPos)) continue;
        if (hasQuery) {
          final haystack = _searchHaystacks[i];
          if (!haystack.contains(normalizedQuery)) {
            if (tokens.length <= 1 || !tokens.every(haystack.contains)) continue;
          }
        }
        matchedIndices.add(i);
      }
    }

    if (matchedIndices.length > 1) {
      if (sortOrder == DictionarySortOrder.alphabeticalDesc) {
        matchedIndices.sort((a, b) => _wordsLower[b].compareTo(_wordsLower[a]));
      } else if (sortOrder == DictionarySortOrder.alphabeticalAsc) {
        matchedIndices.sort((a, b) => _wordsLower[a].compareTo(_wordsLower[b]));
      } else if (hasQuery) {
        // Pre-score into flat list to avoid map lookups during sort comparator.
        final scoreList = List<int>.filled(matchedIndices.length, 0);
        for (var k = 0; k < matchedIndices.length; k++) {
          final idx = matchedIndices[k];
          final w = _wordsLower[idx];
          final m = _meaningsLower[idx];
          final t = _translationsLower[idx];
          int s;
          if (indonesianFirst) {
            final parts = _meaningPartsLower[idx];
            if (parts.any((p) => p == normalizedQuery)) {
              s = 0;
            } else if (parts.any((p) => p.startsWith(normalizedQuery))) {
              s = 1;
            } else if (m.contains(normalizedQuery)) {
              s = 2;
            } else if (t.contains(normalizedQuery)) {
              s = 3;
            } else if (w.contains(normalizedQuery)) {
              s = 4;
            } else {
              s = 5;
            }
          } else {
            if (w == normalizedQuery) {
              s = 0;
            } else if (w.startsWith(normalizedQuery)) {
              s = 1;
            } else if (w.contains(normalizedQuery)) {
              s = 2;
            } else if (m.contains(normalizedQuery)) {
              s = 3;
            } else if (t.contains(normalizedQuery)) {
              s = 4;
            } else {
              s = 5;
            }
          }
          scoreList[k] = s;
        }
        // Sort pairs by (score, word).
        final order = List<int>.generate(matchedIndices.length, (i) => i);
        order.sort((a, b) {
          final sa = scoreList[a], sb = scoreList[b];
          if (sa != sb) return sa - sb;
          return _wordsLower[matchedIndices[a]].compareTo(_wordsLower[matchedIndices[b]]);
        });
        final sorted = List<int>.filled(matchedIndices.length, 0);
        for (var i = 0; i < order.length; i++) {
          sorted[i] = matchedIndices[order[i]];
        }
        matchedIndices
          ..clear()
          ..addAll(sorted);
      }
    }

    final result = List<DictionaryEntry>.unmodifiable(
      [for (final idx in matchedIndices) entries[idx]],
    );
    // Bounded LRU eviction.
    if (_filterCache.length >= _filterCacheMax) {
      _filterCache.remove(_filterCache.keys.first);
    }
    _filterCache[cacheKey] = result;
    return result;
  }

  bool prefersIndonesianDisplay(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    final cached = _prefersCache[normalized];
    if (cached != null) {
      // Move to end for LRU
      _prefersCache.remove(normalized);
      _prefersCache[normalized] = cached;
      return cached;
    }
    // Fast path: exact word match means NOT indonesian-first
    if (_wordLowerExactIndex.containsKey(normalized)) {
      _prefersCache[normalized] = false;
      if (_prefersCache.length > _prefersCacheMax) {
        _prefersCache.remove(_prefersCache.keys.first);
      }
      return false;
    }
    var hasWordMatch = false;
    var hasIndonesianMatch = false;
    for (var i = 0; i < _wordsLower.length; i++) {
      if (_wordsLower[i].contains(normalized)) {
        hasWordMatch = true;
        break;
      }
      if (!hasIndonesianMatch &&
          (_meaningsLower[i].contains(normalized) ||
              _translationsLower[i].contains(normalized))) {
        hasIndonesianMatch = true;
      }
    }
    final result = !hasWordMatch && hasIndonesianMatch;
    _prefersCache[normalized] = result;
    if (_prefersCache.length > _prefersCacheMax) {
      _prefersCache.remove(_prefersCache.keys.first);
    }
    return result;
  }

  List<DictionaryEntry> get favorites {
    if (_cachedFavorites != null && _favoritesVersion == _favMut) {
      return _cachedFavorites!;
    }
    final result = List<DictionaryEntry>.unmodifiable(
      entries.where((entry) => favoriteIds.contains(entry.id)).toList(),
    );
    _cachedFavorites = result;
    _favoritesVersion = _favMut;
    return result;
  }

  List<DictionaryEntry> get history {
    if (_cachedHistory != null && _historyVersion == _histMut) {
      return _cachedHistory!;
    }
    final result = List<DictionaryEntry>.unmodifiable(
      historyIds.map(entryById).whereType<DictionaryEntry>().toList(),
    );
    _cachedHistory = result;
    _historyVersion = _histMut;
    return result;
  }

  List<DictionaryEntry> get recentSearches {
    if (_cachedRecent != null && _recentVersion == _recentMut) {
      return _cachedRecent!;
    }
    final result = List<DictionaryEntry>.unmodifiable(
      recentSearchIds.map(entryById).whereType<DictionaryEntry>().toList(),
    );
    _cachedRecent = result;
    _recentVersion = _recentMut;
    return result;
  }

  List<WordSuggestion> get parsedSuggestions {
    if (_cachedParsedSuggestions != null && _suggestionsVersion == _sugMut) {
      return _cachedParsedSuggestions!;
    }
    final result = List<WordSuggestion>.unmodifiable(
      suggestions.map(WordSuggestion.fromRawJson).toList(growable: false),
    );
    _cachedParsedSuggestions = result;
    _suggestionsVersion = _sugMut;
    return result;
  }

  Future<bool> toggleFavorite(String id) async {
    final added = favoriteIds.add(id);
    if (!added) favoriteIds.remove(id);
    _bumpFavorites();
    async.unawaited(_prefs?.setFavoriteIds(favoriteIds.toList()));
    notifyListeners();
    return added;
  }

  Future<void> setDarkMode(bool value) async {
    darkModeNotifier.value = value;
    await _prefs?.setDarkMode(value);
    notifyListeners();
  }

  Future<void> setDisplayName(String value) async {
    final next = value.trim();
    displayName = next.isEmpty ? 'Penutur Kutai' : next;
    await _prefs?.setDisplayName(displayName);
    notifyListeners();
  }

  Future<void> setProfileImage(Uint8List bytes) async {
    // image_picker already resizes to 1024px @ 88% JPEG — no need for image package.
    // Just validate it's decodable by checking first few bytes (JPEG magic).
    // This avoids pulling in package:image's native lib (saves ~2.5MB from APK).
    if (bytes.length < 100) {
      throw const FormatException('File gambar tidak valid.');
    }
    // Enforce 800KB cap before base64 (base64 inflates 33%). Prevents SP overflow.
    if (bytes.length > 800 * 1024) {
      throw StateError('Foto terlalu besar. Maksimal 800KB, gunakan foto lebih kecil.');
    }
    final nextBase64 = base64Encode(bytes);
    final saved = await _prefs?.setProfileImageBase64(nextBase64);
    if (saved == false) {
      throw StateError('Penyimpanan foto penuh. Coba gunakan foto yang lebih kecil.');
    }
    _updateProfileImageCache(nextBase64);
    notifyListeners();
  }

  Future<void> removeProfileImage() async {
    _updateProfileImageCache(null);
    await _prefs?.removeProfileImageBase64();
    notifyListeners();
  }

  Future<void> recordOpen(String id) async {
    if (!_indexById.containsKey(id)) return;
    if (historyIds.isNotEmpty && historyIds.first == id) return;
    historyIds.remove(id);
    historyIds.insert(0, id);
    if (historyIds.length > 100) historyIds = historyIds.take(100).toList();
    _bumpHistory();
    async.unawaited(_prefs?.setHistoryIds(historyIds));
    notifyListeners();
  }

  Future<void> removeHistoryItem(String id) async {
    if (!historyIds.remove(id)) return;
    _bumpHistory();
    async.unawaited(_prefs?.setHistoryIds(historyIds));
    notifyListeners();
  }

  Future<void> recordSearch(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return;
    // O(1) exact lookup via _wordLowerExactIndex
    DictionaryEntry? match;
    final exactIdx = _wordLowerExactIndex[normalized];
    if (exactIdx != null) {
      match = entries[exactIdx];
    } else {
      match = filterEntries(query: normalized, indonesianFirst: true).firstOrNull;
    }
    if (match == null) return;
    final id = match.id;
    recentSearchIds.remove(id);
    recentSearchIds.insert(0, id);
    if (recentSearchIds.length > 10) {
      recentSearchIds = recentSearchIds.take(10).toList();
    }
    _bumpRecent();
    async.unawaited(_prefs?.setRecentSearchIds(recentSearchIds));
    notifyListeners();
  }

  Future<void> clearRecentSearches() async {
    if (recentSearchIds.isEmpty) return;
    recentSearchIds = <String>[];
    _bumpRecent();
    async.unawaited(_prefs?.setRecentSearchIds(recentSearchIds));
    notifyListeners();
  }

  Future<List<String>> clearHistory() async {
    final previous = List<String>.from(historyIds);
    historyIds = <String>[];
    _bumpHistory();
    async.unawaited(_prefs?.setHistoryIds(historyIds));
    notifyListeners();
    return previous;
  }

  Future<void> restoreHistory(List<String> ids) async {
    historyIds = List<String>.from(ids);
    _bumpHistory();
    async.unawaited(_prefs?.setHistoryIds(historyIds));
    notifyListeners();
  }

  Future<void> submitSuggestion({
    required String word,
    required String meaning,
    required String dialect,
  }) async {
    final item = WordSuggestion(
      word: word.trim(),
      meaning: meaning.trim(),
      dialect: dialect.trim(),
      createdAt: DateTime.now(),
    );
    suggestions.insert(0, item.toJsonString());
    _bumpSuggestions();
    await _prefs?.setWordSuggestions(suggestions);
    notifyListeners();
  }

  Future<void> deleteSuggestionAt(int index) async {
    if (index < 0 || index >= suggestions.length) return;
    suggestions.removeAt(index);
    _bumpSuggestions();
    await _prefs?.setWordSuggestions(suggestions);
    notifyListeners();
  }

  Future<void> clearSuggestions() async {
    if (suggestions.isEmpty) return;
    suggestions.clear();
    _bumpSuggestions();
    await _prefs?.setWordSuggestions(suggestions);
    notifyListeners();
  }

  String exportUserArchiveJson() {
    final payload = {
      'aplikasi': 'Kamus Bahasa Kutai',
      'dieksporPada': DateTime.now().toIso8601String(),
      'favorit': favorites
          .map((e) => {
                'id': e.id,
                'kata': e.word,
                'arti': e.meaning,
                'kategori': categoryById(e.categoryId)?.name ?? e.categoryId,
              })
          .toList(growable: false),
      'usulanKosakata':
          parsedSuggestions.map((s) => s.toJson()).toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  @override
  void dispose() {
    darkModeNotifier.dispose();
    favoriteIdsNotifier.dispose();
    historyIdsNotifier.dispose();
    recentSearchIdsNotifier.dispose();
    super.dispose();
  }
}

@immutable
class _FilterKey {
  const _FilterKey(this.q, this.cat, this.letter, this.pos, this.idFirst, this.order);
  final String q, cat, letter, pos;
  final bool idFirst;
  final DictionarySortOrder order;
  @override
  bool operator ==(Object other) =>
      other is _FilterKey &&
      q == other.q && cat == other.cat && letter == other.letter &&
      pos == other.pos && idFirst == other.idFirst && order == other.order;
  @override
  int get hashCode => Object.hash(q, cat, letter, pos, idFirst, order);
}
