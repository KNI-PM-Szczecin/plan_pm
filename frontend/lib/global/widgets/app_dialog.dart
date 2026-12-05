// Jeden wzór alertu w całej aplikacji (makiety 1a, 5b, 7b, 9c, 10g, 10i):
// karta na przyciemnionym tle, ikona w kolorowym kółku, tytuł, opis,
// opcjonalna własna treść (np. lista zmian w „Co nowego") i przyciski —
// główny oraz opcjonalny drugi pod nim, oba na pełną szerokość.
//
// Kolor kółka niesie typ komunikatu (info / ostrzeżenie / aktualizacja /
// akcja niszcząca), bez gradientów. Karta odstaje od ekranu: jaśniejsze tło
// w ciemnym motywie ([AppColor.groupedSurfaceElevated]), obwódka i cień.
import 'package:flutter/material.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/widgets/app_button.dart';

/// Pokazuje alert z [builder] (zwykle [AppDialog]) z przyciemnieniem
/// [AppColor.overlay] i animacją wejścia wspólną dla wszystkich alertów.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = false,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: AppColor.overlay,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) => builder(context),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Potwierdzenie akcji niszczącej (usunięcie, odrzucenie zmian): czerwony
/// przycisk główny [confirmLabel] i szary [cancelLabel] pod nim.
/// Zwraca `true` tylko po potwierdzeniu.
Future<bool> showAppConfirmDialog({
  required BuildContext context,
  required IconData icon,
  required Color iconColor,
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (context) => AppDialog(
      icon: icon,
      iconColor: iconColor,
      title: title,
      message: message,
      primaryLabel: confirmLabel,
      primaryVariant: AppButtonVariant.destructive,
      onPrimary: () => Navigator.of(context).pop(true),
      secondaryLabel: cancelLabel,
      onSecondary: () => Navigator.of(context).pop(false),
    ),
  );
  return confirmed ?? false;
}

class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.message,
    this.content,
    required this.primaryLabel,
    this.primaryVariant = AppButtonVariant.filled,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? message;
  final Widget? content;
  final String primaryLabel;

  /// [AppButtonVariant.destructive] dla akcji niszczącej.
  final AppButtonVariant primaryVariant;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  static const double radius = 34;

  static const List<BoxShadow> _shadow = [
    BoxShadow(color: Color(0x80000000), offset: Offset(0, 24), blurRadius: 60),
    BoxShadow(color: Color(0x4D000000), offset: Offset(0, 2), blurRadius: 10),
  ];

  @override
  Widget build(BuildContext context) {
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: AppColor.separator),
    );
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: DecoratedBox(
              decoration: ShapeDecoration(shape: shape, shadows: _shadow),
              child: Material(
                color: AppColor.groupedSurfaceElevated,
                shape: shape,
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: iconColor,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  icon,
                                  size: 28,
                                  color: Colors.white,
                                ),
                              ),
                              Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyle.headline.copyWith(
                                    color: AppColor.onSurface,
                                  ),
                                ),
                              ),
                              if (message != null)
                                Text(
                                  message!,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyle.subheadline.copyWith(
                                    color: AppColor.labelSecondary,
                                  ),
                                ),
                              if (content != null)
                                Padding(
                                  // Pod opisem treść odsunięta; bez opisu (np.
                                  // „Co nowego" z numerem wersji w treści)
                                  // przylega do tytułu.
                                  padding: EdgeInsets.only(
                                    top: message != null ? 12 : 0,
                                  ),
                                  child: content,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      AppButton(
                        label: primaryLabel,
                        variant: primaryVariant,
                        onPressed: onPrimary,
                      ),
                      if (secondaryLabel != null) ...[
                        const SizedBox(height: 8),
                        AppButton(
                          label: secondaryLabel!,
                          variant: AppButtonVariant.gray,
                          onPressed: onSecondary ?? () {},
                        ),
                      ],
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
