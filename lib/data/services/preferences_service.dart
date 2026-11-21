import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  PreferencesService(this._prefs);

  final SharedPreferences _prefs;

  static const _keyDarkMode = 'dark_mode';
  static const _keyDisplayName = 'display_name';
  static const _keyProfileImageBase64 = 'profile_image_base64';
  static const _keyFavoriteIds = 'favorite_ids';
  static const _keyHistoryIds = 'history_ids';
  static const _keyRecentSearchIds = 'recent_search_ids';
  static const _keyWordSuggestions = 'word_suggestions';
  static const _keyCustomWordsParquet = 'custom_words_parquet_base64';
  static const _keyCustomWordsName = 'custom_words_parquet_name';
  static const _keyCustomCategoriesParquet = 'custom_categories_parquet_base64';
  static const _keyCustomCategoriesName = 'custom_categories_parquet_name';

  static Future<PreferencesService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  bool get isDarkMode => _prefs.getBool(_keyDarkMode) ?? false;
  Future<bool> setDarkMode(bool value) => _prefs.setBool(_keyDarkMode, value);

  String get displayName => _prefs.getString(_keyDisplayName) ?? 'Penutur Kutai';
  Future<bool> setDisplayName(String value) => _prefs.setString(_keyDisplayName, value);

  String? get profileImageBase64 => _prefs.getString(_keyProfileImageBase64);
  Future<bool> setProfileImageBase64(String value) =>
      _prefs.setString(_keyProfileImageBase64, value);
  Future<bool> removeProfileImageBase64() => _prefs.remove(_keyProfileImageBase64);

  List<String> get favoriteIds => _prefs.getStringList(_keyFavoriteIds) ?? <String>[];
  Future<bool> setFavoriteIds(List<String> ids) => _prefs.setStringList(_keyFavoriteIds, ids);

  List<String> get historyIds => _prefs.getStringList(_keyHistoryIds) ?? <String>[];
  Future<bool> setHistoryIds(List<String> ids) => _prefs.setStringList(_keyHistoryIds, ids);

  List<String> get recentSearchIds => _prefs.getStringList(_keyRecentSearchIds) ?? <String>[];
  Future<bool> setRecentSearchIds(List<String> ids) =>
      _prefs.setStringList(_keyRecentSearchIds, ids);

  List<String> get wordSuggestions => _prefs.getStringList(_keyWordSuggestions) ?? <String>[];
  Future<bool> setWordSuggestions(List<String> items) =>
      _prefs.setStringList(_keyWordSuggestions, items);

  Uint8List? get customWordsParquet {
    final raw = _prefs.getString(_keyCustomWordsParquet);
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  String? get customWordsName => _prefs.getString(_keyCustomWordsName);

  Future<void> setCustomWordsParquet(Uint8List bytes, {String? fileName}) async {
    final saved = await _prefs.setString(_keyCustomWordsParquet, base64Encode(bytes));
    if (!saved) {
      throw StateError('Penyimpanan lokal penuh untuk berkas kosakata.');
    }
    if (fileName != null && fileName.isNotEmpty) {
      await _prefs.setString(_keyCustomWordsName, fileName);
    }
  }

  Uint8List? get customCategoriesParquet {
    final raw = _prefs.getString(_keyCustomCategoriesParquet);
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  String? get customCategoriesName => _prefs.getString(_keyCustomCategoriesName);

  Future<void> setCustomCategoriesParquet(Uint8List bytes, {String? fileName}) async {
    final saved = await _prefs.setString(_keyCustomCategoriesParquet, base64Encode(bytes));
    if (!saved) {
      throw StateError('Penyimpanan lokal penuh untuk berkas kategori.');
    }
    if (fileName != null && fileName.isNotEmpty) {
      await _prefs.setString(_keyCustomCategoriesName, fileName);
    }
  }

  Future<void> clearCustomData() async {
    await _prefs.remove(_keyCustomWordsParquet);
    await _prefs.remove(_keyCustomWordsName);
    await _prefs.remove(_keyCustomCategoriesParquet);
    await _prefs.remove(_keyCustomCategoriesName);
  }
}
