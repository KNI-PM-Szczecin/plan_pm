// Menu boczne: skrót do organizacji roku akademickiego — wiersz jest w każdym
// języku, woła swój callback (a nie sąsiedni skrót), a jego adres to stałe
// przekierowanie ze strony uczelni, nie plik z danego roku.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/utils/external_links.dart';
import 'package:plan_pm/global/widgets/sidebar.dart';
import 'package:plan_pm/l10n/app_localizations.dart';

void main() {
  setUpAll(() {
    accentColorNotifier = AccentColorNotifier();
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('organizacja roku (${locale.languageCode}): tapnięcie woła '
        'tylko swój callback', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          home: Scaffold(
            body: Sidebar(
              onPeTap: () => tapped.add('pe'),
              onStudentIdTap: () => tapped.add('id'),
              onNotesTap: () => tapped.add('notes'),
              onVirtualUniversityTap: () => tapped.add('wu'),
              onAcademicYearTap: () => tapped.add('year'),
              onFeedbackTap: () => tapped.add('feedback'),
              onSettingsTap: () => tapped.add('settings'),
              onWhatsNewTap: () => tapped.add('new'),
            ),
          ),
        ),
      );

      final l10n = AppLocalizations.of(tester.element(find.byType(Sidebar)))!;
      final row = find.text(l10n.academicYearPageTitle);
      expect(row, findsOneWidget);

      await tester.tap(row);
      await tester.pump();
      expect(tapped, ['year']);
      expect(tester.takeException(), isNull);
    });
  }

  test('adres organizacji roku nie wskazuje pliku z konkretnego roku', () {
    final uri = Uri.parse(ExternalLinks.academicYear);
    expect(uri.scheme, 'https');
    expect(uri.host, 'pm.szczecin.pl');
    expect(uri.path, '/pl/studenci/plany-zajec/org');
    expect(ExternalLinks.academicYear, isNot(matches(RegExp(r'20\d\d'))));
  });
}
