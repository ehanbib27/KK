import 'package:flutter/material.dart';

import '../../core/utils/category_icon.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/dictionary_entry.dart';
import '../../state/kamus_state.dart';
import '../dictionary/detail_screen.dart';
import '../dictionary/widgets/word_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.state,
    required this.onSearch,
    required this.onOpenDictionary,
    required this.onOpenCategories,
    required this.onOpenCategory,
  });

  final KamusState state;
  final ValueChanged<String> onSearch;
  final VoidCallback onOpenDictionary;
  final VoidCallback onOpenCategories;
  final ValueChanged<String> onOpenCategory;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  DictionaryEntry? _spotlightOverride;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openWord(DictionaryEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(
          state: widget.state,
          entry: entry,
          onOpenCategory: widget.onOpenCategory,
        ),
      ),
    );
  }

  void _submitSearch(String value) {
    FocusScope.of(context).unfocus();
    widget.onSearch(value);
  }

  void _shuffleSpotlight(DictionaryEntry? current) {
    final next = widget.state.randomEntry(excludeId: current?.id);
    if (next == null) return;
    setState(() => _spotlightOverride = next);
  }

  // Cache featured computation: same excludeId + same dataVersion = same result.
  List<DictionaryEntry> _featCache = const [];
  String? _featExclude;
  int _featVersion = -1;

  List<DictionaryEntry> _resolveFeatured(KamusState state, String? excludeId) {
    if (_featExclude == excludeId && _featVersion == state.dataVersion && _featCache.isNotEmpty) {
      return _featCache;
    }
    final curated = <DictionaryEntry?>[
      state.entryById('awang'),
      state.entryById('kula'),
      state.entryById('hanyut'),
    ].whereType<DictionaryEntry>().where((e) => e.id != excludeId).toList();
    List<DictionaryEntry> result;
    if (curated.isNotEmpty) {
      result = curated;
    } else {
      result = state.entries.where((e) => e.id != excludeId).take(3).toList(growable: false);
    }
    _featCache = result;
    _featExclude = excludeId;
    _featVersion = state.dataVersion;
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final wideLayout = width >= AppBreakpoints.tablet;

    return ValueListenableBuilder<List<String>>(
      valueListenable: state.recentSearchIdsNotifier,
      builder: (context, _, _) {
        return ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final dailyWord = _spotlightOverride != null && state.entryById(_spotlightOverride!.id) != null
                ? state.entryById(_spotlightOverride!.id)
                : state.wordOfTheDay();
            final featured = _resolveFeatured(state, dailyWord?.id);
            final recent = state.recentSearches;

        return ResponsiveContent(
          maxWidth: 920,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              wideLayout ? 24 : 18,
              16,
              wideLayout ? 24 : 18,
              28,
            ),
            children: [
              Container(
                padding: EdgeInsets.all(wideLayout ? 28 : 20),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Kenali Bahasa,\nKenali Budaya',
                        style: Theme.of(context)
                            .textTheme
                            .headlineLarge
                            ?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                              height: 1.08,
                            ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Temukan makna kata, ungkapan, dan cerita dari bahasa Kutai di tepian Sungai Mahakam.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.5,
                          ),
                    ),
                    const SizedBox(height: 18),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchController,
                      builder: (context, value, _) {
                        return TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: _submitSearch,
                          decoration: InputDecoration(
                            labelText: 'Cari kosakata Kutai atau arti Indonesia',
                            hintText: 'Misalnya: abah, etam, atau sungai...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (value.text.isNotEmpty)
                                  IconButton(
                                    tooltip: 'Bersihkan kotak pencarian',
                                    onPressed: _searchController.clear,
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                                IconButton(
                                  tooltip: 'Cari di kamus',
                                  onPressed: () =>
                                      _submitSearch(_searchController.text),
                                  icon: const Icon(Icons.arrow_forward_rounded),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SectionHeading(
                'Terakhir dicari',
                action: recent.isNotEmpty ? 'Hapus' : 'Buka kamus',
                onAction: recent.isNotEmpty
                    ? () => state.clearRecentSearches()
                    : widget.onOpenDictionary,
              ),
              if (recent.isEmpty)
                Text(
                  'Kata yang kamu cari akan muncul di sini.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < recent.length; i++) ...[
                        ActionChip(
                          avatar: const Icon(Icons.history_rounded, size: 16),
                          label: Text(recent[i].word),
                          onPressed: () => _openWord(recent[i]),
                        ),
                        if (i < recent.length - 1) const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              if (dailyWord != null) ...[
                const SizedBox(height: 22),
                SectionHeading(
                  _spotlightOverride == null ? 'Kata hari ini' : 'Kata pilihan',
                  action: 'Kata acak',
                  onAction: () => _shuffleSpotlight(dailyWord),
                ),
                _SpotlightWordCard(
                  entry: dailyWord,
                  state: state,
                  onOpen: () => _openWord(dailyWord),
                ),
              ],
              const SizedBox(height: 22),
              SectionHeading(
                'Jelajahi kategori',
                action: 'Lihat semua',
                onAction: widget.onOpenCategories,
              ),
              if (state.categories.isEmpty)
                Text(
                  'Belum ada kategori termuat.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                )
              else if (wideLayout)
                _ResponsiveCategoryWrap(
                  state: state,
                  onOpenCategory: widget.onOpenCategory,
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < state.categories.length; i++) ...[
                          SizedBox(
                            width: 168,
                            child: _HomeCategoryTile(
                              name: state.categories[i].name,
                              iconName: state.categories[i].iconName,
                              count: state
                                  .countForCategory(state.categories[i].id),
                              onTap: () => widget
                                  .onOpenCategory(state.categories[i].id),
                            ),
                          ),
                          if (i < state.categories.length - 1)
                            const SizedBox(width: 10),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              SectionHeading(
                'Kata punya cerita',
                action: 'Lihat semua',
                onAction: widget.onOpenDictionary,
              ),
              if (featured.isEmpty)
                const EmptyState(
                  title: 'Belum ada kosakata',
                  message:
                      'Muat berkas Parquet kosakata melalui menu Profil untuk mulai mengisi kamus.',
                )
              else
                ...featured.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: WordCard(
                      entry: entry,
                      state: state,
                      onOpen: () => _openWord(entry),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Narasi Mahakam',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colors.onPrimary.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Bahasa Menyimpan Cerita',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Bahasa Kutai bukan sekadar jembatan percakapan. Setiap kata menyimpan cerita, ingatan, dan kearifan yang layak dirawat bersama.',
                      style: TextStyle(
                        color: colors.onPrimary.withValues(alpha: 0.92),
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
            );
          },
        );
      },
    );
  }
}

class _SpotlightWordCard extends StatelessWidget {
  const _SpotlightWordCard({
    required this.entry,
    required this.state,
    required this.onOpen,
  });

  final DictionaryEntry entry;
  final KamusState state;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final category =
        state.categoryById(entry.categoryId)?.name ?? entry.categoryId;
    final isFavorite = state.favoriteIds.contains(entry.id);

    return Card(
      margin: EdgeInsets.zero,
      color: colors.surfaceContainerLow,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(18),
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
                        if (category.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.secondaryContainer,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              category,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: colors.onSecondaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          entry.word,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        if (entry.pronunciation.trim().isNotEmpty ||
                            entry.partOfSpeech.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (entry.pronunciation.trim().isNotEmpty)
                                '/${entry.pronunciation.trim()}/',
                              if (entry.partOfSpeech.trim().isNotEmpty)
                                entry.partOfSpeech.trim(),
                            ].join(' · '),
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
                  IconButton(
                    tooltip: isFavorite
                        ? 'Hapus ${entry.word} dari favorit'
                        : 'Simpan ${entry.word} ke favorit',
                    onPressed: () => state.toggleFavorite(entry.id),
                    icon: Icon(
                      isFavorite
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color:
                          isFavorite ? colors.primary : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                entry.meaning,
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(height: 1.5),
              ),
              if (entry.example.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border(
                      left: BorderSide(color: colors.secondary, width: 3),
                    ),
                  ),
                  child: Text(
                    '“${entry.example}”',
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeCategoryTile extends StatelessWidget {
  const _HomeCategoryTile({
    required this.name,
    required this.iconName,
    required this.count,
    required this.onTap,
  });

  final String name;
  final String iconName;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(categoryIcon(iconName), color: colors.primary, size: 24),
              const SizedBox(height: 12),
              Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '$count kosakata',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResponsiveCategoryWrap extends StatelessWidget {
  const _ResponsiveCategoryWrap({
    required this.state,
    required this.onOpenCategory,
  });

  final KamusState state;
  final ValueChanged<String> onOpenCategory;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 4 : 2;
        const spacing = 10.0;
        final rows = <Widget>[];
        for (var i = 0; i < state.categories.length; i += columns) {
          final slice = state.categories.skip(i).take(columns).toList();
          rows.add(
            Padding(
              padding: EdgeInsets.only(
                bottom: i + columns < state.categories.length ? spacing : 0,
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < columns; j++) ...[
                      Expanded(
                        child: j < slice.length
                            ? _HomeCategoryTile(
                                name: slice[j].name,
                                iconName: slice[j].iconName,
                                count: state.countForCategory(slice[j].id),
                                onTap: () => onOpenCategory(slice[j].id),
                              )
                            : const SizedBox.shrink(),
                      ),
                      if (j < columns - 1) const SizedBox(width: spacing),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }
}
