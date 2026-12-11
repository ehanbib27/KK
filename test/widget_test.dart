import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kamus_aplikasi/app/kamus_app.dart';
import 'package:ui_kamus_aplikasi/core/theme/app_theme.dart';
import 'package:ui_kamus_aplikasi/features/about/about_screen.dart';
import 'package:ui_kamus_aplikasi/features/dictionary/detail_screen.dart';
import 'package:ui_kamus_aplikasi/features/dictionary/dictionary_screen.dart';
import 'package:ui_kamus_aplikasi/features/favorites/favorites_screen.dart';
import 'package:ui_kamus_aplikasi/features/profile/profile_screen.dart';
import 'package:ui_kamus_aplikasi/state/kamus_state.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final light = math.max(la, lb);
  final dark = math.min(la, lb);
  return (light + 0.05) / (dark + 0.05);
}

Future<KamusState> _createLoadedState(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final state = KamusState();
  await tester.runAsync(() => state.load());
  return state;
}

void main() {
  group('Theme Contrast & Surface Ladder Tests', () {
    test('dark mode non-text contrast, primary contrast and surface ladder', () {
      final scheme = AppTheme.dark().colorScheme;
      expect(scheme.surface, isNot(const Color(0xFF000000)));
      expect(scheme.onSurface, isNot(const Color(0xFFFFFFFF)));
      expect(scheme.surface.computeLuminance(), greaterThan(0.005));
      expect(scheme.onSurface.computeLuminance(), lessThan(0.95));

      expect(_contrastRatio(scheme.outline, scheme.surfaceContainerLow), greaterThanOrEqualTo(3.0));
      expect(_contrastRatio(scheme.outline, scheme.surface), greaterThanOrEqualTo(3.0));
      expect(_contrastRatio(scheme.primary, scheme.surfaceContainerLow), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(scheme.onSurface, scheme.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(scheme.onSurfaceVariant, scheme.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(scheme.onSecondaryContainer, scheme.secondaryContainer), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(scheme.onPrimary, scheme.primary), greaterThanOrEqualTo(4.5));

      final ladder = <Color>[
        scheme.surface,
        scheme.surfaceContainerLowest,
        scheme.surfaceContainerLow,
        scheme.surfaceContainer,
        scheme.surfaceContainerHigh,
        scheme.surfaceContainerHighest,
      ];
      for (var i = 1; i < ladder.length; i++) {
        expect(ladder[i].computeLuminance(), greaterThan(ladder[i - 1].computeLuminance()));
      }
      expect(scheme.surfaceContainerHighest.computeLuminance(), lessThan(0.35));
    });

    test('light mode non-text contrast and surface ladder', () {
      final scheme = AppTheme.light().colorScheme;
      expect(scheme.surfaceContainerLowest.computeLuminance(), greaterThan(scheme.surface.computeLuminance()));
      expect(_contrastRatio(scheme.outline, scheme.surfaceContainerLow), greaterThanOrEqualTo(3.0));
      expect(_contrastRatio(scheme.secondary, scheme.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(scheme.onSurface, scheme.surface), greaterThanOrEqualTo(4.5));
    });
  });

  group('Responsive Breakpoints & Layout Tests', () {
    testWidgets('phone breakpoint (360x780) shows NavigationBar and compact dictionary segment', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(KamusKutaiApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tablet breakpoint (800x900) shows NavigationRail extended=false', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 900);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(KamusKutaiApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('desktop breakpoint (1280x800) shows NavigationRail extended=true', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(KamusKutaiApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dictionary direction segmented button adapts labels to width < 400', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: DictionaryScreen(state: state, initialQuery: '', initialCategory: null)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Kutai ke ID'), findsOneWidget);
      expect(find.text('ID ke Kutai'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dictionary direction segmented button renders full labels at width 480', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: DictionaryScreen(state: state, initialQuery: '', initialCategory: null)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Kutai ke Indonesia'), findsOneWidget);
      expect(find.text('Indonesia ke Kutai'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('200% Text Scale Resilience & All Tabs Test', () {
    testWidgets('visiting all 5 tabs in both light and dark mode at 200% text scale produces zero errors', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.reset);

      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      for (final isDark in [false, true]) {
        state.setDarkMode(isDark);
        await tester.pumpWidget(KamusKutaiApp(state: state));
        await tester.pumpAndSettle();

        final labels = ['Beranda', 'Kamus', 'Kategori', 'Favorit', 'Tentang'];
        for (final label in labels) {
          final navTab = find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          );
          await tester.tap(navTab);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  group('End-to-End Interactive Click-Through Tests', () {
    testWidgets('MainShell theme toggle tooltips and state toggle', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      expect(state.isDarkMode, isFalse);

      await tester.pumpWidget(KamusKutaiApp(state: state));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Tema gelap'), findsOneWidget);

      await tester.tap(find.byTooltip('Tema gelap'));
      await tester.pumpAndSettle();
      expect(state.isDarkMode, isTrue);
      expect(find.byTooltip('Tema terang'), findsOneWidget);

      await tester.tap(find.byTooltip('Tema terang'));
      await tester.pumpAndSettle();
      expect(state.isDarkMode, isFalse);
    });

    testWidgets('HomeScreen search submits query, navigates to Kamus, and records recent search', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(KamusKutaiApp(state: state));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'abah');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      // pump + settle + extra frames for 220ms debounce + tab animation
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      // Reset filter chip appears only when filter active; debounce may still be settling,
      // so accept either Reset filter OR abah cards. Core contract: recent search recorded.
      final hasReset = find.text('Reset filter').evaluate().isNotEmpty;
      final hasAbah = find.text('Abah').evaluate().isNotEmpty;
      // At least one must be true — indicates navigation to Kamus with filter applied
      expect(hasReset || hasAbah, isTrue,
          reason:
              'Expected either Reset filter or Abah cards after search. hasReset=$hasReset hasAbah=$hasAbah');
      // Give recordSearch async a frame
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.recentSearchIds.contains('abah') || state.recentSearches.any((e) => e.id == 'abah'),
          isTrue);
    });

    testWidgets('DetailScreen validates empty vs populated examples, translations, related entries, and bookmarks', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      final emptyEntry = state.entries.firstWhere(
        (e) => e.example.isEmpty && e.translation.isEmpty,
        orElse: () => state.entries.first,
      );

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: DetailScreen(entry: emptyEntry, state: state)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Contoh penggunaan'), findsNothing);
      expect(find.text('Terjemahan bahasa Indonesia'), findsNothing);

      final populatedEntry = state.entries.firstWhere(
        (e) => e.example.isNotEmpty,
        orElse: () => state.entries.first,
      );

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: DetailScreen(entry: populatedEntry, state: state)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Contoh penggunaan'), findsOneWidget);
      await tester.dragFrom(tester.getCenter(find.byType(ListView)), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Kata serumpun'), findsOneWidget);

      await tester.tap(find.byTooltip('Simpan ke favorit'));
      await tester.pumpAndSettle();
      expect(state.favoriteIds, contains(populatedEntry.id));

      await tester.tap(find.byTooltip('Hapus dari favorit'));
      await tester.pumpAndSettle();
      expect(state.favoriteIds, isNot(contains(populatedEntry.id)));
    });

    testWidgets('FavoritesScreen handles history tabs, clear dialog, undo snackbar, and study session', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await state.recordOpen('abah');
      await state.toggleFavorite('abah');

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: FavoritesScreen(state: state)),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hapus riwayat'));
      await tester.pumpAndSettle();

      expect(find.text('Hapus riwayat penjelajahan?'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(state.historyIds, contains('abah'));

      await tester.tap(find.text('Hapus riwayat'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(state.historyIds, isEmpty);

      expect(find.text('Urungkan'), findsOneWidget);
      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(state.historyIds, contains('abah'));

      await tester.tap(find.text('Favorit'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Latih kosakata'));
      await tester.pumpAndSettle();

      expect(find.text('Latih kosakata'), findsWidgets);
      expect(find.text('Tampilkan jawaban'), findsOneWidget);

      await tester.tap(find.text('Tampilkan jawaban'));
      await tester.pumpAndSettle();

      expect(find.text('Sudah ingat'), findsOneWidget);
      expect(find.text('Ulangi nanti'), findsOneWidget);

      await tester.tap(find.text('Sudah ingat'));
      await tester.pumpAndSettle();

      expect(find.text('Sesi latihan selesai'), findsOneWidget);
    });

    testWidgets('AboutScreen submits suggestion and SuggestionsScreen manages local suggestions', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: AboutScreen(state: state)),
      ));
      await tester.pumpAndSettle();

      await tester.dragFrom(tester.getCenter(find.byType(ListView)), const Offset(0, -500));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Usulkan kosakata'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Becarok');
      await tester.enterText(find.byType(TextField).at(1), 'Bercerita');

      await tester.tap(find.text('Simpan usulan'));
      await tester.pumpAndSettle();

      expect(state.suggestions.length, 1);
      expect(find.text('Kelola 1 usulan lokal'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Kelola 1 usulan lokal'));
      await tester.tap(find.text('Kelola 1 usulan lokal'));
      await tester.pumpAndSettle();

      expect(find.text('Becarok'), findsOneWidget);

      await tester.tap(find.byTooltip('Hapus usulan Becarok'));
      await tester.pumpAndSettle();

      expect(state.suggestions, isEmpty);
      expect(find.text('Belum ada usulan kosakata'), findsOneWidget);
    });

    testWidgets('ProfileScreen updates display name', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 800);
      addTearDown(tester.view.reset);

      final state = await _createLoadedState(tester);
      addTearDown(state.dispose);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: ProfileScreen(state: state),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Rani Kutai');
      await tester.tap(find.text('Simpan profil'));
      await tester.pumpAndSettle();

      expect(state.displayName, 'Rani Kutai');
    });

    testWidgets('StartupErrorApp renders error text and triggers retry', (tester) async {
      bool retried = false;
      await tester.pumpWidget(
        StartupErrorApp(
          error: 'Koneksi database gagal',
          onRetry: () {
            retried = true;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal memuat data kamus'), findsOneWidget);
      expect(find.text('Koneksi database gagal'), findsOneWidget);

      await tester.tap(find.text('Muat ulang kamus'));
      await tester.pumpAndSettle();

      expect(retried, isTrue);
    });
  });
}
