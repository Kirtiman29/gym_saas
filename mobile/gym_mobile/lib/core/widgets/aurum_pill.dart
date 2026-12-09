import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum PillStyle { gold, emerald, neutral, crimson, cyan }

/// 9999px Capsule pill badge for metric tags and filter chips
class AurumPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final PillStyle style;
  final bool isSelected;
  final VoidCallback? onTap;

  const AurumPill({
    super.key,
    required this.label,
    this.icon,
    this.style = PillStyle.neutral,
    this.isSelected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color textColor;
    Color bgColor;
    Color borderColor;

    switch (style) {
      case PillStyle.gold:
        textColor = AppColors.gold;
        bgColor = isSelected ? AppColors.gold : AppColors.goldContainer;
        borderColor = isSelected ? AppColors.gold : AppColors.borderGold;
        if (isSelected) textColor = AppColors.canvas;
        break;
      case PillStyle.emerald:
        textColor = AppColors.emeraldBright;
        bgColor = isSelected ? AppColors.emerald : AppColors.emeraldContainer;
        borderColor = AppColors.emerald;
        if (isSelected) textColor = AppColors.canvas;
        break;
      case PillStyle.crimson:
        textColor = AppColors.crimson;
        bgColor = AppColors.crimsonContainer;
        borderColor = AppColors.crimson;
        break;
      case PillStyle.cyan:
        textColor = AppColors.cyanWater;
        bgColor = AppColors.cyanContainer;
        borderColor = AppColors.cyanWater;
        break;
      case PillStyle.neutral:
        textColor = isSelected ? AppColors.gold : AppColors.textSecondary;
        bgColor = isSelected ? AppColors.goldContainer : AppColors.cardHigh;
        borderColor = isSelected ? AppColors.gold : AppColors.cardBorder;
        break;
    }

    Widget content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSm.copyWith(
                color: textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: content,
      );
    }

    return content;
  }
}
