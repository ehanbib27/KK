import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/common_widgets.dart';
import '../../state/kamus_state.dart';

Future<void> showWordSuggestionDialog(
  BuildContext context,
  KamusState state,
) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => _WordSuggestionDialog(state: state),
  );
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Usulan tersimpan di perangkat ini.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

class _WordSuggestionDialog extends StatefulWidget {
  const _WordSuggestionDialog({required this.state});

  final KamusState state;

  @override
  State<_WordSuggestionDialog> createState() => _WordSuggestionDialogState();
}

class _WordSuggestionDialogState extends State<_WordSuggestionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _wordController = TextEditingController();
  final _meaningController = TextEditingController();
  final _dialectController = TextEditingController(text: 'Kutai Umum');

  @override
  void dispose() {
    _wordController.dispose();
    _meaningController.dispose();
    _dialectController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    await widget.state.submitSuggestion(
      word: _wordController.text,
      meaning: _meaningController.text,
      dialect: _dialectController.text,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Usulkan kosakata'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _wordController,
                decoration: const InputDecoration(labelText: 'Kata'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Kata wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _meaningController,
                decoration: const InputDecoration(labelText: 'Arti'),
                minLines: 2,
                maxLines: 4,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Arti wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _dialectController,
                decoration: const InputDecoration(labelText: 'Dialek'),
              ),
              const SizedBox(height: 14),
              Text(
                'Usulan disimpan secara lokal di perangkat ini, belum dikirim ke pengelola.',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan usulan'),
        ),
      ],
    );
  }
}

class SuggestionsScreen extends StatelessWidget {
  const SuggestionsScreen({super.key, required this.state});
  final KamusState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Usulan kosakata lokal', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          ListenableBuilder(
            listenable: state,
            builder: (context, _) {
              if (state.suggestions.isEmpty) return const SizedBox.shrink();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Salin semua usulan',
                    icon: const Icon(Icons.copy_all_rounded),
                    onPressed: () {
                      final formatted = state.parsedSuggestions
                          .map((item) => item.formatForClipboard())
                          .join('\n');
                      Clipboard.setData(ClipboardData(text: formatted));
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text('Semua usulan disalin.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                    },
                  ),
                  IconButton(
                    tooltip: 'Hapus semua usulan',
                    icon: const Icon(Icons.delete_sweep_outlined),
                    onPressed: () async {
                      final confirmed = await confirmDestructiveAction(
                        context,
                        title: 'Hapus semua usulan?',
                        message: 'Seluruh usulan kosakata yang tersimpan secara lokal akan dihapus permanen.',
                        confirmLabel: 'Hapus semua',
                      );
                      if (confirmed) {
                        await state.clearSuggestions();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Semua usulan dihapus.'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                        }
                      }
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: ResponsiveContent(
        maxWidth: 820,
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final parsed = state.parsedSuggestions;
            if (parsed.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: EmptyState(
                    title: 'Belum ada usulan kosakata',
                    message: 'Simpan kata atau ungkapan Kutai baru untuk ditinjau dan disalin kemudian.',
                    icon: Icons.lightbulb_outline_rounded,
                    actionLabel: 'Usulkan kosakata',
                    onAction: () => showWordSuggestionDialog(context, state),
                  ),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: parsed.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = parsed[index];
                final dateStr = item.createdAt != null
                    ? '${item.createdAt!.day.toString().padLeft(2, '0')}/${item.createdAt!.month.toString().padLeft(2, '0')}/${item.createdAt!.year}'
                    : null;
                return Card(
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
                                  Text(
                                    item.word,
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: colors.primary,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      if (item.dialect.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: colors.primaryContainer.withValues(alpha: 0.5),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            item.dialect,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: colors.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      if (dateStr != null)
                                        Text(
                                          dateStr,
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                color: colors.onSurfaceVariant,
                                              ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Hapus usulan ${item.word}',
                              icon: const Icon(Icons.delete_outline_rounded),
                              onPressed: () async {
                                await state.deleteSuggestionAt(index);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      const SnackBar(
                                        content: Text('Usulan dihapus.'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                }
                              },
                            ),
                          ],
                        ),
                        if (item.meaning.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            item.meaning,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showWordSuggestionDialog(context, state),
        icon: const Icon(Icons.add_comment_rounded),
        label: const Text('Tambah usulan'),
      ),
    );
  }
}
