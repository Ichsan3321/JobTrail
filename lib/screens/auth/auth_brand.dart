import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';

/// Official Figma mark (172:1877), rasterized without altering its SVG layers.
class AuthBrand extends StatelessWidget {
  const AuthBrand({super.key, this.size = 46, this.wordmark = true});
  final double size;
  final bool wordmark;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        label: 'JobTrail',
        image: true,
        child: SizedBox.square(
          dimension: size,
          child: Image.asset(
            'assets/home/auth-official-mark.png',
            excludeFromSemantics: true,
            fit: BoxFit.contain,
          ),
        ),
      ),
      if (wordmark) ...[
        const SizedBox(width: 11),
        const Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('JobTrail', style: AppTypography.heading),
              Text('Your career, on track.', style: AppTypography.caption),
            ],
          ),
        ),
      ],
    ],
  );
}
