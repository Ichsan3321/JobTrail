import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import 'auth_brand.dart';

/// A session-resolution surface. The auth gate owns its lifetime.
class SessionSplash extends StatelessWidget {
  const SessionSplash({super.key, this.status = 'Memeriksa sesi'});

  final String status;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthBrand(size: 32, tagline: false),
                const SizedBox(height: AppSpacing.sm),
                const Divider(color: AppColors.primary, thickness: 1),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Langkah kariermu',
                  style: AppTypography.heading.copyWith(fontSize: 36),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'Lamaran dan jadwal seleksi dalam satu tempat.',
                  style: AppTypography.caption,
                ),
                const SizedBox(height: AppSpacing.md),
                const ExcludeSemantics(
                  child: Row(
                    children: [
                      Icon(Icons.circle, size: 8, color: AppColors.mintDark),
                      SizedBox(width: AppSpacing.xs),
                      Expanded(child: Divider(color: AppColors.primary)),
                      SizedBox(width: AppSpacing.xs),
                      Icon(Icons.circle, size: 8, color: AppColors.peach),
                    ],
                  ),
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(status, style: AppTypography.caption),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
