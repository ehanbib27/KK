import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../state/kamus_state.dart';
import '../history/history_screen.dart';
import '../about/suggestions_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.state});
  final KamusState state;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameController;
  bool _busy = false;
  bool _swappingData = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.state.displayName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 88,
      );
      if (file == null) return;
      setState(() => _busy = true);
      await widget.state.setProfileImage(await file.readAsBytes());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Foto profil berhasil disimpan.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Foto gagal disimpan: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveProfile() async {
    await widget.state.setDisplayName(_nameController.text);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil berhasil disimpan di perangkat.')));
  }

  Future<void> _pickAndHotswap({required bool isCategories}) async {
    if (_swappingData || widget.state.isUpdatingData) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['parquet'],
      );
      if (file == null) return;
      final bytes = await file.xFile.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Berkas Parquet tidak dapat dibaca.')),
          );
        }
        return;
      }

      setState(() => _swappingData = true);
      if (isCategories) {
        await widget.state.hotswapCategoriesParquet(bytes, fileName: file.name);
      } else {
        await widget.state.hotswapWordsParquet(bytes, fileName: file.name);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isCategories
                  ? 'Kategori diperbarui dari ${file.name} (${widget.state.categories.length} kategori).'
                  : 'Kosakata diperbarui dari ${file.name} (${widget.state.entries.length} kata).',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat Parquet: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _swappingData = false);
    }
  }

  Future<void> _resetData() async {
    final confirmed = await confirmDestructiveAction(
      context,
      title: 'Kembalikan data bawaan?',
      message: 'Berkas Parquet kustom yang sedang aktif akan dihapus dan diganti dengan data bawaan aplikasi.',
      confirmLabel: 'Kembalikan',
    );
    if (!confirmed) return;

    setState(() => _swappingData = true);
    try {
      await widget.state.resetToBundledData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data kamus dikembalikan ke berkas Parquet bawaan.')),
        );
      }
    } finally {
      if (mounted) setState(() => _swappingData = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ResponsiveContent(
        maxWidth: 860,
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 30),
            children: [
              const PageIntro(eyebrow: 'Ruang pribadi', title: 'Profil', subtitle: 'Preferensi lokal untuk pengalaman belajar Kamus Bahasa Kutai.'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Stack(children: [
                        ProfileAvatar(state: state, radius: 38),
                        if (_busy)
                          const Positioned.fill(child: CircularProgressIndicator()),
                      ]),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(state.displayName, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: colors.primary, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('Profil lokal · data tidak dikirim ke server', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, fontStyle: FontStyle.italic)),
                      ])),
                    ]),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _pickPhoto,
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: const Text('Pilih foto dari perangkat'),
                    ),
                    if (state.profileImageBase64 != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _busy ? null : () => state.removeProfileImage(),
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: const Text('Hapus foto'),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text('Nama tampilan', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    TextField(controller: _nameController, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nama tampilan', hintText: 'Nama tampilan')),
                    const SizedBox(height: 12),
                    SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _saveProfile, icon: const Icon(Icons.save_outlined), label: const Text('Simpan profil'))),
                  ]),
                ),
              ),
              const SizedBox(height: 20),
              SectionHeading('Jejak penjelajahan', action: 'Lihat riwayat', onAction: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HistoryScreen(state: state)))),
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final isNarrow = constraints.maxWidth < 360 || textScale >= 1.6;
                  final cards = [
                    _MetricCard(number: '${state.favoriteIds.length}', label: 'Kata favorit', icon: Icons.bookmark_rounded),
                    _MetricCard(
                      number: '${state.historyIds.length}',
                      label: 'Dibuka',
                      icon: Icons.menu_book_rounded,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HistoryScreen(state: state))),
                      tooltip: 'Lihat riwayat penjelajahan',
                    ),
                    _MetricCard(
                      number: '${state.suggestions.length}',
                      label: 'Usulan lokal',
                      icon: Icons.lightbulb_outline_rounded,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SuggestionsScreen(state: state))),
                      tooltip: 'Kelola usulan lokal',
                    ),
                  ];

                  if (isNarrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cards[0],
                        const SizedBox(height: 8),
                        cards[1],
                        const SizedBox(height: 8),
                        cards[2],
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 8),
                      Expanded(child: cards[1]),
                      const SizedBox(width: 8),
                      Expanded(child: cards[2]),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cadangan arsip pribadi', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text('Salin seluruh arsip favorit dan usulan dalam format JSON ke papan klip.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          final jsonStr = state.exportUserArchiveJson();
                          Clipboard.setData(ClipboardData(text: jsonStr));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Cadangan favorit dan usulan disalin sebagai JSON.')),
                          );
                        },
                        icon: const Icon(Icons.content_copy_rounded),
                        label: const Text('Salin cadangan lokal (JSON)'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(child: ListTile(
                leading: Icon(Icons.dark_mode_outlined, color: colors.primary),
                title: const Text('Tema gelap'),
                subtitle: const Text('Simpan preferensi tampilan di perangkat ini'),
                trailing: Switch(value: state.isDarkMode, onChanged: state.setDarkMode),
              )),
              const SizedBox(height: 16),
              const SectionHeading('Data kamus (Parquet)'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.storage_rounded, color: colors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${state.entries.length} kosakata · ${state.categories.length} kategori',
                              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          if (_swappingData || state.isUpdatingData)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kosakata: ${state.hasCustomWords ? (state.customWordsName ?? 'Kustom') : 'Bawaan (.parquet)'}\n'
                        'Kategori: ${state.hasCustomCategories ? (state.customCategoriesName ?? 'Kustom') : 'Bawaan (.parquet)'}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              height: 1.45,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kolom wajib kosakata: id, kata, arti. Kolom wajib kategori: id, nama.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontStyle: FontStyle.italic,
                            ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: (_swappingData || state.isUpdatingData) ? null : () => _pickAndHotswap(isCategories: false),
                            icon: const Icon(Icons.swap_horiz_rounded),
                            label: const Text('Ganti kosakata (.parquet)'),
                          ),
                          OutlinedButton.icon(
                            onPressed: (_swappingData || state.isUpdatingData) ? null : () => _pickAndHotswap(isCategories: true),
                            icon: const Icon(Icons.category_outlined),
                            label: const Text('Ganti kategori (.parquet)'),
                          ),
                          if (state.hasCustomWords || state.hasCustomCategories)
                            TextButton.icon(
                              onPressed: (_swappingData || state.isUpdatingData) ? null : _resetData,
                              icon: const Icon(Icons.restore_rounded),
                              label: const Text('Kembalikan data bawaan'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text('Foto profil disimpan lokal pada perangkat/browser ini. Foto tidak diunggah ke server dan tidak otomatis tersinkron ke perangkat lain.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, height: 1.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.number,
    required this.label,
    required this.icon,
    this.onTap,
    this.tooltip,
  });

  final String number;
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(children: [
        Icon(icon, color: colors.secondary, size: 20),
        const SizedBox(height: 7),
        Text(number, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: colors.primary, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
      ]),
    );

    final card = Card(
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: content,
            )
          : content,
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: card);
    }
    return card;
  }
}
