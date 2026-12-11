import 'package:flutter/material.dart';

// Const map lookup — O(1) hash, no switch branching, const-evaluated.
const Map<String, IconData> _iconMap = {
  'groups': Icons.groups_rounded,
  'diversity_3': Icons.groups_rounded,
  'water': Icons.water_drop_outlined,
  'directions_run': Icons.directions_run_rounded,
  'temple_buddhist': Icons.temple_buddhist_outlined,
  'restaurant': Icons.restaurant_outlined,
  'skillet': Icons.restaurant_outlined,
  'pets': Icons.pets_outlined,
  'landscape': Icons.landscape_outlined,
  'chat_bubble': Icons.chat_bubble_outline_rounded,
};

IconData categoryIcon(String name) => _iconMap[name] ?? Icons.menu_book_rounded;
