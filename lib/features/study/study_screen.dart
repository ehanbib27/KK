import 'package:flutter/material.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/dictionary_entry.dart';
import '../../state/kamus_state.dart';
import '../dictionary/detail_screen.dart';

class StudyScreen extends StatefulWidget {
  const StudyScreen({
    super.key,
    required this.state,
    this.startWithFavorites = false,
    this.initialCategoryId,
  });

  final KamusState state;
  final bool startWithFavorites;
  final String? initialCategoryId;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  late String _selectedSource;
  bool _directionToIndonesian = false; // false: Kutai -> ID, true: ID -> Kutai

  List<DictionaryEntry> _queue = [];
  int _masteredCount = 0;
  int _totalInitial = 0;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    if (widget.startWithFavorites && widget.state.favorites.isNotEmpty) {
      _selectedSource = 'favorites';
    } else if (widget.initialCategoryId != null) {
      _selectedSource = 'cat_${widget.initialCategoryId}';
    } else {
      _selectedSource = 'all';
    }
    _initDeck();
  }

  void _initDeck() {
    List<DictionaryEntry> sourceEntries = [];
    if (_selectedSource == 'favorites') {
      sourceEntries = List<DictionaryEntry>.from(widget.state.favorites);
      // Capped at 20 favorites if desired or all
      if (sourceEntries.length > 20) {
        sourceEntries = sourceEntries.sublist(0, 20);
      }
    } else if (_selectedSource.startsWith('cat_')) {
      final catId = _selectedSource.substring(4);
      sourceEntries = List<DictionaryEntry>.from(widget.state.entriesForCategory(catId));
      if (sourceEntries.length > 10) {
        sourceEntries = sourceEntries.sublist(0, 10);
      }
    } else {
      // all
      sourceEntries = List<DictionaryEntry>.from(widget.state.entries);
      sourceEntries.shuffle();
      if (sourceEntries.length > 10) {
        sourceEntries = sourceEntries.sublist(0, 10);
      }
    }

    // Shuffle for practice session
    if (_selectedSource != 'favorites') {
      sourceEntries.shuffle();
    }

    setState(() {
      _queue = List<DictionaryEntry>.from(sourceEntries);
      _totalInitial = _queue.length;
      _masteredCount = 0;
      _revealed = false;
    });
  }

  void _toggleReveal() {
    setState(() {
      _revealed = !_revealed;
    });
  }

  void _repeatLater() {
    if (_queue.isEmpty) return;
    setState(() {
      final current = _queue.removeAt(0);
      _queue.add(current);
      _revealed = false;
    });
  }

  void _markRemembered() {
    if (_queue.isEmpty) return;
    setState(() {
      _queue.removeAt(0);
      _masteredCount++;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final favorites = widget.state.favorites;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Latih kosakata'),
      ),
      body: ResponsiveContent(
        maxWidth: 760,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (favorites.isNotEmpty) ...[
                    ChoiceChip(
                      label: const Text('Favorit'),
                      selected: _selectedSource == 'favorites',
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedSource = 'favorites';
                          });
                          _initDeck();
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  ChoiceChip(
                    label: const Text('Semua kata (10 acak)'),
                    selected: _selectedSource == 'all',
                    onSelected: (selected) {
                      if (selected) {
                        setState(() {
                          _selectedSource = 'all';
                        });
                        _initDeck();
                      }
                    },
                  ),
                  for (final cat in widget.state.categories) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(cat.name),
                      selected: _selectedSource == 'cat_${cat.id}',
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedSource = 'cat_${cat.id}';
                          });
                          _initDeck();
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: false,
                  label: Text('Kutai ke ID', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text('ID ke Kutai', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
              selected: {_directionToIndonesian},
              onSelectionChanged: (newSelection) {
                setState(() {
                  _directionToIndonesian = newSelection.first;
                });
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Sisa ${_queue.length} kartu · Sudah ingat $_masteredCount dari $_totalInitial',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 12),
            if (_queue.isEmpty && _totalInitial == 0)
              const EmptyState(
                title: 'Belum ada kartu latihan',
                message: 'Pilih sumber kosakata lain atau simpan kata ke favorit terlebih dahulu.',
                icon: Icons.style_outlined,
              )
            else if (_queue.isEmpty && _totalInitial > 0)
              Card(
                elevation: 0,
                color: colors.surfaceContainerLow,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Icon(Icons.celebration_rounded, size: 48, color: colors.primary),
                      const SizedBox(height: 12),
                      Text(
                        'Sesi latihan selesai',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kamu meninjau $_totalInitial kosakata dalam sesi ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _initDeck,
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Latihan lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Card(
                elevation: 0,
                color: colors.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _toggleReveal,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (_queue.first.categoryId.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: colors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  widget.state.categoryById(_queue.first.categoryId)?.name ?? 'Rumpun',
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: colors.onSecondaryContainer,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            if (_queue.first.dialect.trim().isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: colors.tertiaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _queue.first.dialect,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: colors.onTertiaryContainer,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _directionToIndonesian ? 'Arti bahasa Indonesia' : 'Kata Kutai',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: colors.secondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _directionToIndonesian ? _queue.first.meaning : _queue.first.word,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        if (!_directionToIndonesian && (_queue.first.pronunciation.trim().isNotEmpty || _queue.first.partOfSpeech.isNotEmpty)) ...[
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (_queue.first.pronunciation.trim().isNotEmpty) '[${_queue.first.pronunciation}]',
                              if (_queue.first.partOfSpeech.trim().isNotEmpty) _queue.first.partOfSpeech,
                            ].join(' · '),
                            style: TextStyle(color: colors.onSurfaceVariant, fontStyle: FontStyle.italic),
                          ),
                        ],
                        const SizedBox(height: 20),
                        if (!_revealed) ...[
                          Text(
                            'Ketuk kartu atau tekan tombol di bawah untuk melihat jawaban.',
                            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
                          ),
                        ] else ...[
                          const Divider(height: 24),
                          Text(
                            'Jawaban',
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: colors.tertiary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _directionToIndonesian ? _queue.first.word : _queue.first.meaning,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          if (_directionToIndonesian &&
                              _queue.first.pronunciation.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              [
                                '/${_queue.first.pronunciation.trim()}/',
                                if (_queue.first.partOfSpeech.trim().isNotEmpty)
                                  _queue.first.partOfSpeech.trim(),
                              ].join(' · '),
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                          if (_queue.first.example.trim().isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHighest.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _queue.first.example,
                                    style: const TextStyle(fontWeight: FontWeight.w500),
                                  ),
                                  if (_queue.first.translation.trim().isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      _queue.first.translation,
                                      style: TextStyle(color: colors.onSurfaceVariant),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => DetailScreen(
                                      state: widget.state,
                                      entry: _queue.first,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.open_in_new_rounded, size: 16),
                              label: const Text('Lihat detail lengkap'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (!_revealed)
                FilledButton.icon(
                  onPressed: _toggleReveal,
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Tampilkan jawaban'),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final screenWidth = MediaQuery.sizeOf(context).width;
                    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
                    final isVertical = screenWidth < 420 || textScale >= 1.5;

                    final btn1 = OutlinedButton.icon(
                      onPressed: _repeatLater,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Ulangi nanti'),
                    );
                    final btn2 = FilledButton.icon(
                      onPressed: _markRemembered,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Sudah ingat'),
                    );

                    if (isVertical) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          btn1,
                          const SizedBox(height: 12),
                          btn2,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: btn1),
                        const SizedBox(width: 12),
                        Expanded(child: btn2),
                      ],
                    );
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}
