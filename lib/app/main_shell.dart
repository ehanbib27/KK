import 'package:flutter/material.dart';

import '../core/widgets/common_widgets.dart';
import '../core/widgets/profile_avatar.dart';
import '../features/about/about_screen.dart';
import '../features/category/category_screen.dart';
import '../features/dictionary/dictionary_screen.dart';
import '../features/favorites/favorites_screen.dart';
import '../features/home/home_screen.dart';
import '../features/profile/profile_screen.dart';
import '../state/kamus_state.dart';

// Const destinations — no record allocation per build.
const _destLabels = ['Beranda', 'Kamus', 'Kategori', 'Favorit', 'Tentang'];
const _destIcons = [
  Icons.home_outlined,
  Icons.menu_book_outlined,
  Icons.grid_view_outlined,
  Icons.bookmark_border_rounded,
  Icons.auto_stories_outlined,
];
const _destSelectedIcons = [
  Icons.home_rounded,
  Icons.menu_book_rounded,
  Icons.grid_view_rounded,
  Icons.bookmark_rounded,
  Icons.auto_stories_rounded,
];

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.state});
  final KamusState state;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  String _searchSeed = '';
  String? _categorySeed;
  int _dictionaryRequestId = 0;

  void _search(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      widget.state.recordSearch(trimmed);
    }
    setState(() {
      _categorySeed = null;
      _searchSeed = trimmed;
      _dictionaryRequestId++;
      _selectedIndex = 1;
    });
  }

  void _openCategory(String id) {
    setState(() {
      _categorySeed = id;
      _searchSeed = '';
      _dictionaryRequestId++;
      _selectedIndex = 1;
    });
  }



  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= AppBreakpoints.tablet;
    final extendRail = width >= AppBreakpoints.desktop;

    // Screens wrapped in RepaintBoundary to isolate repaints across tabs.
    final screens = <Widget>[
      RepaintBoundary(
        child: HomeScreen(
          state: state,
          onSearch: _search,
          onOpenDictionary: () => setState(() => _selectedIndex = 1),
          onOpenCategories: () => setState(() => _selectedIndex = 2),
          onOpenCategory: _openCategory,
        ),
      ),
      RepaintBoundary(
        child: DictionaryScreen(
          state: state,
          initialQuery: _searchSeed,
          initialCategory: _categorySeed,
          requestId: _dictionaryRequestId,
        ),
      ),
      RepaintBoundary(child: CategoryScreen(state: state, onOpenCategory: _openCategory)),
      RepaintBoundary(child: FavoritesScreen(state: state, onOpenCategory: _openCategory)),
      RepaintBoundary(child: AboutScreen(state: state)),
    ];

    final content = IndexedStack(index: _selectedIndex, children: screens);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.menu_book_rounded,
                color: colors.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Kamus Bahasa Kutai',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Kata Punya Cerita',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Granular: only rebuilds dark-mode toggle, not whole AppBar.
          ValueListenableBuilder<bool>(
            valueListenable: state.darkModeNotifier,
            builder: (context, dark, _) => IconButton(
              tooltip: dark ? 'Tema terang' : 'Tema gelap',
              onPressed: () => state.setDarkMode(!dark),
              icon: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              tooltip: 'Profil',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => ProfileScreen(state: state)),
              ),
              icon: ProfileAvatar(state: state, radius: 18),
            ),
          ),
        ],
      ),
      body: useRail
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  extended: extendRail,
                  labelType: extendRail ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                  onDestinationSelected: (index) => setState(() => _selectedIndex = index),
                  destinations: [
                    for (var i = 0; i < _destLabels.length; i++)
                      NavigationRailDestination(
                        icon: Icon(_destIcons[i]),
                        selectedIcon: Icon(_destSelectedIcons[i]),
                        label: Text(_destLabels[i]),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(child: content),
              ],
            )
          : content,
      bottomNavigationBar: useRail
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) => setState(() => _selectedIndex = index),
              destinations: [
                for (var i = 0; i < _destLabels.length; i++)
                  NavigationDestination(
                    icon: Icon(_destIcons[i]),
                    selectedIcon: Icon(_destSelectedIcons[i]),
                    label: _destLabels[i],
                  ),
              ],
            ),
    );
  }
}
