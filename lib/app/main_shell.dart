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

  static const _destinations = [
    (
      label: 'Beranda',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    (
      label: 'Kamus',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    (
      label: 'Kategori',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
    (
      label: 'Favorit',
      icon: Icons.bookmark_border_rounded,
      selectedIcon: Icons.bookmark_rounded,
    ),
    (
      label: 'Tentang',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final colors = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= AppBreakpoints.tablet;
    final extendRail = width >= AppBreakpoints.desktop;

    final screens = <Widget>[
      HomeScreen(
        state: state,
        onSearch: _search,
        onOpenDictionary: () => setState(() => _selectedIndex = 1),
        onOpenCategories: () => setState(() => _selectedIndex = 2),
        onOpenCategory: _openCategory,
      ),
      DictionaryScreen(
        state: state,
        initialQuery: _searchSeed,
        initialCategory: _categorySeed,
        requestId: _dictionaryRequestId,
      ),
      CategoryScreen(state: state, onOpenCategory: _openCategory),
      FavoritesScreen(state: state, onOpenCategory: _openCategory),
      AboutScreen(state: state),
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
                    'Kamus Kutai',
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
          ListenableBuilder(
            listenable: state,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: state.isDarkMode ? 'Tema terang' : 'Tema gelap',
                  onPressed: () => state.setDarkMode(!state.isDarkMode),
                  icon: Icon(
                    state.isDarkMode
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: IconButton(
                    tooltip: 'Profil',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProfileScreen(state: state),
                      ),
                    ),
                    icon: ProfileAvatar(state: state, radius: 18),
                  ),
                ),
              ],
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
                  labelType: extendRail
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedIndex = index),
                  destinations: [
                    for (final item in _destinations)
                      NavigationRailDestination(
                        icon: Icon(item.icon),
                        selectedIcon: Icon(item.selectedIcon),
                        label: Text(item.label),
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
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              destinations: [
                for (final item in _destinations)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: item.label,
                  ),
              ],
            ),
    );
  }
}
