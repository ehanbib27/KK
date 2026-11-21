import 'package:flutter/material.dart';

import '../../state/kamus_state.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.state, this.radius = 20});

  final KamusState state;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final provider = state.profileImageProvider;
    final initial = state.displayName.trim().isEmpty
        ? 'K'
        : state.displayName.trim()[0].toUpperCase();

    return Semantics(
      label: 'Foto profil ${state.displayName}',
      image: provider != null,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: colors.secondaryContainer,
        foregroundImage: provider,
        child: provider == null
            ? Text(
                initial,
                style: TextStyle(
                  color: colors.onSecondaryContainer,
                  fontSize: radius,
                  fontWeight: FontWeight.w700,
                ),
              )
            : null,
      ),
    );
  }
}
