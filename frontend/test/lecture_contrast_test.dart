// Ciemne pola na karcie zajęć (szczegóły, notatka) muszą trzymać kontrast
// ≥ 4,5:1 z tekstem karty na KAŻDYM gradiencie z palet — także na iOS, gdzie
// gradient ma 90% krycia i w jasnym motywie prześwituje przez niego białe tło.
// Przy 40% z makiety najjaśniejsze gradienty (miętowy, żółty) dawały ~4,0:1.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/pages/lectures/utils/lecture_utils.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // Tło karty pod polem: kolor gradientu na stronie (iOS: 90% krycia).
  final pages = [Colors.white, Colors.black];

  test('białe pola: biały tekst ≥ 4,5:1 na domyślnych i żywych gradientach', () {
    final box = lectureBoxColor(darkText: false);
    for (final gradient in [...defaultGradients, ...vibrantGradients]) {
      for (final stop in gradient.colors) {
        for (final page in pages) {
          for (final alpha in [1.0, 0.9]) {
            final card = Color.alphaBlend(stop.withValues(alpha: alpha), page);
            final field = Color.alphaBlend(box, card);
            expect(
              _contrast(Colors.white, field),
              greaterThanOrEqualTo(4.5),
              reason: 'gradient $stop, krycie $alpha na $page',
            );
          }
        }
      }
    }
  });

  test('pastel: ciemny tekst na jasnych polach ≥ 4,5:1', () {
    final box = lectureBoxColor(darkText: true);
    for (final gradient in pastelGradients) {
      for (final stop in gradient.colors) {
        final field = Color.alphaBlend(box, stop);
        expect(
          _contrast(Colors.black87, field),
          greaterThanOrEqualTo(4.5),
          reason: 'gradient $stop',
        );
      }
    }
  });
}
