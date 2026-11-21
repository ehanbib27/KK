class DictionaryEntry {
  const DictionaryEntry({
    required this.id,
    required this.word,
    required this.pronunciation,
    required this.partOfSpeech,
    required this.categoryId,
    required this.dialect,
    required this.meaning,
    required this.example,
    required this.translation,
    this.note = '',
  });

  final String id;
  final String word;
  final String pronunciation;
  final String partOfSpeech;
  final String categoryId;
  final String dialect;
  final String meaning;
  final String example;
  final String translation;
  final String note;

  factory DictionaryEntry.fromJson(Map<String, dynamic> json) {
    return DictionaryEntry(
      id: json['id'] as String? ?? '',
      word: json['kata'] as String? ?? '',
      pronunciation: json['pelafalan'] as String? ?? '',
      partOfSpeech: json['kelasKata'] as String? ?? '',
      categoryId: json['kategori'] as String? ?? '',
      dialect: json['dialek'] as String? ?? 'Kutai',
      meaning: json['arti'] as String? ?? '',
      example: json['contoh'] as String? ?? '',
      translation: json['terjemahan'] as String? ?? '',
      note: json['catatan'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kata': word,
        'pelafalan': pronunciation,
        'kelasKata': partOfSpeech,
        'kategori': categoryId,
        'dialek': dialect,
        'arti': meaning,
        'contoh': example,
        'terjemahan': translation,
        'catatan': note,
      };

  List<String> get partOfSpeechTags {
    if (partOfSpeech.trim().isEmpty) return const [];
    return partOfSpeech
        .split('/')
        .map((part) => part.trim().toLowerCase())
        .where((part) => part.isNotEmpty && part != 'tidak disebutkan')
        .toList(growable: false);
  }

  String formatForClipboard({String? categoryName}) {
    final buffer = StringBuffer(word);
    if (pronunciation.trim().isNotEmpty) {
      buffer.write(' (/${pronunciation.trim()}/)');
    }
    final meta = <String>[
      if (partOfSpeech.trim().isNotEmpty) partOfSpeech.trim(),
      if (categoryName != null && categoryName.trim().isNotEmpty) categoryName.trim(),
      if (dialect.trim().isNotEmpty) dialect.trim(),
    ];
    if (meta.isNotEmpty) {
      buffer.writeln();
      buffer.write(meta.join(' · '));
    }
    if (meaning.trim().isNotEmpty) {
      buffer.writeln();
      buffer.write('Arti: ${meaning.trim()}');
    }
    if (example.trim().isNotEmpty) {
      buffer.writeln();
      buffer.write('Contoh: "${example.trim()}"');
    }
    if (translation.trim().isNotEmpty) {
      buffer.writeln();
      buffer.write('Terjemahan: ${translation.trim()}');
    }
    if (note.trim().isNotEmpty) {
      buffer.writeln();
      buffer.write('Catatan: ${note.trim()}');
    }
    return buffer.toString();
  }

  bool matches(String query) {
    return matchesNormalized(query.trim().toLowerCase());
  }

  bool matchesNormalized(String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;
    final haystack = '$word\n$meaning\n$example\n$translation\n$dialect\n$partOfSpeech'.toLowerCase();
    if (haystack.contains(normalizedQuery)) return true;
    final tokens = normalizedQuery.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.length <= 1) return false;
    return tokens.every(haystack.contains);
  }
}
