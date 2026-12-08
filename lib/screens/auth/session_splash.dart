import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import 'auth_brand.dart';

/// A session-resolution surface. The auth gate owns its lifetime.
class SessionSplash extends StatelessWidget {
  const SessionSplash({super.key, this.status = 'Memeriksa sesi'});

  final String status;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                minHeight: constraints.maxHeight,
              ),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 48),
                  child: Column(
                    children: [
                      const Spacer(flex: 4),
                      const AuthBrand(
                        size: 46,
                        wordmarkSize: 30,
                        tagline: false,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Catatan karier personal',
                        textAlign: TextAlign.center,
                        style: palette.typography.caption,
                      ),
                      const Spacer(flex: 5),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          status,
                          textAlign: TextAlign.center,
                          style: palette.typography.cardTitle,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      ExcludeSemantics(
                        child: AppMotion.reduce(context)
                            ? Icon(
                                Icons.hourglass_empty,
                                size: 24,
                                color: palette.primary,
                              )
                            : SizedBox.square(
                                dimension: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.primary,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
