import 'package:flutter/material.dart';

import '../../core/widgets/common_widgets.dart';
import '../../data/models/dictionary_entry.dart';
import '../../state/kamus_state.dart';
import '../dictionary/detail_screen.dart';
import '../dictionary/widgets/word_card.dart';
import '../study/study_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.state,
    this.onOpenCategory,
  });

  final KamusState state;
  final ValueChanged<String>? onOpenCategory;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  String _view = 'favorit';
  final TextEditingController _filterController = TextEditingController();
  String _filterQuery = '';

  // Memoize filtered items
  List<DictionaryEntry> _lastAll = const [];
  String _lastQ = '';
  List<DictionaryEntry> _lastFiltered = const [];

  @override
  void initState() {
    super.initState();
    _filterController.addListener(() {
      final q = _filterController.text;
      if (q == _filterQuery) return;
      setState(() => _filterQuery = q);
    });
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  void _openEntry(DictionaryEntry entry) {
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

  Future<void> _clearHistoryWithUndo() async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Hapus riwayat penjelajahan?',
      message: 'Semua catatan riwayat kata yang pernah dibuka akan dihapus.',
      confirmLabel: 'Hapus',
    );
    if (!confirmed || !mounted) return;

    final previous = await widget.state.clearHistory();
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Riwayat dihapus'),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () => widget.state.restoreHistory(previous),
          ),
        ),
      );
  }

  List<DictionaryEntry> _filtered(List<DictionaryEntry> all) {
    final q = _filterQuery.trim().toLowerCase();
    if (q.isEmpty) return all;
    if (identical(all, _lastAll) && q == _lastQ && _lastFiltered.isNotEmpty) {
      return _lastFiltered;
    }
    final res = all.where((e) {
      return e.word.toLowerCase().contains(q) ||
          e.meaning.toLowerCase().contains(q);
    }).toList();
    _lastAll = all;
    _lastQ = q;
    _lastFiltered = res;
    return res;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;

    // Granular: favorite view only needs favorites, history view only history
    if (_view == 'favorit') {
      return ValueListenableBuilder<Set<String>>(
        valueListenable: state.favoriteIdsNotifier,
        builder: (context, _, _) => _buildContent(context, state, colors),
      );
    }
    return ValueListenableBuilder<List<String>>(
      valueListenable: state.historyIdsNotifier,
      builder: (context, _, _) => _buildContent(context, state, colors),
    );
  }

  Widget _buildContent(
      BuildContext context, KamusState state, ColorScheme colors) {
    final allItems = _view == 'favorit' ? state.favorites : state.history;
    final items = _filtered(allItems);

    return ResponsiveContent(
      maxWidth: 920,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.bookmarks_rounded,
                          color: colors.onSecondaryContainer),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Arsip pribadi',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                      color: colors.secondary,
                                      fontWeight: FontWeight.w700)),
                          Text('Kata tersimpan',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Simpan kosakata yang ingin kamu pelajari kembali.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant, height: 1.45)),
                if (state.entries.isNotEmpty && _view == 'favorit') ...[
                  const SizedBox(height: 14),
                  ValueListenableBuilder<Set<String>>(
                    valueListenable: state.favoriteIdsNotifier,
                    builder: (context, favs, _) => FilledButton.tonalIcon(
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => StudyScreen(
                            state: state,
                            startWithFavorites: favs.isNotEmpty,
                          ),
                        ));
                      },
                      icon: const Icon(Icons.style_outlined),
                      label: const Text('Latih kosakata'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'favorit',
                icon: Icon(Icons.bookmark_rounded),
                label: Text('Favorit',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              ButtonSegment(
                value: 'riwayat',
                icon: Icon(Icons.history_rounded),
                label: Text('Riwayat',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
            selected: {_view},
            onSelectionChanged: (value) {
              setState(() {
                _view = value.first;
                _filterController.clear();
                _lastAll = const [];
              });
            },
          ),
          const SizedBox(height: 14),
          if (allItems.isNotEmpty) ...[
            TextField(
              controller: _filterController,
              decoration: InputDecoration(
                labelText: 'Saring daftar',
                hintText:
                    'Cari di ${_view == 'favorit' ? 'favorit' : 'riwayat'}...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _filterQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Hapus saringan',
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _filterController.clear(),
                      )
                    : null,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  _view == 'favorit'
                      ? (_filterQuery.isEmpty
                          ? '${items.length} kata tersimpan'
                          : '${items.length} kata tersimpan dari ${allItems.length}')
                      : (_filterQuery.isEmpty
                          ? '${items.length} kata dibuka'
                          : '${items.length} kata dibuka dari ${allItems.length}'),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colors.secondary, fontWeight: FontWeight.w800),
                ),
              ),
              if (_view == 'riwayat' && allItems.isNotEmpty)
                TextButton(
                    onPressed: _clearHistoryWithUndo,
                    child: const Text('Hapus riwayat')),
            ],
          ),
          const SizedBox(height: 8),
          if (allItems.isNotEmpty && items.isEmpty)
            EmptyState(
              title: 'Tidak ada kata yang cocok',
              message: 'Coba ubah kata kunci saringan pencarianmu.',
              icon: Icons.search_off_rounded,
              actionLabel: 'Hapus saringan',
              onAction: () => _filterController.clear(),
            )
          else if (allItems.isEmpty)
            EmptyState(
              title: _view == 'favorit'
                  ? 'Belum ada kata favorit'
                  : 'Riwayat masih kosong',
              message: _view == 'favorit'
                  ? 'Tekan ikon bookmark pada kartu kata untuk menyimpannya di sini.'
                  : 'Buka detail kata dari kamus untuk membuat riwayat belajar.',
              icon: _view == 'favorit'
                  ? Icons.bookmark_border_rounded
                  : Icons.history_rounded,
            )
          else if (_view == 'favorit')
            ...items.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: WordCard(
                    entry: e,
                    state: state,
                    onOpen: () => _openEntry(e),
                    showExample: false,
                    highlightQuery: _filterQuery,
                  ),
                ))
          else
            ...items.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ListTile(
                      title: Text(entry.word,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(entry.meaning,
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () => _openEntry(entry),
                      trailing: IconButton(
                        tooltip: 'Hapus ${entry.word} dari riwayat',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => state.removeHistoryItem(entry.id),
                      ),
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}
