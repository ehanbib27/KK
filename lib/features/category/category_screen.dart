import 'package:flutter/material.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/category_item.dart';
import '../../state/kamus_state.dart';
import 'widgets/category_card.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({
    super.key,
    required this.state,
    required this.onOpenCategory,
  });

  final KamusState state;
  final ValueChanged<String> onOpenCategory;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _sortByCount = false;

  // Memoized filtered result to avoid recomputing on every build.
  List<CategoryItem> _filteredCache = const [];
  String _lastQuery = '';
  bool _lastSort = false;
  int _lastVersion = -1;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final q = _searchController.text.trim().toLowerCase();
      if (q == _searchQuery) return; // avoid rebuild if same after trim
      setState(() => _searchQuery = q);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _countFor(String categoryId) {
    return widget.state.countForCategory(categoryId);
  }

  List<CategoryItem> _computeFiltered() {
    final state = widget.state;
    final version = state.dataVersion;
    if (_searchQuery == _lastQuery &&
        _sortByCount == _lastSort &&
        version == _lastVersion &&
        _filteredCache.isNotEmpty) {
      return _filteredCache;
    }
    final cats = state.categories; // already unmodifiable, no copy
    List<CategoryItem> filtered;
    if (_searchQuery.isEmpty) {
      filtered = List<CategoryItem>.from(cats);
    } else {
      final q = _searchQuery;
      filtered = cats.where((cat) {
        return cat.name.toLowerCase().contains(q) ||
            cat.description.toLowerCase().contains(q);
      }).toList();
    }
    filtered.sort((a, b) {
      if (_sortByCount) {
        final cmp = _countFor(b.id).compareTo(_countFor(a.id));
        if (cmp != 0) return cmp;
      }
      return a.name.compareTo(b.name);
    });
    _filteredCache = filtered;
    _lastQuery = _searchQuery;
    _lastSort = _sortByCount;
    _lastVersion = version;
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, child) {
        final filtered = _computeFiltered();

        return ResponsiveContent(
          maxWidth: 920,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              const PageIntro(
                eyebrow: 'Khazanah bahasa',
                title: 'Jelajahi kategori',
                subtitle: 'Pilih rumpun tema untuk menelusuri kosakata Kutai.',
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: 'Cari kategori',
                  hintText: 'Cari rumpun tema kata...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          tooltip: 'Hapus pencarian',
                          onPressed: () {
                            _searchController.clear();
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _sortByCount = !_sortByCount;
                      });
                    },
                    icon: const Icon(Icons.swap_vert_rounded, size: 18),
                    label: Text(_sortByCount ? 'Urut: Terbanyak' : 'Urut: Nama'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (filtered.isEmpty)
                EmptyState(
                  title: 'Tidak ada rumpun ditemukan',
                  message: 'Coba kata kunci lain atau hapus pencarian.',
                  icon: Icons.folder_open_rounded,
                  actionLabel: 'Hapus pencarian',
                  onAction: () {
                    _searchController.clear();
                  },
                )
              else
                RepaintBoundary(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final maxWidth = constraints.maxWidth;
                      final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                      final singleColumn = maxWidth < 520 || textScale >= 1.5;
                      final columns = singleColumn ? 1 : (maxWidth >= 820 ? 3 : 2);

                      final listChildren = <Widget>[];

                      if (filtered.length > 1 && _searchQuery.isEmpty) {
                        final featuredCat = filtered.first;
                        listChildren.add(
                          RepaintBoundary(
                            child: CategoryCard(
                              category: featuredCat,
                              count: _countFor(featuredCat.id),
                              onTap: () => widget.onOpenCategory(featuredCat.id),
                              featured: true,
                            ),
                          ),
                        );
                        listChildren.add(const SizedBox(height: 12));
                      }

                      final remaining = filtered.length > 1 && _searchQuery.isEmpty
                          ? filtered.sublist(1)
                          : filtered;

                      for (int i = 0; i < remaining.length; i += columns) {
                        final rowItems = <Widget>[];
                        for (int j = 0; j < columns; j++) {
                          if (i + j < remaining.length) {
                            final cat = remaining[i + j];
                            rowItems.add(
                              Expanded(
                                child: RepaintBoundary(
                                  child: CategoryCard(
                                    category: cat,
                                    count: _countFor(cat.id),
                                    onTap: () => widget.onOpenCategory(cat.id),
                                    featured: false,
                                  ),
                                ),
                              ),
                            );
                          } else {
                            rowItems.add(const Expanded(child: SizedBox.shrink()));
                          }
                          if (j < columns - 1) {
                            rowItems.add(const SizedBox(width: 12));
                          }
                        }

                        listChildren.add(
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: rowItems,
                            ),
                          ),
                        );
                        if (i + columns < remaining.length) {
                          listChildren.add(const SizedBox(height: 12));
                        }
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: listChildren,
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
