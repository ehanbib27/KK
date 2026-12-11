import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/widgets/common_widgets.dart';
import '../../data/models/dictionary_entry.dart';
import '../../state/kamus_state.dart';
import 'detail_screen.dart';
import 'widgets/word_card.dart';

class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({
    super.key,
    required this.state,
    required this.initialQuery,
    required this.initialCategory,
    this.requestId = 0,
  });

  final KamusState state;
  final String initialQuery;
  final String? initialCategory;
  final int requestId;

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  late final TextEditingController _controller;
  Timer? _debounce;
  String _query = '';
  String? _categoryId;
  String? _letter;
  String? _partOfSpeech;
  bool? _manualIndonesianFirst;
  bool _effectiveIndonesianFirst = false;
  DictionarySortOrder _sortOrder = DictionarySortOrder.relevance;
  List<DictionaryEntry> _filtered = const [];
  int _seenDataVersion = -1;

  // Precomputed border radiuses — avoid allocating per build.
  static const _countBadgeRadius = BorderRadius.all(Radius.circular(30));
  

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
    _categoryId = widget.initialCategory;
    _controller = TextEditingController(text: _query);
    _seenDataVersion = widget.state.dataVersion;
    widget.state.addListener(_handleStateChange);
    _recomputeFiltered();
  }

  @override
  void didUpdateWidget(covariant DictionaryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_handleStateChange);
      widget.state.addListener(_handleStateChange);
      _seenDataVersion = widget.state.dataVersion;
    }

    var changed = false;
    final incomingNavigation = oldWidget.requestId != widget.requestId;
    if (incomingNavigation || oldWidget.initialQuery != widget.initialQuery) {
      _debounce?.cancel();
      _query = widget.initialQuery;
      _controller.value = TextEditingValue(
        text: _query,
        selection: TextSelection.collapsed(offset: _query.length),
      );
      _letter = null;
      _partOfSpeech = null;
      changed = true;
    }
    if (incomingNavigation ||
        oldWidget.initialCategory != widget.initialCategory) {
      _categoryId = widget.initialCategory;
      changed = true;
    }
    if (changed) _recomputeFiltered();
  }

  @override
  void dispose() {
    widget.state.removeListener(_handleStateChange);
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _handleStateChange() {
    if (!mounted) return;
    if (widget.state.dataVersion == _seenDataVersion) return;
    _seenDataVersion = widget.state.dataVersion;
    setState(() {
      if (_categoryId != null &&
          widget.state.categoryById(_categoryId!) == null) {
        _categoryId = null;
      }
      if (_letter != null &&
          !widget.state.availableLetters.contains(_letter)) {
        _letter = null;
      }
      if (_partOfSpeech != null &&
          !widget.state.availablePartsOfSpeech.contains(_partOfSpeech)) {
        _partOfSpeech = null;
      }
      _recomputeFiltered();
    });
  }

  void _recomputeFiltered() {
    _effectiveIndonesianFirst =
        _manualIndonesianFirst ?? widget.state.prefersIndonesianDisplay(_query);
    _filtered = widget.state.filterEntries(
      query: _query,
      categoryId: _categoryId,
      letter: _letter,
      partOfSpeech: _partOfSpeech,
      indonesianFirst: _effectiveIndonesianFirst,
      sortOrder: _sortOrder,
    );
  }

  bool get _hasActiveFilters =>
      _query.trim().isNotEmpty ||
      (_categoryId != null && _categoryId!.isNotEmpty) ||
      _letter != null ||
      _partOfSpeech != null ||
      _sortOrder != DictionarySortOrder.relevance;

  void _resetAllFilters() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {
      _query = '';
      _categoryId = null;
      _letter = null;
      _partOfSpeech = null;
      _manualIndonesianFirst = null;
      _sortOrder = DictionarySortOrder.relevance;
      _recomputeFiltered();
    });
  }

  void _setDirection(bool indonesianFirst) {
    setState(() {
      _manualIndonesianFirst = indonesianFirst;
      _recomputeFiltered();
    });
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.isEmpty) {
      setState(() {
        _query = '';
        _recomputeFiltered();
      });
      return;
    }
    // Don't setState here — debounce will handle it, avoids rebuilding chips on every keystroke.
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() {
        _query = value;
        _recomputeFiltered();
      });
    });
  }

  void _onSearchSubmitted(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) widget.state.recordSearch(trimmed);
    setState(() {
      _query = value;
      _recomputeFiltered();
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {
      _query = '';
      _recomputeFiltered();
    });
  }

  void _selectCategory(String? categoryId) {
    _debounce?.cancel();
    setState(() {
      _query = _controller.text;
      _categoryId = categoryId;
      _recomputeFiltered();
    });
  }

  void _selectLetter(String? letter) {
    _debounce?.cancel();
    setState(() {
      _query = _controller.text;
      _letter = letter;
      _recomputeFiltered();
    });
  }

  void _selectPartOfSpeech(String? pos) {
    _debounce?.cancel();
    setState(() {
      _query = _controller.text;
      _partOfSpeech = pos;
      _recomputeFiltered();
    });
  }

  void _selectSortOrder(DictionarySortOrder order) {
    setState(() {
      _sortOrder = order;
      _recomputeFiltered();
    });
  }

  static String _sortLabel(DictionarySortOrder order) {
    switch (order) {
      case DictionarySortOrder.relevance:
        return 'Urut: Relevansi';
      case DictionarySortOrder.alphabeticalAsc:
        return 'Urut: A-Z';
      case DictionarySortOrder.alphabeticalDesc:
        return 'Urut: Z-A';
    }
  }
  void _openEntry(DictionaryEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(
          state: widget.state,
          entry: entry,
          onOpenCategory: _selectCategory,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final compactSegmentLabels = width < 400 || textScale >= 1.4;

    return ResponsiveContent(
      maxWidth: 920,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PageIntro(
                    eyebrow: 'Khazanah bahasa benua',
                    title: 'Kamus Bahasa Kutai',
                    subtitle:
                        'Jelajahi kosakata, makna, contoh pemakaian, dan ragam dialek.',
                  ),
                  TextField(
                    controller: _controller,
                    onChanged: _onSearchChanged,
                    onSubmitted: _onSearchSubmitted,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'Cari kosakata',
                      hintText: _effectiveIndonesianFirst
                          ? 'Ketik arti bahasa Indonesia...'
                          : 'Ketik kata Kutai, arti, atau contoh...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _controller.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Bersihkan pencarian',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: !compactSegmentLabels,
                      segments: [
                        ButtonSegment<bool>(
                          value: false,
                          label: Text(
                            compactSegmentLabels
                                ? 'Kutai ke ID'
                                : 'Kutai ke Indonesia',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          label: Text(
                            compactSegmentLabels
                                ? 'ID ke Kutai'
                                : 'Indonesia ke Kutai',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      selected: {_effectiveIndonesianFirst},
                      onSelectionChanged: (s) =>
                          _setDirection(s.first),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Kategori',
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  _CategoryChips(
                    categories: state.categories,
                    selectedId: _categoryId,
                    onSelected: _selectCategory,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Huruf awal',
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  _LetterChips(
                    letters: state.availableLetters,
                    selected: _letter,
                    onSelected: _selectLetter,
                  ),
                  const SizedBox(height: 10),
                  _FilterBar(
                    availablePos: state.availablePartsOfSpeech,
                    selectedPos: _partOfSpeech,
                    sortOrder: _sortOrder,
                    hasActiveFilters: _hasActiveFilters,
                    onSelectPos: _selectPartOfSpeech,
                    onSelectSort: _selectSortOrder,
                    onReset: _resetAllFilters,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hasil pencarian',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: const BoxDecoration(
                          borderRadius: _countBadgeRadius,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.secondaryContainer,
                            borderRadius: _countBadgeRadius,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Text(
                              '${_filtered.length} kata',
                              style: TextStyle(
                                color: colors.onSecondaryContainer,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          if (_filtered.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
              sliver: SliverToBoxAdapter(
                child: EmptyState(
                  title: 'Kata tidak ditemukan',
                  message:
                      'Coba kata kunci lain atau atur ulang filter kategori, huruf, dan kelas kata.',
                  icon: Icons.search_off_rounded,
                  actionLabel: _hasActiveFilters ? 'Reset semua filter' : null,
                  onAction: _hasActiveFilters ? _resetAllFilters : null,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
              sliver: SliverList.builder(
                addAutomaticKeepAlives: false,
                addRepaintBoundaries: true,
                itemCount: _filtered.length,
                itemBuilder: (context, index) {
                  final entry = _filtered[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: WordCard(
                      entry: entry,
                      state: state,
                      indonesianFirst: _effectiveIndonesianFirst,
                      highlightQuery: _query,
                      onOpen: () => _openEntry(entry),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

// --- Extracted sub-widgets to avoid rebuilding entire header on filter change ---

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });
  final List<dynamic> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Semua'),
              selected: selectedId == null || selectedId!.isEmpty,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final cat in categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(cat.name as String),
                selected: selectedId == cat.id,
                onSelected: (_) =>
                    onSelected(selectedId == cat.id ? null : cat.id as String),
              ),
            ),
        ],
      ),
    );
  }
}

class _LetterChips extends StatelessWidget {
  const _LetterChips({
    required this.letters,
    required this.selected,
    required this.onSelected,
  });
  final List<String> letters;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: const Text('A-Z'),
              selected: selected == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final letter in letters)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(letter),
                selected: selected == letter,
                onSelected: (_) =>
                    onSelected(selected == letter ? null : letter),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.availablePos,
    required this.selectedPos,
    required this.sortOrder,
    required this.hasActiveFilters,
    required this.onSelectPos,
    required this.onSelectSort,
    required this.onReset,
  });
  final List<String> availablePos;
  final String? selectedPos;
  final DictionarySortOrder sortOrder;
  final bool hasActiveFilters;
  final ValueChanged<String?> onSelectPos;
  final ValueChanged<DictionarySortOrder> onSelectSort;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (availablePos.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: 'Filter kelas kata',
            onSelected: (v) => onSelectPos(v.isEmpty ? null : v),
            itemBuilder: (context) => [
              const PopupMenuItem<String>(value: '', child: Text('Semua kelas kata')),
              for (final pos in availablePos)
                PopupMenuItem<String>(
                  value: pos,
                  child: Text(pos.isEmpty
                      ? pos
                      : '${pos[0].toUpperCase()}${pos.substring(1)}'),
                ),
            ],
            child: _FilterMenuButton(
              icon: Icons.filter_list_rounded,
              label: selectedPos == null
                  ? 'Kelas kata: Semua'
                  : 'Kelas: ${selectedPos!.isEmpty ? selectedPos : '${selectedPos![0].toUpperCase()}${selectedPos!.substring(1)}'}',
              active: selectedPos != null,
            ),
          ),
        PopupMenuButton<DictionarySortOrder>(
          tooltip: 'Urutkan hasil kamus',
          onSelected: onSelectSort,
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: DictionarySortOrder.relevance,
              child: Text('Relevansi pencarian'),
            ),
            PopupMenuItem(
              value: DictionarySortOrder.alphabeticalAsc,
              child: Text('Abjad A-Z'),
            ),
            PopupMenuItem(
              value: DictionarySortOrder.alphabeticalDesc,
              child: Text('Abjad Z-A'),
            ),
          ],
          child: _FilterMenuButton(
            icon: Icons.sort_rounded,
            label: _DictionaryScreenState._sortLabel(sortOrder),
            active: sortOrder != DictionarySortOrder.relevance,
          ),
        ),
        if (hasActiveFilters)
          TextButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: const Text('Reset filter'),
          ),
      ],
    );
  }
}

class _FilterMenuButton extends StatelessWidget {
  const _FilterMenuButton({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: active
              ? colors.secondaryContainer
              : colors.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          border: Border.all(color: active ? colors.primary : colors.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color:
                    active ? colors.onSecondaryContainer : colors.primary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: active
                            ? colors.onSecondaryContainer
                            : colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_drop_down_rounded,
                size: 20,
                color: active
                    ? colors.onSecondaryContainer
                    : colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
