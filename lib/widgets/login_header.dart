import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_text_styles.dart';

/// Bagian atas halaman: logo, badge kategori (opsional), judul, dan subjudul.
class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key, this.showCategoryChips = true});

  /// Halaman Masuk menampilkan chip kategori; halaman Daftar tidak (sesuai desain Figma).
  final bool showCategoryChips;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _AppLogo(),
        const SizedBox(height: AppSpacing.lg),
        if (showCategoryChips) ...[
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              _CategoryChip(
                label: 'Magang',
                background: AppColors.badgeBlueBg,
                foreground: AppColors.primary,
                showDot: true,
              ),
              _CategoryChip(
                label: 'Part-Time',
                background: AppColors.badgeBlueBg,
                foreground: AppColors.badgeBlueText,
              ),
              _CategoryChip(
                label: 'Freelance',
                background: AppColors.badgeTealBg,
                foreground: AppColors.badgeTealText,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          'Selamat Datang di JobConnect',
          textAlign: TextAlign.center,
          style: AppTextStyles.heading,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Temukan peluang kerja yang sesuai denganmu',
          textAlign: TextAlign.center,
          style: AppTextStyles.subtitle,
        ),
      ],
    );
  }
}

class _AppLogo extends StatelessWidget {
  const _AppLogo();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo/logo.png',
      height: 96,
      fit: BoxFit.contain,
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.background,
    required this.foreground,
    this.showDot = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: foreground, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(label, style: AppTextStyles.badge.copyWith(color: foreground)),
        ],
      ),
    );
  }
}
