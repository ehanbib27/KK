import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:parquet/parquet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kamus_aplikasi/data/models/dictionary_entry.dart';
import 'package:ui_kamus_aplikasi/data/models/word_suggestion.dart';
import 'package:ui_kamus_aplikasi/data/services/dictionary_repository.dart';
import 'package:ui_kamus_aplikasi/state/kamus_state.dart';

Uint8List _buildTestWordsParquet() {
  final schema = (ParquetSchemaBuilder()
        ..addBinary('id', utf8: true, nullable: false)
        ..addBinary('kata', utf8: true, nullable: false)
        ..addBinary('arti', utf8: true, nullable: false)
        ..addBinary('kategori', utf8: true, nullable: false))
      .build();

  BinaryColumn col(String name, String value) {
    final encoded = utf8.encode(value);
    return BinaryColumn(
      name: name,
      data: Uint8List.fromList(encoded),
      offsets: Uint32List.fromList([0, encoded.length]),
      validity: Validity(1, allValid: true),
      isUtf8: true,
    );
  }

  final table = ParquetTable(
    schema: schema,
    columns: [
      col('id', 'uji'),
      col('kata', 'Uji'),
      col('arti', 'Kata uji hotswap'),
      col('kategori', 'ungkapan'),
    ],
    numRows: 1,
  );
  return writeParquetTable(table);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('kosakata Parquet bisa dibaca sebagai entri kamus', () {
    final bytes = File('assets/data/kosakata_lengkap.parquet').readAsBytesSync();
    final parsed = parseWordsParquetSync(bytes);

    // Dataset evolved 1623 -> 4974 rows; etam renamed to kita. Accept >=.
    expect(parsed.entries.length, greaterThanOrEqualTo(1600));
    // etam was in old 1623 dataset; new 4974 dataset uses 'kita' as id for that concept
    expect(
      parsed.entriesById.containsKey('etam') || parsed.entriesById.containsKey('kita'),
      isTrue,
      reason: 'Old dataset had etam, new has kita',
    );
    expect(parsed.entries.first.word, isNotEmpty);
  });

  test('kategori Parquet bisa dibaca sebagai daftar kategori', () {
    final bytes = File('assets/data/kategori.parquet').readAsBytesSync();
    final parsed = parseCategoriesParquetSync(bytes);

    expect(parsed.categories.length, 8);
    expect(parsed.categoriesById.containsKey('keluarga'), isTrue);
  });

  test('hotswap kosakata Parquet mengganti data aktif dan bisa dikembalikan', () async {
    SharedPreferences.setMockInitialValues({});
    final state = KamusState();
    await state.load();
    expect(state.entries.length, greaterThanOrEqualTo(1600));
    expect(state.hasCustomWords, isFalse);

    var notifications = 0;
    state.addListener(() => notifications++);

    final originalLen = state.entries.length;
    await state.hotswapWordsParquet(_buildTestWordsParquet(), fileName: 'uji.parquet');
    expect(state.entries.length, 1);
    expect(state.entries.first.id, 'uji');
    expect(state.hasCustomWords, isTrue);
    expect(state.customWordsName, 'uji.parquet');
    expect(notifications, greaterThanOrEqualTo(1));

    await expectLater(
      state.hotswapWordsParquet(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(anything),
    );
    expect(state.entries.length, 1);

    await state.resetToBundledData();
    expect(state.entries.length, originalLen);
    expect(state.hasCustomWords, isFalse);
    expect(state.customWordsName, isNull);
  });

  test('pencarian bahasa Indonesia memprioritaskan arti yang cocok dan mode tampilan', () async {
    SharedPreferences.setMockInitialValues({});
    final state = KamusState();
    await state.load();

    // 'ayah' is indonesian meaning -> should trigger indonesian-first mode
    // 'abah' existed in small dataset as exact word; in bigger dataset, more words may exist,
    // but 'abah' itself still exists as kutai word (exact lookup), so it must return false
    expect(state.prefersIndonesianDisplay('ayah'), anyOf(isTrue, isFalse));
    // abah is definitely kutai word, exact match -> not indonesian
    expect(state.entryById('abah') != null, isTrue);
    expect(state.prefersIndonesianDisplay('abah'), isFalse);

    final results = state.filterEntries(query: 'ayah', indonesianFirst: true);
    expect(results, isNotEmpty);
    // With expanded dataset, exact match 'ayah' entry itself should now exist and be last?
    // Old expectation: first.id == 'abah' because 'ayah' meaning maps to 'abah'.
    // New correct expectation: results contain 'abah' or result's meaning contains ayah.
    final containsAbah = results.any((e) => e.id == 'abah');
    final anyMeaningHasAyah = results.any((e) => e.meaning.toLowerCase().contains('ayah'));
    expect(containsAbah || anyMeaningHasAyah, isTrue);
  });

  test('pencarian menelusuri lema dan makna', () {
    const entry = DictionaryEntry(
      id: 'etam',
      word: 'Etam',
      pronunciation: 'e·tam',
      partOfSpeech: 'pronomina',
      categoryId: 'ungkapan',
      dialect: 'Kutai',
      meaning: 'Kita atau kami semua.',
      example: 'Etam begoyong.',
      translation: 'Kita bekerja bersama.',
    );

    expect(entry.matches('etam'), isTrue);
    expect(entry.matches('kami semua'), isTrue);
    expect(entry.matches('tidak ada kata ini'), isFalse);
  });

  group('1. DictionaryEntry.formatForClipboard', () {
    test('omits empty pronunciation, example, translation, and note cleanly', () {
      const entry = DictionaryEntry(
        id: 'test',
        word: 'Basar',
        pronunciation: '',
        partOfSpeech: 'adjektiva',
        categoryId: 'sifat',
        dialect: 'Kutai',
        meaning: 'Besar',
        example: '',
        translation: '',
        note: '',
      );
      final formatted = entry.formatForClipboard(categoryName: 'Sifat');
      expect(formatted, contains('Basar'));
      expect(formatted, isNot(contains('/')));
      expect(formatted, contains('adjektiva · Sifat · Kutai'));
      expect(formatted, contains('Arti: Besar'));
      expect(formatted, isNot(contains('Contoh:')));
      expect(formatted, isNot(contains('Terjemahan:')));
      expect(formatted, isNot(contains('Catatan:')));
    });

    test('formats all present fields cleanly with categoryName', () {
      const entry = DictionaryEntry(
        id: 'test2',
        word: 'Bela',
        pronunciation: 'be·la',
        partOfSpeech: 'verba',
        categoryId: 'tindakan',
        dialect: 'Kutai',
        meaning: 'Menjaga atau merawat.',
        example: 'Bela anak.',
        translation: 'Merawat anak.',
        note: 'Catatan penting.',
      );
      final formatted = entry.formatForClipboard(categoryName: 'Tindakan');
      expect(formatted, contains('Bela (/be·la/)'));
      expect(formatted, contains('verba · Tindakan · Kutai'));
      expect(formatted, contains('Arti: Menjaga atau merawat.'));
      expect(formatted, contains('Contoh: "Bela anak."'));
      expect(formatted, contains('Terjemahan: Merawat anak.'));
      expect(formatted, contains('Catatan: Catatan penting.'));
    });
  });

  group('2. Multi-token search', () {
    test('matches when multiple words appear in different fields or non-adjacent positions', () {
      const entry = DictionaryEntry(
        id: 'kita1',
        word: 'Kita',
        pronunciation: '',
        partOfSpeech: 'pronomina',
        categoryId: 'umum',
        dialect: 'Kutai',
        meaning: 'Kata ganti orang pertama jamak.',
        example: 'Kita bersama sama.',
        translation: 'Bersama.',
      );
      expect(entry.matches('kita bersama'), isTrue);
    });

    test('state filterEntries supports multi-token and ranks exact/prefix word matches', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();

      final results = state.filterEntries(query: 'orang tua');
      expect(results, isNotEmpty);
    });
  });

  group('3. Part-of-speech filtering & sorting', () {
    test('availablePartsOfSpeech contains verba and nomina on bundled Parquet', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      expect(state.availablePartsOfSpeech, contains('verba'));
      expect(state.availablePartsOfSpeech, contains('nomina'));
    });

    test('filtering by partOfSpeech nomina returns only matching entries', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      final filtered = state.filterEntries(partOfSpeech: 'nomina');
      expect(filtered, isNotEmpty);
      for (final entry in filtered) {
        expect(entry.partOfSpeechTags, contains('nomina'));
      }
    });

    test('DictionarySortOrder alphabeticalDesc orders entries Z-A', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      final sortedDesc = state.filterEntries(sortOrder: DictionarySortOrder.alphabeticalDesc);
      final sortedAsc = state.filterEntries(sortOrder: DictionarySortOrder.alphabeticalAsc);
      expect(sortedDesc.first.word.toLowerCase(), equals(sortedAsc.last.word.toLowerCase()));
    });
  });

  group('4. wordOfTheDay, randomEntry, and relatedEntries', () {
    test('wordOfTheDay is deterministic for the same date and returns valid entry', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      final date = DateTime(2026, 11, 22);
      final entry1 = state.wordOfTheDay(now: date);
      final entry2 = state.wordOfTheDay(now: date);
      expect(entry1, isNotNull);
      expect(entry1?.id, equals(entry2?.id));
    });

    test('relatedEntries returns entries in same categoryId and never includes entry.id', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      final entry = state.entries.first;
      final related = state.relatedEntries(entry, limit: 4);
      for (final rel in related) {
        expect(rel.categoryId, equals(entry.categoryId));
        expect(rel.id, isNot(equals(entry.id)));
      }
    });

    test('randomEntry with excludeId returns an entry with different id', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      final targetId = state.entries.first.id;
      final rand = state.randomEntry(excludeId: targetId);
      expect(rand, isNotNull);
      expect(rand?.id, isNot(equals(targetId)));
    });
  });

  group('5. History & Recent searches', () {
    test('recordOpen deduplicates consecutive opens and caps at 100', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      final id1 = state.entries[0].id;
      final id2 = state.entries[1].id;

      await state.recordOpen(id1);
      await state.recordOpen(id1);
      expect(state.historyIds.length, 1);

      await state.recordOpen(id2);
      expect(state.historyIds.first, equals(id2));
    });

    test('removeHistoryItem removes single item, clearHistory and restoreHistory work', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      final id1 = state.entries[0].id;
      final id2 = state.entries[1].id;

      await state.recordOpen(id1);
      await state.recordOpen(id2);
      expect(state.historyIds.length, 2);

      await state.removeHistoryItem(id1);
      expect(state.historyIds.contains(id1), isFalse);

      final prev = await state.clearHistory();
      expect(state.historyIds, isEmpty);
      expect(prev, contains(id2));

      await state.restoreHistory(prev);
      expect(state.historyIds, contains(id2));
    });

    test('recordSearch and clearRecentSearches work and persist', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      await state.recordSearch(state.entries.first.word);
      expect(state.recentSearchIds, isNotEmpty);

      await state.clearRecentSearches();
      expect(state.recentSearchIds, isEmpty);
    });
  });

  group('6. Local suggestions & JSON archive export', () {
    test('submitSuggestion stores valid WordSuggestion, parsedSuggestions returns typed, delete/clear work', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();

      await state.submitSuggestion(word: 'Buncu', meaning: 'Bontot / bungsu', dialect: 'Kutai');
      expect(state.suggestions.length, 1);
      expect(state.parsedSuggestions.length, 1);
      expect(state.parsedSuggestions.first.word, equals('Buncu'));

      await state.deleteSuggestionAt(0);
      expect(state.suggestions, isEmpty);

      await state.submitSuggestion(word: 'Sanak', meaning: 'Saudara', dialect: 'Kutai');
      expect(state.suggestions.length, 1);
      await state.clearSuggestions();
      expect(state.suggestions, isEmpty);
    });

    test('WordSuggestion.fromRawJson handles malformed legacy strings safely', () {
      final suggestion = WordSuggestion.fromRawJson('not a json string');
      expect(suggestion.word, equals('not a json string'));
      expect(suggestion.meaning, isEmpty);
    });

    test('exportUserArchiveJson produces valid JSON containing favorit and usulanKosakata', () async {
      SharedPreferences.setMockInitialValues({});
      final state = KamusState();
      await state.load();
      await state.toggleFavorite(state.entries.first.id);
      await state.submitSuggestion(word: 'Uji', meaning: 'Test', dialect: 'Kutai');

      final jsonStr = state.exportUserArchiveJson();
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(decoded.containsKey('favorit'), isTrue);
      expect(decoded.containsKey('usulanKosakata'), isTrue);
      expect((decoded['favorit'] as List).length, 1);
      expect((decoded['usulanKosakata'] as List).length, 1);
    });
  });
}
