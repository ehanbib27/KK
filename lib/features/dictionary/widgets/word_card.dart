import 'package:flutter/material.dart';

import '../../../data/models/dictionary_entry.dart';
import '../../../state/kamus_state.dart';

class WordCard extends StatelessWidget {
  const WordCard({
    super.key,
    required this.entry,
    required this.state,
    required this.onOpen,
    this.showExample = true,
    this.indonesianFirst = false,
    this.highlightQuery = '',
  });

  final DictionaryEntry entry;
  final KamusState state;
  final VoidCallback onOpen;
  final bool showExample;
  final bool indonesianFirst;
  final String highlightQuery;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final word = entry.word;
    final dialect = entry.dialect.trim();
    final example = entry.example.trim();
    final translation = entry.translation.trim();
    final pronun = entry.pronunciation.trim();
    final pos = entry.partOfSpeech.trim();
    final hasPronun = pronun.isNotEmpty;
    final hasPos = pos.isNotEmpty;
    final hasExample = example.isNotEmpty;
    final category =
        state.categoryById(entry.categoryId)?.name ?? entry.categoryId;

    final subtitleText = hasPronun && hasPos
        ? '/$pronun/ · $pos'
        : hasPronun
            ? '/$pronun/'
            : pos;

    return RepaintBoundary(
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (category.isNotEmpty || dialect.isNotEmpty)
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (category.isNotEmpty)
                                  _Tag(label: category, filled: true),
                                if (dialect.isNotEmpty) _Tag(label: dialect),
                              ],
                            ),
                          const SizedBox(height: 9),
                          if (indonesianFirst) ...[
                            _HighlightedText(
                              text: entry.meaning,
                              query: highlightQuery,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            _HighlightedText(
                              text: 'Kutai: $word',
                              query: highlightQuery,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: colors.secondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ] else
                            _HighlightedText(
                              text: word,
                              query: highlightQuery,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          if (subtitleText.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitleText,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontStyle: FontStyle.italic,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Only rebuild bookmark icon on favorite changes.
                    ValueListenableBuilder<Set<String>>(
                      valueListenable: state.favoriteIdsNotifier,
                      builder: (context, favIds, _) {
                        final favorite = favIds.contains(entry.id);
                        return IconButton(
                          tooltip: favorite
                              ? 'Hapus $word dari favorit'
                              : 'Simpan $word ke favorit',
                          onPressed: () => state.toggleFavorite(entry.id),
                          icon: Icon(
                            favorite
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: favorite
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                if (!indonesianFirst) ...[
                  const SizedBox(height: 10),
                  _HighlightedText(
                    text: entry.meaning,
                    query: highlightQuery,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(height: 1.45),
                  ),
                ],
                if (showExample && hasExample) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border(
                        left: BorderSide(color: colors.secondary, width: 3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '“$example”',
                          style: const TextStyle(
                            fontStyle: FontStyle.italic,
                            height: 1.4,
                          ),
                        ),
                        if (translation.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            translation,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  height: 1.4,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Lihat makna',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: colors.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText({
    required this.text,
    required this.query,
    this.style,
  });

  final String text;
  final String query;
  final TextStyle? style;

  // --- Static caches: avoid rebuilding RegExp on every word card ---
  static final RegExp _ws = RegExp(r'\s+');
  static final Map<String, RegExp> _patternCache = {};
  static const int _maxCache = 32;

  static RegExp _getPattern(String q) {
    final tokens = q
        .split(_ws)
        .where((t) => t.length >= 2)
        .map(RegExp.escape)
        .toList();
    if (tokens.isEmpty) return RegExp(r'(?!)'); // never matches
    final key = tokens.join('|');
    final cached = _patternCache[key];
    if (cached != null) return cached;
    final re = RegExp(key, caseSensitive: false);
    if (_patternCache.length >= _maxCache) {
      _patternCache.remove(_patternCache.keys.first);
    }
    _patternCache[key] = re;
    return re;
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || text.isEmpty) {
      return Text(text, style: style);
    }

    final pattern = _getPattern(trimmed);
    final matches = pattern.allMatches(text);
    // Empty iterator check — first element attempt:
    final firstMatch = matches.isEmpty ? null : matches.first;
    if (firstMatch == null) {
      return Text(text, style: style);
    }

    final colors = Theme.of(context).colorScheme;
    final spans = <TextSpan>[];
    var cursor = 0;
    // Re-iterate (we already consumed iterator check via isEmpty; re-run)
    for (final m in pattern.allMatches(text)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(m.start, m.end),
          style: TextStyle(
            backgroundColor: colors.secondaryContainer,
            color: colors.onSecondaryContainer,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Text.rich(TextSpan(style: style, children: spans));
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.filled = false});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color:
            filled ? colors.secondaryContainer : colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: filled
                  ? colors.onSecondaryContainer
                  : colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
