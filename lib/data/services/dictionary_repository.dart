import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:parquet/parquet.dart';

import '../models/category_item.dart';
import '../models/dictionary_entry.dart';

class ParsedWordsData {
  const ParsedWordsData({
    required this.entries,
    required this.entriesById,
    required this.categoryCounts,
    required this.availableLetters,
    required this.availablePartsOfSpeech,
    required this.searchHaystacks,
    required this.firstLetters,
    required this.wordsLower,
    required this.meaningsLower,
    required this.translationsLower,
    required this.meaningPartsLower,
    required this.entryPartsOfSpeech,
  });

  final List<DictionaryEntry> entries;
  final Map<String, DictionaryEntry> entriesById;
  final Map<String, int> categoryCounts;
  final List<String> availableLetters;
  final List<String> availablePartsOfSpeech;
  final List<String> searchHaystacks;
  final List<String> firstLetters;
  final List<String> wordsLower;
  final List<String> meaningsLower;
  final List<String> translationsLower;
  final List<List<String>> meaningPartsLower;
  final List<Set<String>> entryPartsOfSpeech;
}

class ParsedCategoriesData {
  const ParsedCategoriesData({
    required this.categories,
    required this.categoriesById,
  });

  final List<CategoryItem> categories;
  final Map<String, CategoryItem> categoriesById;
}

class ParsedDictionaryData {
  const ParsedDictionaryData({
    required this.words,
    required this.categories,
  });

  final ParsedWordsData words;
  final ParsedCategoriesData categories;
}

String _cellAsString(ParquetColumn? column, int index) {
  if (column == null || column.isNull(index)) return '';
  if (column is BinaryColumn) {
    return column.getString(index);
  }
  return column.value(index)?.toString() ?? '';
}

ParquetColumn? _optionalColumn(ParquetTable table, String name) {
  return table.hasColumn(name) ? table.column(name) : null;
}

ParquetColumn _requireColumn(ParquetTable table, String name) {
  if (!table.hasColumn(name)) {
    throw FormatException('Kolom "$name" tidak ditemukan pada berkas Parquet.');
  }
  return table[name];
}

ParsedWordsData parseWordsParquetSync(Uint8List bytes) {
  final table = ParquetReader.fromBytes(bytes).readTableSync();
  if (table.numRows == 0) {
    throw const FormatException('Berkas Parquet kosakata kosong.');
  }

  final idCol = _requireColumn(table, 'id');
  final wordCol = _requireColumn(table, 'kata');
  final meaningCol = _requireColumn(table, 'arti');
  final pronunciationCol = _optionalColumn(table, 'pelafalan');
  final posCol = _optionalColumn(table, 'kelasKata');
  final categoryCol = _optionalColumn(table, 'kategori');
  final dialectCol = _optionalColumn(table, 'dialek');
  final exampleCol = _optionalColumn(table, 'contoh');
  final translationCol = _optionalColumn(table, 'terjemahan');
  final noteCol = _optionalColumn(table, 'catatan');

  final entries = <DictionaryEntry>[];
  for (var i = 0; i < table.numRows; i++) {
    final dialect = _cellAsString(dialectCol, i);
    entries.add(
      DictionaryEntry(
        id: _cellAsString(idCol, i),
        word: _cellAsString(wordCol, i),
        pronunciation: _cellAsString(pronunciationCol, i),
        partOfSpeech: _cellAsString(posCol, i),
        categoryId: _cellAsString(categoryCol, i),
        dialect: dialect.isEmpty ? 'Kutai' : dialect,
        meaning: _cellAsString(meaningCol, i),
        example: _cellAsString(exampleCol, i),
        translation: _cellAsString(translationCol, i),
        note: _cellAsString(noteCol, i),
      ),
    );
  }
  entries.sort((a, b) => a.word.toLowerCase().compareTo(b.word.toLowerCase()));

  final entriesById = <String, DictionaryEntry>{};
  final categoryCounts = <String, int>{};
  final posCounts = <String, int>{};
  final letterSet = <String>{};
  final searchHaystacks = List<String>.filled(entries.length, '');
  final firstLetters = List<String>.filled(entries.length, '');
  final wordsLower = List<String>.filled(entries.length, '');
  final meaningsLower = List<String>.filled(entries.length, '');
  final translationsLower = List<String>.filled(entries.length, '');
  final meaningPartsLower = List<List<String>>.filled(entries.length, const []);
  final entryPartsOfSpeech = List<Set<String>>.filled(entries.length, const {});

  for (var i = 0; i < entries.length; i++) {
    final entry = entries[i];
    entriesById[entry.id] = entry;
    categoryCounts[entry.categoryId] = (categoryCounts[entry.categoryId] ?? 0) + 1;
    final letter = entry.word.isEmpty ? '' : entry.word[0].toUpperCase();
    if (letter.isNotEmpty) letterSet.add(letter);
    firstLetters[i] = letter;

    final wLower = entry.word.toLowerCase();
    final mLower = entry.meaning.toLowerCase();
    final tLower = entry.translation.toLowerCase();
    wordsLower[i] = wLower;
    meaningsLower[i] = mLower;
    translationsLower[i] = tLower;
    meaningPartsLower[i] = mLower
        .split(';')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);

    final tags = entry.partOfSpeechTags.toSet();
    entryPartsOfSpeech[i] = tags;
    for (final tag in tags) {
      posCounts[tag] = (posCounts[tag] ?? 0) + 1;
    }

    searchHaystacks[i] =
        '$wLower\n$mLower\n${entry.example.toLowerCase()}\n$tLower\n${entry.dialect.toLowerCase()}\n${entry.partOfSpeech.toLowerCase()}';
  }

  final availableLetters = letterSet.toList()..sort();
  final availablePartsOfSpeech = posCounts.entries
      .where((e) => e.value >= 3)
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return ParsedWordsData(
    entries: entries,
    entriesById: entriesById,
    categoryCounts: categoryCounts,
    availableLetters: availableLetters,
    availablePartsOfSpeech: availablePartsOfSpeech.map((e) => e.key).toList(growable: false),
    searchHaystacks: searchHaystacks,
    firstLetters: firstLetters,
    wordsLower: wordsLower,
    meaningsLower: meaningsLower,
    translationsLower: translationsLower,
    meaningPartsLower: meaningPartsLower,
    entryPartsOfSpeech: entryPartsOfSpeech,
  );
}

ParsedCategoriesData parseCategoriesParquetSync(Uint8List bytes) {
  final table = ParquetReader.fromBytes(bytes).readTableSync();
  if (table.numRows == 0) {
    throw const FormatException('Berkas Parquet kategori kosong.');
  }

  final idCol = _requireColumn(table, 'id');
  final nameCol = _requireColumn(table, 'nama');
  final descCol = _optionalColumn(table, 'deskripsi');
  final iconCol = _optionalColumn(table, 'ikon');

  final categories = <CategoryItem>[];
  for (var i = 0; i < table.numRows; i++) {
    final icon = _cellAsString(iconCol, i);
    categories.add(
      CategoryItem(
        id: _cellAsString(idCol, i),
        name: _cellAsString(nameCol, i),
        description: _cellAsString(descCol, i),
        iconName: icon.isEmpty ? 'menu_book' : icon,
      ),
    );
  }

  final categoriesById = <String, CategoryItem>{
    for (final category in categories) category.id: category,
  };

  return ParsedCategoriesData(
    categories: categories,
    categoriesById: categoriesById,
  );
}

ParsedDictionaryData _parseBundle((Uint8List, Uint8List) raw) {
  return ParsedDictionaryData(
    words: parseWordsParquetSync(raw.$1),
    categories: parseCategoriesParquetSync(raw.$2),
  );
}

class DictionaryRepository {
  const DictionaryRepository();

  static const bundledWordsAsset = 'assets/data/kosakata_lengkap.parquet';
  static const bundledCategoriesAsset = 'assets/data/kategori.parquet';

  Future<Uint8List> _loadAssetBytes(String path) async {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<ParsedDictionaryData> load({
    Uint8List? customWordsBytes,
    Uint8List? customCategoriesBytes,
  }) async {
    final wordsBytes = customWordsBytes ?? await _loadAssetBytes(bundledWordsAsset);
    final categoriesBytes =
        customCategoriesBytes ?? await _loadAssetBytes(bundledCategoriesAsset);
    return compute(_parseBundle, (wordsBytes, categoriesBytes));
  }

  Future<ParsedWordsData> parseWords(Uint8List bytes) {
    return compute(parseWordsParquetSync, bytes);
  }

  Future<ParsedCategoriesData> parseCategories(Uint8List bytes) {
    return compute(parseCategoriesParquetSync, bytes);
  }
}
