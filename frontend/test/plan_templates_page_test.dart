// „Dodaj szablon" nie jest przyciskiem na dole ekranu: tam w aplikacji siedzi
// zatwierdzenie wyboru i z przyzwyczajenia wciskano go zamiast „Użyj".
// Dodawanie jest pod „+" w pasku i w kafelku na końcu listy.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/widgets/app_bottom_actions.dart';
import 'package:plan_pm/global/widgets/app_button.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/templates/plan_templates_page.dart';

PlanTemplate _template(String id) => PlanTemplate.student(
  id: id,
  plan: const StudentPlan(
    faculty: 'WIiT',
    degreeCourse: 'Informatyka',
    year: 2,
    studyMode: StudyMode.stationary,
    degreeLevel: 'inż',
  ),
);

void main() {
  setUpAll(() => accentColorNotifier = AccentColorNotifier());

  testWidgets('dodawanie jest w pasku i na końcu listy, nie na dole ekranu', (
    tester,
  ) async {
    planTemplatesNotifier.value = PlanTemplatesState(
      templates: [_template('a'), _template('b')],
      activeId: 'a',
    );
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('pl'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PlanTemplatesPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppBottomActions), findsNothing);
    expect(find.widgetWithText(AppButton, 'Dodaj szablon'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(LucideIcons.plus),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Dodaj szablon'), 200);
    expect(find.text('Dodaj szablon'), findsOneWidget);
  });
}
