// Liczebniki w nagłówku listy zajęć: polski ma trzy formy („2 zajęcia",
// „5 zajęć", „22 zajęcia") — bez odmiany było „20 zajęcia".
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/l10n/app_localizations.dart';

void main() {
  test('polski licznik zajęć odmienia się przez liczbę', () {
    final pl = lookupAppLocalizations(const Locale('pl'));
    expect(pl.lectureLength(1), '1 zajęcia');
    expect(pl.lectureLength(3), '3 zajęcia');
    expect(pl.lectureLength(5), '5 zajęć');
    expect(pl.lectureLength(20), '20 zajęć');
    expect(pl.lectureLength(22), '22 zajęcia');
  });

  test('ukraiński i angielski licznik zajęć', () {
    final uk = lookupAppLocalizations(const Locale('uk'));
    expect(uk.lectureLength(5), '5 занять');
    expect(uk.lectureLength(22), '22 заняття');
    final en = lookupAppLocalizations(const Locale('en'));
    expect(en.lectureLength(1), '1 lecture');
    expect(en.lectureLength(20), '20 lectures');
  });
}
