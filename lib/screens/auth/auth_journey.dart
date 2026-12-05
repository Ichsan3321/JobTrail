import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';
import '../../core/theme/app_layout.dart';
import '../../models/recruitment_status.dart';
import '../../widgets/status_chip.dart';
import 'auth_brand.dart';

class AuthJourney extends StatelessWidget {
  const AuthJourney({
    super.key,
    required this.login,
    required this.editorial,
    required this.form,
  });

  final bool login;
  final bool editorial;
  final Widget form;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final split = editorial && constraints.maxWidth >= AppLayout.desktop;
        final gutter = AppLayout.gutter(constraints.maxWidth);
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.symmetric(
            horizontal: gutter,
            vertical: AppSpacing.lg,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 48).clamp(0, double.infinity),
            ),
            child: Align(
              alignment: split ? Alignment.center : Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: split ? AppLayout.maxContent : 520,
                ),
                child: split
                    ? Row(
                        children: [
                          Expanded(child: _JourneyBrand(wide: true)),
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
                          if (login)
                            const _JourneyBrand(wide: false)
                          else
                            const AuthBrand(size: 32, tagline: false),
                          const SizedBox(height: AppSpacing.lg),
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

class _JourneyBrand extends StatelessWidget {
  const _JourneyBrand({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AuthBrand(size: 32, tagline: false),
      SizedBox(height: wide ? AppSpacing.lg : AppSpacing.xs),
      Text(
        wide ? 'Rencanakan langkah kariermu' : 'Jejak kariermu, tercatat',
        style: AppTypography.heading.copyWith(fontSize: wide ? 36 : 24),
      ),
      SizedBox(height: wide ? AppSpacing.lg : AppSpacing.xs),
      Card(
        child: Padding(
          padding: EdgeInsets.all(wide ? AppSpacing.md : AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Cuplikan JobTrail · Contoh lamaran',
                style: AppTypography.caption,
              ),
              const _ExampleAppointment(
                company: 'Nusa Digital',
                detail: 'Agenda · 20 Nov, 10.00 WIB',
                status: RecruitmentStatus.interview,
              ),
              if (wide) ...[
                const Divider(height: 1, color: AppColors.border),
                const _ExampleAppointment(
                  company: 'Studio Reka',
                  detail: 'Product Design Intern · 21 Nov, 13.00 WIB',
                  status: RecruitmentStatus.test,
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

class _ExampleAppointment extends StatelessWidget {
  const _ExampleAppointment({
    required this.company,
    required this.detail,
    required this.status,
  });
  final String company;
  final String detail;
  final RecruitmentStatus status;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 226 ||
            MediaQuery.textScalerOf(context).scale(14) > 20;
        final identity = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(company, style: AppTypography.strong),
            Text(detail, style: AppTypography.caption),
            if (compact)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: StatusChip(status: status, compact: true),
              ),
          ],
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5, right: AppSpacing.xs),
              child: Icon(Icons.circle, size: 8, color: status.foreground),
            ),
            Expanded(child: identity),
            if (!compact) ...[
              const SizedBox(width: AppSpacing.xs),
              StatusChip(status: status, compact: true),
            ],
          ],
        );
      },
    ),
  );
}
