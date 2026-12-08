import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_layout.dart';
import '../../core/theme/app_palette.dart';
import 'auth_brand.dart';

class AuthJourney extends StatelessWidget {
  const AuthJourney({super.key, required this.editorial, required this.form});

  final bool editorial;
  final Widget form;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final split = editorial && constraints.maxWidth >= AppLayout.desktop;
        final gutter = AppLayout.gutter(constraints.maxWidth);
        final palette = AppPalette.of(context);
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.symmetric(
            horizontal: gutter < AppSpacing.lg ? AppSpacing.lg : gutter,
            vertical: AppSpacing.lg,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 2 * AppSpacing.lg).clamp(
                0,
                double.infinity,
              ),
            ),
            child: Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: split ? AppLayout.maxContent : 520,
                ),
                child: split
                    ? Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const AuthBrand(
                                  size: 46,
                                  wordmarkSize: 30,
                                  tagline: false,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Catatan karier personal',
                                  style: palette.typography.body,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xl),
                          SizedBox(
                            width: 420,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: form,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AuthBrand(size: 32, tagline: false),
                          const SizedBox(height: AppSpacing.sm),
                          form,
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
