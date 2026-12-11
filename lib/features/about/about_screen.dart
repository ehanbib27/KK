import 'package:flutter/material.dart';

import '../../core/widgets/common_widgets.dart';
import '../../state/kamus_state.dart';
import 'suggestions_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, required this.state});
  final KamusState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ResponsiveContent(
      maxWidth: 860,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: colors.primary, borderRadius: BorderRadius.circular(24)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.auto_stories_rounded, size: 42, color: colors.onPrimary),
              const SizedBox(height: 10),
              Text('Kata Punya Cerita', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: colors.onPrimary, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Arsip leksikon Kalimantan Timur', textAlign: TextAlign.center, style: TextStyle(color: colors.onPrimary.withValues(alpha: 0.8))),
            ]),
          ),
          const SizedBox(height: 20),
          const PageIntro(eyebrow: 'Dokumentasi terbuka', title: 'Tentang Kamus Bahasa Kutai', subtitle: 'Ruang digital untuk mengenal, merawat, dan mempelajari kosakata bahasa Kutai.'),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(Icons.history_edu_rounded, color: colors.primary), const SizedBox(width: 10), Expanded(child: Text('Bahasa menyimpan cerita', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)))]),
            const SizedBox(height: 10),
            const Text('Kamus Bahasa Kutai adalah prototipe dokumentasi digital untuk memperkenalkan kosakata, ungkapan, contoh pemakaian, dan ragam dialek Kutai. Data awal disimpan terpisah dari tampilan agar mudah dikembangkan dan diperiksa kembali.', style: TextStyle(height: 1.6)),
            const SizedBox(height: 12),
            Text('Catatan: makna serta contoh kata perlu diverifikasi bersama penutur lokal sebelum dijadikan rujukan resmi.', style: TextStyle(color: colors.onSurfaceVariant, fontStyle: FontStyle.italic, height: 1.5)),
          ]))),
          const SizedBox(height: 14),
          Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Bantu perkaya kamus', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Punya kata atau ungkapan lain? Simpan usulan kosakata di perangkat untuk ditinjau kemudian.', style: TextStyle(color: colors.onSurfaceVariant, height: 1.5)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => showWordSuggestionDialog(context, state),
                  icon: const Icon(Icons.add_comment_rounded),
                  label: const Text('Usulkan kosakata'),
                ),
                ListenableBuilder(
                  listenable: state,
                  builder: (context, _) {
                    if (state.suggestions.isEmpty) return const SizedBox.shrink();
                    return OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => SuggestionsScreen(state: state)),
                      ),
                      icon: const Icon(Icons.list_alt_rounded),
                      label: Text('Kelola ${state.suggestions.length} usulan lokal'),
                    );
                  },
                ),
              ],
            ),
          ]))),
          const SizedBox(height: 16),
          Center(child: Text('Kamus Bahasa Kutai · Edisi Flutter · Data Apache Parquet', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant))),
        ],
      ),
    );
  }
}
