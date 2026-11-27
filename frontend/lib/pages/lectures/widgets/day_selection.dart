// Nagłówek planu zajęć (makieta 2c) pod paskiem tytułu: data wybranego dnia
// (podtytuł pod „Zajęcia") i pigułka z dniami tygodnia (skrót + numer).
// Strzałki tygodnia stoją w pasku tytułu, na wysokości tytułu ([WeekButtons]).
// Stan wybranego dnia trzyma [LecturesDateController]; reaguje on też na
// zmianę trybu 7-dniowego. Karty zajęć ([Lecture]) są poza tym widżetem.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/utils/extensions.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/widgets/app_pressable.dart';
import 'package:plan_pm/global/widgets/app_tap_target.dart';
import 'package:plan_pm/pages/lectures/utils/lecture_utils.dart';
import 'package:plan_pm/pages/lectures/utils/lectures_date_controller.dart';
import 'package:plan_pm/l10n/app_localizations.dart';

class DaySelection extends StatelessWidget {
  const DaySelection({super.key, required this.controller});

  final LecturesDateController controller;

  /// Lewa krawędź tytułu w pasku: przycisk menu 44 pt + 12 pt odstępu.
  /// Data stoi pod tytułem, więc zaczyna się w tym samym miejscu.
  static const double _titleInset = 44 + 12;

  static const _animationDuration = Duration(milliseconds: 260);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    daysShort = [
      l10n.daysShortMon,
      l10n.daysShortTue,
      l10n.daysShortWed,
      l10n.daysShortThu,
      l10n.daysShortFri,
      l10n.daysShortSat,
      l10n.daysShortSun,
    ];

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final currentDate = controller.currentDate;
        // „Środa, 7 października" — wzorzec intl dla języka aplikacji (odmiana
        // miesiąca i kolejność dzień/miesiąc zależą od locale).
        final dateLabel = DateFormat.MMMMEEEEd(
          Localizations.localeOf(context).toLanguageTag(),
        ).format(currentDate).toCapitalizedFirst;
        // Klucz tygodnia (poniedziałek) — zmienia się tylko przy zmianie tygodnia.
        final weekKey = ValueKey(DateUtils.dateOnly(controller.dateOfDay(0)));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: _titleInset),
              child: AnimatedSwitcher(
                duration: _animationDuration,
                layoutBuilder: _leftAlignedLayout,
                child: KeyedSubtree(
                  key: ValueKey(dateLabel),
                  child: Text(
                    key: const ValueKey('daySelectionDate'),
                    dateLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.subheadline.copyWith(
                      color: AppColor.labelSecondary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(2),
              decoration: ShapeDecoration(
                color: AppColor.fillTertiary,
                shape: const StadiumBorder(),
              ),
              // Zmiana tygodnia: stare dni wyjeżdżają w stronę przeciwną do
              // strzałki, nowe wjeżdżają z jej strony. Wybór dnia w obrębie
              // tygodnia nie zmienia klucza, więc animuje się tylko podświetlenie.
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(100),
                child: AnimatedSwitcher(
                  duration: _animationDuration,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) =>
                      _slide(child, animation, weekKey),
                  child: Row(
                    key: weekKey,
                    children: [
                      for (final index in controller.visibleDays)
                        Expanded(
                          child: _DayCell(
                            // Jak przed redesignem: każdy dzień ma własny
                            // gradient, a styl „Jednokolorowe" zostaje przy
                            // kolorze akcentu.
                            gradient:
                                eventColorStyleNotifier.value ==
                                    EventColorStyle.monochrome
                                ? LinearGradient(
                                    colors: [AppColor.primary, AppColor.primary],
                                  )
                                : softHorizontalGradients[index],
                            short: daysShort[index],
                            day: controller.dateOfDay(index).day,
                            selected: index == controller.selectedDay,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              controller.selectDay(index);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Przesunięcie + przenikanie w kierunku ostatniej zmiany: nowy tydzień
  /// wjeżdża z jednej strony, stary wyjeżdża w drugą ([AnimatedSwitcher]
  /// odtwarza animację wstecz dla wychodzącego, więc znak zależy od tego,
  /// który to).
  Widget _slide(Widget child, Animation<double> animation, Key currentKey) {
    final incoming = child.key == currentKey;
    final dx = (incoming ? controller.direction : -controller.direction) * 0.35;
    return SlideTransition(
      position: Tween(
        begin: Offset(dx, 0),
        end: Offset.zero,
      ).animate(animation),
      child: FadeTransition(opacity: animation, child: child),
    );
  }

  static Widget _leftAlignedLayout(Widget? current, List<Widget> previous) =>
      Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]);
}

/// Strzałki poprzedni/następny tydzień — w pasku tytułu zakładki Zajęcia,
/// na wysokości tytułu (makieta 2c).
class WeekButtons extends StatelessWidget {
  const WeekButtons({super.key, required this.controller});

  final LecturesDateController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Pola dotyku 44 pt stykają się, więc między widocznymi kółkami 36 pt
    // zostaje 8 pt, jak w makiecie.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WeekButton(
          icon: LucideIcons.chevronLeft,
          label: l10n.previousWeek,
          onTap: () {
            HapticFeedback.selectionClick();
            controller.previousWeek();
          },
        ),
        _WeekButton(
          icon: LucideIcons.chevronRight,
          label: l10n.nextWeek,
          onTap: () {
            HapticFeedback.selectionClick();
            controller.nextWeek();
          },
        ),
      ],
    );
  }
}

/// Okrągły przycisk tygodnia: szare tło, chevron w akcencie. Widać 36 pt,
/// pole dotyku ma 44 pt ([AppTapTarget]).
class _WeekButton extends StatelessWidget {
  const _WeekButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppTapTarget(
      onTap: onTap,
      child: Semantics(
        button: true,
        label: label,
        child: AppPressable(
          color: AppColor.fillTertiary,
          shape: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 36,
            child: Icon(icon, size: 20, color: AppColor.primary),
          ),
        ),
      ),
    );
  }
}

/// Dzień w pigułce: skrót nad numerem. Wybrany dostaje gradient swojego dnia
/// tygodnia i biały tekst.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.gradient,
    required this.short,
    required this.day,
    required this.selected,
    required this.onTap,
  });

  final Gradient gradient;
  final String short;
  final int day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AppPressable(
        shape: const StadiumBorder(),
        onTap: selected ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: ShapeDecoration(
            gradient: selected ? gradient : null,
            shape: const StadiumBorder(),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                short,
                style: AppTextStyle.caption1.copyWith(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.85)
                      : AppColor.labelSecondary,
                ),
              ),
              Text(
                '$day',
                style: AppTextStyle.subheadlineEmphasized.copyWith(
                  color: selected ? Colors.white : AppColor.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
