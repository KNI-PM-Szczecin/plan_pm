// Przełączanie szablonu planu: wpisuje dane szablonu do ustawień planu (te
// same klucze prefs i pola [Student]/[Lecturer], co onboarding i Ustawienia),
// przełącza tryb i synchronizuje OBA cache (patrz CLAUDE.md) — po tym plan
// zmienia się wszędzie: w Zajęciach, na Stronie głównej i w widżetach.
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

/// Ustawia [template] jako aktywny, wpisuje go do ustawień planu i
/// przeładowuje plan. Porażka syncu nie cofa przełączenia — dane są już
/// w prefs, pull-to-refresh dociągnie plan; user dostaje snackbar.
Future<void> activatePlanTemplate(
  BuildContext context,
  PlanTemplate template,
) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.maybeOf(context);

  await planTemplatesNotifier.setActive(template.id);
  await writeActivePlan(template);
  try {
    await DatabaseService.instance.clearLectures();
    await CacheService().syncLectures();
    await CacheService().syncNews();
  } catch (error, stackTrace) {
    AppLogger.e("[TEMPLATES] sync after switching failed", error, stackTrace);
    messenger?.showSnackBar(SnackBar(content: Text(l10n.unexpectedError)));
  }
}
