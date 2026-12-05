// Ekran szablonów działa jak inne ekrany wyboru: tapnięcie karty ją
// zaznacza, a na dole jest „Zatwierdź". „Dodaj szablon" nie siedzi na dole
// (z przyzwyczajenia wciska się tam zatwierdzenie) — jest pod „+" w pasku
// i w kafelku na końcu listy. „Edytuj" pomija wybór roli.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/widgets/app_bottom_actions.dart';
import 'package:plan_pm/global/widgets/app_button.dart';
import 'package:plan_pm/global/widgets/app_radio_indicator.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/templates/plan_templates_page.dart';
import 'package:plan_pm/pages/welcome/group_selection_page.dart';
import 'package:plan_pm/pages/welcome/input_page.dart';
import 'package:plan_pm/pages/welcome/role_selection_page.dart';

PlanTemplate _template(String id, String course) => PlanTemplate.student(
  id: id,
  plan: StudentPlan(
    faculty: 'WIiT',
    degreeCourse: course,
    year: 2,
    studyMode: StudyMode.stationary,
    degreeLevel: 'inż',
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('pl'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(context, PlanTemplatesPage.route()),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

bool _selected(WidgetTester tester, String course) => tester
    .widget<AppRadioIndicator>(
      find.descendant(
        of: find
            .ancestor(
              of: find.textContaining(course),
              matching: find.byType(Semantics),
            )
            .first,
        matching: find.byType(AppRadioIndicator),
      ),
    )
    .selected;

void main() {
  setUpAll(() => accentColorNotifier = AccentColorNotifier());

  setUp(() {
    planTemplatesNotifier.value = PlanTemplatesState(
      templates: [_template('a', 'Informatyka'), _template('b', 'Nawigacja')],
      activeId: 'a',
    );
  });

  testWidgets('na dole jest „Zatwierdź", dodawanie w pasku i na końcu listy', (
    tester,
  ) async {
    await _open(tester);

    final bottom = find.byType(AppBottomActions);
    expect(
      find.descendant(of: bottom, matching: find.text('Zatwierdź')),
      findsOneWidget,
    );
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

  testWidgets('tapnięcie karty ją zaznacza, aktywny zostaje aktywny', (
    tester,
  ) async {
    await _open(tester);
    expect(_selected(tester, 'Informatyka'), isTrue);
    expect(_selected(tester, 'Nawigacja'), isFalse);

    await tester.tap(find.textContaining('Nawigacja'));
    await tester.pumpAndSettle();

    expect(_selected(tester, 'Informatyka'), isFalse);
    expect(_selected(tester, 'Nawigacja'), isTrue);
    expect(planTemplatesNotifier.value.activeId, 'a');
  });

  testWidgets('„Zatwierdź" przy aktywnym wraca bez przełączania', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text('Zatwierdź'));
    await tester.pumpAndSettle();

    expect(find.byType(PlanTemplatesPage), findsNothing);
    expect(planTemplatesNotifier.value.activeId, 'a');
  });

  testWidgets('„Edytuj" studenta: od razu grupy, wstecz do kierunku', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text('Edytuj').first);
    await tester.pumpAndSettle();

    expect(find.byType(GroupSelectionPage), findsOneWidget);
    expect(find.byType(RoleSelectionPage), findsNothing);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(InputPage), findsOneWidget);
    expect(find.byType(RoleSelectionPage), findsNothing);
  });
}
