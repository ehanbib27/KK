import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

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

Uint8List _encodeProfileImageBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('File gambar tidak valid.');
  }
  final resized = img.copyResize(
    decoded,
    width: decoded.width >= decoded.height ? 512 : null,
    height: decoded.height > decoded.width ? 512 : null,
    interpolation: img.Interpolation.average,
  );
  return Uint8List.fromList(img.encodeJpg(resized, quality: 78));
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
  String? _cachedPrefersQuery;
  bool _cachedPrefersResult = false;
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
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      indexMap[entry.id] = i;
      if (entry.example.trim().isNotEmpty) {
        withExamples.add(entry);
      }
      byCategory.putIfAbsent(entry.categoryId, () => <DictionaryEntry>[]).add(entry);
    }
    _indexById = indexMap;
    _entriesWithExamples = withExamples;
    _entriesByCategory = byCategory;
    _cachedPrefersQuery = null;
    _dataVersion++;
  }

  void _applyCategories(ParsedCategoriesData data) {
    categories = data.categories;
    _categoriesById = data.categoriesById;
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
      historyIds = _prefs!.historyIds;
      recentSearchIds = _prefs!.recentSearchIds;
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

  DictionaryEntry? wordOfTheDay({DateTime? now}) {
    final pool = _entriesWithExamples.isNotEmpty ? _entriesWithExamples : entries;
    if (pool.isEmpty) return null;
    final date = now ?? DateTime.now();
    final daySeed = date.year * 10000 + date.month * 100 + date.day;
    final index = ((daySeed * 2654435761) & 0x7fffffff) % pool.length;
    return pool[index];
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
    return List.unmodifiable(_entriesByCategory[categoryId] ?? const []);
  }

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

    final tokens = hasQuery
        ? normalizedQuery
            .split(RegExp(r'\s+'))
            .where((token) => token.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    final matchedIndices = <int>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      if (hasCategory && entry.categoryId != categoryId) continue;
      if (hasLetter && _firstLetters[i] != letter) continue;
      if (hasPos && !_entryPartsOfSpeech[i].contains(normalizedPos)) continue;
      if (hasQuery) {
        final haystack = _searchHaystacks[i];
        if (!haystack.contains(normalizedQuery)) {
          if (tokens.length <= 1 || !tokens.every(haystack.contains)) {
            continue;
          }
        }
      }
      matchedIndices.add(i);
    }

    if (matchedIndices.length > 1) {
      if (sortOrder == DictionarySortOrder.alphabeticalDesc) {
        matchedIndices.sort((a, b) => _wordsLower[b].compareTo(_wordsLower[a]));
      } else if (sortOrder == DictionarySortOrder.alphabeticalAsc) {
        matchedIndices.sort((a, b) => _wordsLower[a].compareTo(_wordsLower[b]));
      } else if (hasQuery) {
        final scores = <int, int>{};
        int scoreAt(int idx) {
          return scores.putIfAbsent(idx, () {
            final word = _wordsLower[idx];
            final meaning = _meaningsLower[idx];
            final translation = _translationsLower[idx];
            if (indonesianFirst) {
              final parts = _meaningPartsLower[idx];
              if (parts.any((part) => part == normalizedQuery)) return 0;
              if (parts.any((part) => part.startsWith(normalizedQuery))) return 1;
              if (meaning.contains(normalizedQuery)) return 2;
              if (translation.contains(normalizedQuery)) return 3;
              if (word.contains(normalizedQuery)) return 4;
              return 5;
            } else {
              if (word == normalizedQuery) return 0;
              if (word.startsWith(normalizedQuery)) return 1;
              if (word.contains(normalizedQuery)) return 2;
              if (meaning.contains(normalizedQuery)) return 3;
              if (translation.contains(normalizedQuery)) return 4;
              return 5;
            }
          });
        }

        matchedIndices.sort((a, b) {
          final diff = scoreAt(a).compareTo(scoreAt(b));
          if (diff != 0) return diff;
          return _wordsLower[a].compareTo(_wordsLower[b]);
        });
      }
    }

    return [for (final idx in matchedIndices) entries[idx]];
  }

  bool prefersIndonesianDisplay(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    if (_cachedPrefersQuery == normalized) return _cachedPrefersResult;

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
    _cachedPrefersQuery = normalized;
    _cachedPrefersResult = result;
    return result;
  }

  List<DictionaryEntry> get favorites =>
      entries.where((entry) => favoriteIds.contains(entry.id)).toList();

  List<DictionaryEntry> get history => historyIds
      .map(entryById)
      .whereType<DictionaryEntry>()
      .toList();

  List<DictionaryEntry> get recentSearches => recentSearchIds
      .map(entryById)
      .whereType<DictionaryEntry>()
      .toList();

  List<WordSuggestion> get parsedSuggestions =>
      suggestions.map(WordSuggestion.fromRawJson).toList(growable: false);

  Future<bool> toggleFavorite(String id) async {
    final added = favoriteIds.add(id);
    if (!added) favoriteIds.remove(id);
    await _prefs?.setFavoriteIds(favoriteIds.toList());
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
    // Resize and compress off the UI thread so frames stay responsive.
    final encoded = await compute(_encodeProfileImageBytes, bytes);
    final nextBase64 = base64Encode(encoded);
    final saved = await _prefs?.setProfileImageBase64(nextBase64);
    if (saved == false) {
      throw StateError(
        'Penyimpanan foto penuh. Coba gunakan foto yang lebih kecil.',
      );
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
    await _prefs?.setHistoryIds(historyIds);
    notifyListeners();
  }

  Future<void> removeHistoryItem(String id) async {
    if (!historyIds.remove(id)) return;
    await _prefs?.setHistoryIds(historyIds);
    notifyListeners();
  }

  Future<void> recordSearch(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return;
    DictionaryEntry? exactMatch;
    for (var i = 0; i < _wordsLower.length; i++) {
      if (_wordsLower[i] == normalized) {
        exactMatch = entries[i];
        break;
      }
    }
    final match = exactMatch ??
        filterEntries(query: normalized, indonesianFirst: true).firstOrNull;
    if (match == null) return;
    final id = match.id;
    recentSearchIds.remove(id);
    recentSearchIds.insert(0, id);
    if (recentSearchIds.length > 10) {
      recentSearchIds = recentSearchIds.take(10).toList();
    }
    await _prefs?.setRecentSearchIds(recentSearchIds);
    notifyListeners();
  }

  Future<void> clearRecentSearches() async {
    if (recentSearchIds.isEmpty) return;
    recentSearchIds.clear();
    await _prefs?.setRecentSearchIds(recentSearchIds);
    notifyListeners();
  }

  Future<List<String>> clearHistory() async {
    final previous = List<String>.from(historyIds);
    historyIds.clear();
    await _prefs?.setHistoryIds(historyIds);
    notifyListeners();
    return previous;
  }

  Future<void> restoreHistory(List<String> ids) async {
    historyIds = List<String>.from(ids);
    await _prefs?.setHistoryIds(historyIds);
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
    await _prefs?.setWordSuggestions(suggestions);
    notifyListeners();
  }

  Future<void> deleteSuggestionAt(int index) async {
    if (index < 0 || index >= suggestions.length) return;
    suggestions.removeAt(index);
    await _prefs?.setWordSuggestions(suggestions);
    notifyListeners();
  }

  Future<void> clearSuggestions() async {
    if (suggestions.isEmpty) return;
    suggestions.clear();
    await _prefs?.setWordSuggestions(suggestions);
    notifyListeners();
  }

  String exportUserArchiveJson() {
    final payload = {
      'aplikasi': 'Kamus Kutai',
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
    super.dispose();
  }
}
