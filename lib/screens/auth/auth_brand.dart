import 'package:flutter/material.dart';

/// Official Figma mark (172:1877), rasterized without altering its SVG layers.
class AuthBrand extends StatelessWidget {
  const AuthBrand({
    super.key,
    this.size = 46,
    this.wordmark = true,
    this.tagline = true,
  });
  final double size;
  final bool wordmark;
  final bool tagline;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        label: wordmark ? null : 'JobTrail',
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
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'JobTrail',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              if (tagline)
                const Text(
                  'Your career, on track.',
                  style: TextStyle(fontSize: 10),
                ),
            ],
          ),
        ),
      ],
    ],
  );
}
