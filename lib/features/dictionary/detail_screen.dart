import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/common_widgets.dart';
import '../../data/models/dictionary_entry.dart';
import '../../state/kamus_state.dart';

class DetailScreen extends StatefulWidget {
  const DetailScreen({
    super.key,
    required this.state,
    required this.entry,
    this.onOpenCategory,
  });

  final KamusState state;
  final DictionaryEntry entry;
  final ValueChanged<String>? onOpenCategory;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.state.recordOpen(widget.entry.id);
    });
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _toggleFavorite() async {
    final added = await widget.state.toggleFavorite(widget.entry.id);
    if (!mounted) return;
    _message(added ? 'Disimpan ke kata favorit.' : 'Dihapus dari kata favorit.');
  }

  void _openRelated(DictionaryEntry related) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(
          state: widget.state,
          entry: related,
          onOpenCategory: widget.onOpenCategory,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    final category =
        state.categoryById(entry.categoryId)?.name ?? entry.categoryId;
    final hasExample = entry.example.trim().isNotEmpty;
    final hasTranslation = entry.translation.trim().isNotEmpty;
    final hasNote = entry.note.trim().isNotEmpty;
    final hasPos = entry.partOfSpeech.trim().isNotEmpty;
    final related = state.relatedEntries(entry, limit: 4);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Detail kata',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Salin detail kata',
            onPressed: () async {
              final formatted = entry.formatForClipboard(
                categoryName: category.isNotEmpty ? category : null,
              );
              await Clipboard.setData(ClipboardData(text: formatted));
              if (context.mounted) _message('Detail kata disalin.');
            },
            icon: const Icon(Icons.copy_all_rounded),
          ),
          ListenableBuilder(
            listenable: state,
            builder: (context, _) {
              final isFavorite = state.favoriteIds.contains(entry.id);
              return IconButton(
                tooltip:
                    isFavorite ? 'Hapus dari favorit' : 'Simpan ke favorit',
                onPressed: _toggleFavorite,
                icon: Icon(
                  isFavorite
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                ),
              );
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SelectionArea(
        child: ResponsiveContent(
          maxWidth: 820,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.75),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (category.isNotEmpty)
                          widget.onOpenCategory != null
                              ? ActionChip(
                                  label: Text(category),
                                  backgroundColor: colors.secondaryContainer,
                                  labelStyle: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: colors.onSecondaryContainer,
                                        fontWeight: FontWeight.w700,
                                      ),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onOpenCategory!(entry.categoryId);
                                  },
                                )
                              : _Pill(category),
                        if (entry.dialect.trim().isNotEmpty)
                          _Pill(entry.dialect, pale: true),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Semantics(
                      header: true,
                      child: Text(
                        entry.word,
                        style: Theme.of(context)
                            .textTheme
                            .headlineLarge
                            ?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    if (entry.pronunciation.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '/${entry.pronunciation.trim()}/',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontStyle: FontStyle.italic,
                            ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Divider(),
                    if (hasPos) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Kelas kata',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: colors.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entry.partOfSpeech,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Makna',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      entry.meaning,
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(height: 1.6),
                    ),
                  ],
                ),
              ),
              if (hasExample || hasTranslation) ...[
                const SizedBox(height: 14),
                _ContentCard(
                  title: 'Contoh penggunaan',
                  icon: Icons.format_quote_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasExample)
                        Text(
                          '“${entry.example}”',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontStyle: FontStyle.italic,
                                height: 1.55,
                              ),
                        ),
                      if (hasExample && hasTranslation) ...[
                        const SizedBox(height: 12),
                        const Divider(),
                        const SizedBox(height: 10),
                      ],
                      if (hasTranslation) ...[
                        Text(
                          'Terjemahan bahasa Indonesia',
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(
                                color: colors.secondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          entry.translation,
                          style: Theme.of(context)
                              .textTheme
                              .bodyLarge
                              ?.copyWith(height: 1.55),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (hasNote) ...[
                const SizedBox(height: 14),
                _ContentCard(
                  title: 'Catatan leksikon',
                  icon: Icons.history_edu_rounded,
                  child: Text(
                    entry.note,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.55,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              ListenableBuilder(
                listenable: state,
                builder: (context, _) {
                  final isFavorite = state.favoriteIds.contains(entry.id);
                  return FilledButton.icon(
                    onPressed: _toggleFavorite,
                    icon: Icon(
                      isFavorite
                          ? Icons.bookmark_remove_rounded
                          : Icons.bookmark_add_rounded,
                    ),
                    label: Text(
                      isFavorite
                          ? 'Hapus dari kata favorit'
                          : 'Simpan ke kata favorit',
                    ),
                  );
                },
              ),
              if (related.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeading(
                  'Kata serumpun',
                  action: widget.onOpenCategory != null && category.isNotEmpty
                      ? 'Lihat rumpun'
                      : null,
                  onAction: widget.onOpenCategory != null
                      ? () {
                          Navigator.of(context).pop();
                          widget.onOpenCategory!(entry.categoryId);
                        }
                      : null,
                ),
                for (final item in related)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        title: Text(
                          item.word,
                          style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          item.meaning,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openRelated(item),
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

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.pale = false});
  final String text;
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: pale ? colors.surfaceContainerHigh : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color:
                  pale ? colors.onSurfaceVariant : colors.onSecondaryContainer,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.secondary),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
