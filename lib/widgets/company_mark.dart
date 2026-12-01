import 'package:flutter/material.dart';

import '../core/constants/app_tokens.dart';

/// A text mark used when an application does not have a company logo.
class CompanyMark extends StatelessWidget {
  const CompanyMark(this.company, {super.key});

  final String company;

  @override
  Widget build(BuildContext context) {
    final initials = company
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return ExcludeSemantics(
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            initials,
            style: AppTypography.label.copyWith(color: AppColors.primaryDark),
          ),
        ),
      ),
    );
  }
}
