// Ciemne pole w rozwiniętej karcie [Lecture] ([LectureInfoBox]: etykieta
// wersalikami + wiersze) i jego wiersz ([DescriptionItem]: okrągła ikona 36 pt,
// podpis i wartość). Tekst w polu jest w pełni w kolorze tekstu karty, bez
// przezroczystości — pole trzyma kontrast ≥ 4,5:1 także na jasnych gradientach.
import 'package:flutter/material.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/widgets/app_pressable.dart';

class LectureInfoBox extends StatelessWidget {
  const LectureInfoBox({
    super.key,
    required this.color,
    required this.textColor,
    required this.title,
    this.trailing,
    this.onTap,
    required this.children,
  });

  final Color color;
  final Color textColor;

  /// Etykieta pola, np. „Dodatkowe informacje" (wersalikami).
  final String title;

  /// Akcja po prawej w nagłówku pola (np. „Edytuj").
  final Widget? trailing;

  /// Całe pole jako jeden przycisk (np. „Moja notatka" otwiera edytor).
  final VoidCallback? onTap;
  final List<Widget> children;

  static const ShapeBorder shape = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );

  @override
  Widget build(BuildContext context) {
    final content = Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: AppTextStyle.caption1Emphasized.copyWith(
                        color: textColor,
                        letterSpacing: 12 * 0.06,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            ...children,
          ],
        ),
      );
    if (onTap == null) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: color, shape: shape),
        child: content,
      );
    }
    return Semantics(
      button: true,
      child: AppPressable(color: color, shape: shape, onTap: onTap, child: content),
    );
  }
}

class DescriptionItem extends StatelessWidget {
  const DescriptionItem({
    super.key,
    required this.icon,
    required this.color,
    required this.name,
    required this.content,
    required this.textColor,
    this.iconColor = Colors.white,
  });

  final IconData icon;

  /// Kolor kółka ikony.
  final Color color;

  /// Kolor samej ikony — czarny na żółtym kółku.
  final Color iconColor;
  final String name;
  final String content;

  /// Kolor tekstu karty — biały albo ciemny na pastelu.
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTextStyle.footnote.copyWith(color: textColor),
                ),
                Text(
                  content,
                  style: AppTextStyle.subheadlineEmphasized.copyWith(
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
