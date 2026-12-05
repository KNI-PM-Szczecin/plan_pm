// Szablony planów: migracja ustawień do pierwszego szablonu, nadpisywanie
// aktywnego szablonu zmianą w Ustawieniach, przełączanie i usuwanie.
import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/lecturer.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/utils/plan_template_flow.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _setStudent({String course = 'Informatyka', List<String>? groups}) {
  AppModeManager.current = AppMode.student;
  Student.course = '';
  Student.faculty = 'Wydział Informatyki i Telekomunikacji';
  Student.degreeCourse = course;
  Student.specialisation = null;
  Student.year = 2;
  Student.studyMode = StudyMode.stationary;
  Student.degreeLevel = 'inż';
  Student.selectedGroups = groups ?? ['L01/WI/2024', 'P0A04/WIET/2024'];
}

void _setLecturer() {
  Lecturer.id = '42';
  Lecturer.name = 'Paweł Banaś';
  Lecturer.title = 'dr inż.';
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lecturer.id = null;
    Lecturer.name = null;
    Lecturer.title = null;
  });

  group('migracja', () {
    test('pierwsze uruchomienie: jeden aktywny szablon z ustawień', () async {
      _setStudent();
      final templates = PlanTemplatesNotifier();
      await templates.loadFromPrefs();
      await templates.captureActivePlan();

      expect(templates.value.templates, hasLength(1));
      final active = templates.value.active!;
      expect(active.role, AppMode.student);
      expect(active.student!.degreeCourse, 'Informatyka');
      expect(active.student!.groups, ['L01/WI/2024', 'P0A04/WIET/2024']);

      final reloaded = PlanTemplatesNotifier();
      await reloaded.loadFromPrefs();
      expect(reloaded.value.active!.id, active.id);
    });

    test('dane drugiej roli w prefs nie tworzą drugiego szablonu', () async {
      _setStudent();
      _setLecturer();
      final templates = PlanTemplatesNotifier();
      await templates.captureActivePlan();
      expect(templates.value.templates, hasLength(1));
      expect(templates.value.active!.role, AppMode.student);
    });

    test('pominięty onboarding (niepełne dane) nie tworzy szablonu', () async {
      AppModeManager.current = AppMode.student;
      Student.faculty = null;
      Student.degreeCourse = null;
      final templates = PlanTemplatesNotifier();
      await templates.captureActivePlan();
      expect(templates.value.templates, isEmpty);
    });
  });

  test('zmiana w Ustawieniach nadpisuje aktywny szablon', () async {
    _setStudent();
    final templates = PlanTemplatesNotifier();
    await templates.captureActivePlan();
    final id = templates.value.activeId;

    // Zmiana roli w Ustawieniach: wykładowca zamiast studenta.
    _setLecturer();
    AppModeManager.current = AppMode.lecturer;
    await templates.captureActivePlan();

    expect(templates.value.templates, hasLength(1));
    expect(templates.value.activeId, id);
    expect(templates.value.active!.role, AppMode.lecturer);
    expect(templates.value.active!.lecturer!.displayName, 'dr inż. Paweł Banaś');
  });

  test('przełączenie wpisuje szablon do ustawień planu', () async {
    _setStudent();
    final templates = PlanTemplatesNotifier();
    await templates.captureActivePlan();
    final lecturer = await templates.add(
      PlanTemplate.lecturer(
        id: '',
        plan: const LecturerPlan(id: '7', name: 'Jan Kowalski', title: 'dr'),
      ),
    );

    await templates.setActive(lecturer.id);
    await writeActivePlan(lecturer);
    expect(AppModeManager.current, AppMode.lecturer);
    expect(Lecturer.id, '7');
    expect(sevenDayModeNotifier.value, isTrue);

    final student = templates.value.templates.first;
    await templates.setActive(student.id);
    await writeActivePlan(student);
    expect(AppModeManager.current, AppMode.student);
    expect(sevenDayModeNotifier.value, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('degree_course'), 'Informatyka');
    expect(prefs.getStringList('groups'), student.student!.groups);
  });

  group('usuwanie', () {
    test('ostatniego szablonu nie da się usunąć', () async {
      _setStudent();
      final templates = PlanTemplatesNotifier();
      await templates.captureActivePlan();
      await templates.remove(templates.value.activeId!);
      expect(templates.value.templates, hasLength(1));
    });

    test('usunięcie aktywnego aktywuje pierwszy z pozostałych', () async {
      _setStudent();
      final templates = PlanTemplatesNotifier();
      await templates.captureActivePlan();
      final first = templates.value.active!;
      final second = await templates.add(
        PlanTemplate.student(
          id: '',
          plan: StudentPlan.fromCurrent()!.withGroups(const []),
        ),
        activate: true,
      );

      final next = await templates.remove(second.id);
      expect(next?.id, first.id);
      expect(templates.value.activeId, first.id);
      expect(templates.value.templates, hasLength(1));
    });

    test('usunięcie nieaktywnego nie zmienia aktywnego', () async {
      _setStudent();
      final templates = PlanTemplatesNotifier();
      await templates.captureActivePlan();
      final active = templates.value.activeId;
      final other = await templates.add(templates.value.active!);
      expect(await templates.remove(other.id), isNull);
      expect(templates.value.activeId, active);
    });
  });
}
