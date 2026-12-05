// Minimalne pole dotyku 44×44 pt dla przycisków, które widać mniejsze
// (strzałki tygodnia 36, X na karcie szablonu 28, pigułka „Szablony" 30).
// Widoczny przycisk zostaje w środku i obsługuje tapnięcia sam (z własnym
// feedbackiem); margines wokół niego przekazuje tapnięcie do [onTap].
// W arenie gestów głębszy rozpoznawacz (przycisk) wygrywa, więc tapnięcie
// w sam przycisk nie odpala [onTap] drugi raz.
import 'package:flutter/material.dart';

class AppTapTarget extends StatelessWidget {
  const AppTapTarget({super.key, required this.onTap, required this.child});

  static const double minSize = 44;

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      excludeFromSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: minSize,
          minHeight: minSize,
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: child),
      ),
    );
  }
}
