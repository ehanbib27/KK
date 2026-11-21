import 'dart:convert';

class WordSuggestion {
  const WordSuggestion({
    required this.word,
    required this.meaning,
    required this.dialect,
    required this.createdAt,
  });

  final String word;
  final String meaning;
  final String dialect;
  final DateTime? createdAt;

  factory WordSuggestion.fromRawJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final rawTime = decoded['waktu']?.toString();
        return WordSuggestion(
          word: decoded['kata']?.toString().trim() ?? '',
          meaning: decoded['arti']?.toString().trim() ?? '',
          dialect: decoded['dialek']?.toString().trim() ?? '',
          createdAt: rawTime != null ? DateTime.tryParse(rawTime) : null,
        );
      }
    } catch (_) {
      // Fall back to treating raw string as plain text if legacy data is malformed.
    }
    return WordSuggestion(
      word: raw.trim(),
      meaning: '',
      dialect: '',
      createdAt: null,
    );
  }

  Map<String, dynamic> toJson() => {
        'kata': word,
        'arti': meaning,
        'dialek': dialect,
        if (createdAt != null) 'waktu': createdAt!.toIso8601String(),
      };

  String toJsonString() => jsonEncode(toJson());

  String formatForClipboard() {
    final parts = <String>[
      if (word.isNotEmpty) word,
      if (dialect.isNotEmpty) '($dialect)',
    ];
    final header = parts.join(' ');
    if (meaning.isEmpty) return header;
    return '$header: $meaning';
  }
}
