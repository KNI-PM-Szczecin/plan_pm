// Szablony planu a przepływ wyboru planu (rola → studia → grupy albo
// wykładowca). Ten sam przepływ służy onboardingowi, Ustawieniom i
// szablonom; różni go [PlanFlowTarget] — dokąd trafia wynik:
//   * [ActivePlanTarget] (domyślnie) — ustawienia planu, jak przed
//     szablonami; aktywny szablon dostaje kopię ([captureActivePlan]),
//   * [TemplateTarget] — nowy szablon (staje się aktywny) albo edycja
//     istniejącego; przerwanie przepływu niczego nie zmienia, bo do końca
//     dane siedzą tylko na ekranach przepływu.
//
// Przełączenie szablonu wpisuje jego dane do ustawień planu (te same klucze
// prefs i pola [Student]/[Lecturer], co onboarding i Ustawienia), przełącza
// tryb i synchronizuje OBA cache (patrz CLAUDE.md) — po tym plan zmienia się
// wszędzie: w Zajęciach, na Stronie głównej i w widżetach.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/lecturer.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/utils/logger.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/service/cache_service.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dokąd trafia wynik przepływu wyboru planu.
sealed class PlanFlowTarget {
  const PlanFlowTarget();
}

/// Ustawienia planu — onboarding i Ustawienia.
class ActivePlanTarget extends PlanFlowTarget {
  const ActivePlanTarget();
}

/// Ekran „Szablony planów": nowy szablon ([editing] == null) albo edycja.
class TemplateTarget extends PlanFlowTarget {
  const TemplateTarget({this.editing});

  final PlanTemplate? editing;

  /// Nazwa trasy listy szablonów — po zakończeniu przepływu wracamy na nią.
  static const String listRoute = '/plan-templates';
}

/// Kończy przepływ szablonu: zapisuje [draft] jako nowy szablon (od razu
/// aktywny) albo nadpisuje edytowany. Gdy zmienił się szablon aktywny, plan
/// przeładowuje się wszędzie. Wraca na listę szablonów.
Future<void> finishTemplateFlow(
  BuildContext context,
  TemplateTarget target,
  PlanTemplate draft,
) async {
  final editing = target.editing;
  final PlanTemplate saved;
  if (editing == null) {
    saved = await planTemplatesNotifier.add(draft, activate: true);
  } else {
    saved = draft.withId(editing.id);
    await planTemplatesNotifier.update(saved);
  }
  if (!context.mounted) return;
  if (saved.id == planTemplatesNotifier.value.activeId) {
    await activatePlanTemplate(context, saved);
  } else {
    // Edytowany nieaktywny szablon: jego zapisany plan jest nieaktualny.
    unawaited(CacheService().syncTemplate(saved));
  }
  if (!context.mounted) return;
  Navigator.of(
    context,
  ).popUntil(ModalRoute.withName(TemplateTarget.listRoute));
}

/// Wpisuje [template] do ustawień planu i przełącza tryb. Szablon wykładowcy
/// włącza widok 7-dniowy; powrót do studenta z wykładowcy go wyłącza (jak
/// przy zmianie roli w Ustawieniach), student → student zostawia wybór usera.
Future<void> writeActivePlan(PlanTemplate template) async {
  final prefs = await SharedPreferences.getInstance();
  final previousMode = AppModeManager.current;

  final lecturer = template.lecturer;
  if (lecturer != null) {
    Lecturer.id = lecturer.id;
    Lecturer.name = lecturer.name;
    Lecturer.title = lecturer.title;
    await prefs.setString('lecturer_id', lecturer.id);
    await prefs.setString('lecturer_name', lecturer.name);
    if (lecturer.title != null) {
      await prefs.setString('lecturer_title', lecturer.title!);
    } else {
      await prefs.remove('lecturer_title');
    }
    await AppModeManager.setMode(AppMode.lecturer);
    sevenDayModeNotifier.value = true;
    return;
  }

  final student = template.student!;
  Student.course = student.course;
  Student.faculty = student.faculty;
  Student.degreeCourse = student.degreeCourse;
  Student.specialisation = student.specialisation;
  Student.year = student.year;
  Student.studyMode = student.studyMode;
  Student.degreeLevel = student.degreeLevel;
  Student.selectedGroups = List.of(student.groups);
  await prefs.setString("course", student.course ?? "");
  await prefs.setString("faculty", student.faculty);
  await prefs.setString("degree_course", student.degreeCourse);
  await prefs.setString("specialisation", student.specialisation ?? "");
  await prefs.setInt("year", student.year);
  await prefs.setString("study_mode", student.studyMode.programType);
  await prefs.setString("degree_level", student.degreeLevel);
  await prefs.setStringList("groups", student.groups);
  await AppModeManager.setMode(AppMode.student);
  if (previousMode == AppMode.lecturer) sevenDayModeNotifier.value = false;
}

/// Ustawia [template] jako aktywny, wpisuje go do ustawień planu, pokazuje
/// jego zapisany plan i dociąga świeży. Porażka syncu nie cofa przełączenia
/// — zostaje ostatnia kopia, pull-to-refresh dociągnie resztę; user dostaje
/// snackbar o połączeniu.
Future<void> activatePlanTemplate(
  BuildContext context,
  PlanTemplate template,
) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.maybeOf(context);

  await planTemplatesNotifier.setActive(template.id);
  await writeActivePlan(template);
  // Plan szablonu jest już w bazie (sync w tle odświeża wszystkie szablony)
  // — pokazujemy go od razu, potem dociągamy świeży. Bez czyszczenia przed
  // pobraniem: bez sieci zostaje ostatnia kopia, a nie pusty plan.
  await CacheService().notifyLecturesChanged();
  try {
    await CacheService().syncLectures();
    await CacheService().syncNews();
  } catch (error, stackTrace) {
    AppLogger.e("[TEMPLATES] sync after switching failed", error, stackTrace);
    messenger?.showSnackBar(
      SnackBar(content: Text(l10n.networkErrorDescription)),
    );
  }
}

/// Usuwa szablon razem z jego planem w bazie. Gdy był aktywny, przełącza na
/// pierwszy z pozostałych ([PlanTemplatesNotifier.remove]).
Future<void> deletePlanTemplate(
  BuildContext context,
  PlanTemplate template,
) async {
  final next = await planTemplatesNotifier.remove(template.id);
  if (planTemplatesNotifier.value.templates.any((t) => t.id == template.id)) {
    return; // ostatniego szablonu nie usuwamy
  }
  await DatabaseService.instance.clearTemplateLectures(template.id);
  if (next != null && context.mounted) {
    await activatePlanTemplate(context, next);
  }
}
