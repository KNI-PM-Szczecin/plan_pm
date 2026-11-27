// Okrągły przycisk z samą ikoną (makiety 2c, 9b, 10f): strzałki tygodnia,
// „Anuluj"/„Zapisz" w arkuszu notatki, X na karcie szablonu. Płaskie kółko
// na tle [AppColor.fillTertiary] (albo [color]); feedback dotyku z
// [AppPressable]. Mniejsze niż 44 pt dostaje pełne pole dotyku
// ([AppTapTarget]). Etykieta [label] jest dla czytników ekranu.
//
// Przyciski paska nawigacji (wstecz, menu) to [AppNavButton] — na iOS
// natywne szkło; ten jest dla przycisków w treści i w arkuszach.
import 'package:flutter/material.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/widgets/app_pressable.dart';
import 'package:plan_pm/global/widgets/app_tap_target.dart';

class AppCircleButton extends StatelessWidget {
  const AppCircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 44,
    this.iconSize = 20,
    this.color,
    this.iconColor,
  });

  final IconData icon;
  final String label;

  /// `null` = nieaktywny: szare kółko, wyszarzona ikona, bez reakcji.
  final VoidCallback? onTap;
  final double size;
  final double iconSize;

  /// Tło aktywnego przycisku; domyślnie [AppColor.fillTertiary].
  final Color? color;

  /// Ikona aktywnego przycisku; domyślnie [AppColor.onBackground].
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final Widget button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: AppPressable(
        color: enabled
            ? (color ?? AppColor.fillTertiary)
            : AppColor.fillTertiary,
        shape: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            icon,
            size: iconSize,
            color: enabled
                ? (iconColor ?? AppColor.onBackground)
                : AppColor.labelTertiary,
          ),
        ),
      ),
    );
    if (size >= AppTapTarget.minSize) return button;
    return AppTapTarget(onTap: onTap, child: button);
  }
}
