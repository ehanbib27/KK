import 'package:flutter/material.dart';

IconData categoryIcon(String name) {
  switch (name) {
    case 'groups':
    case 'diversity_3':
      return Icons.groups_rounded;
    case 'water':
      return Icons.water_drop_outlined;
    case 'directions_run':
      return Icons.directions_run_rounded;
    case 'temple_buddhist':
      return Icons.temple_buddhist_outlined;
    case 'restaurant':
    case 'skillet':
      return Icons.restaurant_outlined;
    case 'pets':
      return Icons.pets_outlined;
    case 'landscape':
      return Icons.landscape_outlined;
    case 'chat_bubble':
      return Icons.chat_bubble_outline_rounded;
    default:
      return Icons.menu_book_rounded;
  }
}
