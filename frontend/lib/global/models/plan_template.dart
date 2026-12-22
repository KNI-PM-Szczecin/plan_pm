// Szablon planu: zapisana konfiguracja planu — rola i dane tej roli, dokładnie
// w zakresie, jaki aplikacja trzyma w ustawieniach planu (prefs + [Student] /
// [Lecturer]). User może mieć kilka szablonów; dokładnie jeden jest aktywny
// ([PlanTemplatesNotifier]) i to jego dane siedzą w ustawieniach planu.
//
// Nazwa i podtytuł nie są zapisywane — liczy je UI z danych (tłumaczenia).
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/lecturer.dart';
import 'package:plan_pm/global/models/student.dart';

/// Dane planu studenta — to, co [InputPage] i [GroupSelectionPage] zapisują
/// w prefs i w [Student].
class StudentPlan {
  const StudentPlan({
    this.course,
    required this.faculty,
    required this.degreeCourse,
    this.specialisation,
    required this.year,
    required this.studyMode,
    required this.degreeLevel,
    this.groups = const [],
  });

  final String? course;
  final String faculty;

  /// Kierunek — gdy plan jest wystawiony pod kierunkiem, to jego `programName`.
  final String degreeCourse;

  /// `programName` specjalizacji, gdy plan jest wystawiony pod nią.
  final String? specialisation;
  final int year;
  final StudyMode studyMode;
  final String degreeLevel;

  /// Pełne kody wybranych grup, także obieralnych (pusta lista = plan
  /// całego rocznika).
  final List<String> groups;

  /// Nazwa planu w bazie — po niej idzie zapytanie o zajęcia i grupy.
  String get programName => specialisation ?? degreeCourse;

  /// Bieżący plan studenta z [Student] albo `null`, gdy niekompletny
  /// (np. onboarding pominięty).
  static StudentPlan? fromCurrent() {
    if (Student.faculty == null ||
        Student.degreeCourse == null ||
        Student.year == null ||
        Student.studyMode == null) {
      return null;
    }
    return StudentPlan(
      course: Student.course,
      faculty: Student.faculty!,
      degreeCourse: Student.degreeCourse!,
      specialisation: Student.specialisation,
      year: Student.year!,
      studyMode: Student.studyMode!,
      degreeLevel: Student.degreeLevel ?? "",
      groups: List.unmodifiable(Student.selectedGroups ?? const []),
    );
  }

  StudentPlan withGroups(List<String> groups) => StudentPlan(
    course: course,
    faculty: faculty,
    degreeCourse: degreeCourse,
    specialisation: specialisation,
    year: year,
    studyMode: studyMode,
    degreeLevel: degreeLevel,
    groups: List.unmodifiable(groups),
  );

  Map<String, dynamic> toJson() => {
    'course': course,
    'faculty': faculty,
    'degreeCourse': degreeCourse,
    'specialisation': specialisation,
    'year': year,
    'studyMode': studyMode.programType,
    'degreeLevel': degreeLevel,
    'groups': groups,
  };

  static StudentPlan? fromJson(Object? json) {
    if (json is! Map) return null;
    final faculty = json['faculty'];
    final degreeCourse = json['degreeCourse'];
    final year = json['year'];
    final studyMode = json['studyMode'];
    if (faculty is! String ||
        degreeCourse is! String ||
        year is! int ||
        studyMode is! String) {
      return null;
    }
    return StudentPlan(
      course: json['course'] as String?,
      faculty: faculty,
      degreeCourse: degreeCourse,
      specialisation: json['specialisation'] as String?,
      year: year,
      studyMode: StudyModeExtension.fromProgramType(studyMode),
      degreeLevel: json['degreeLevel'] as String? ?? "",
      groups: List.unmodifiable(
        (json['groups'] as List? ?? const []).whereType<String>(),
      ),
    );
  }
}

/// Dane planu wykładowcy — to, co zapisuje [applyLecturerSelection].
class LecturerPlan {
  const LecturerPlan({required this.id, required this.name, this.title});

  final String id;
  final String name;
  final String? title;

  String get displayName =>
      [title, name].where((s) => s != null && s.isNotEmpty).join(' ');

  static LecturerPlan? fromCurrent() {
    if (Lecturer.id == null || Lecturer.name == null) return null;
    return LecturerPlan(
      id: Lecturer.id!,
      name: Lecturer.name!,
      title: Lecturer.title,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'title': title};

  static LecturerPlan? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) return null;
    return LecturerPlan(id: id, name: name, title: json['title'] as String?);
  }
}

class PlanTemplate {
  const PlanTemplate._({
    required this.id,
    required this.role,
    this.student,
    this.lecturer,
  });

  PlanTemplate.student({required String id, required StudentPlan plan})
    : this._(id: id, role: AppMode.student, student: plan);

  PlanTemplate.lecturer({required String id, required LecturerPlan plan})
    : this._(id: id, role: AppMode.lecturer, lecturer: plan);

  final String id;
  final AppMode role;

  /// Ustawione wtedy i tylko wtedy, gdy [role] to student.
  final StudentPlan? student;

  /// Ustawione wtedy i tylko wtedy, gdy [role] to wykładowca.
  final LecturerPlan? lecturer;

  /// Szablon z bieżących ustawień planu albo `null`, gdy dane bieżącej
  /// roli są niekompletne.
  static PlanTemplate? fromCurrent(String id) {
    if (AppModeManager.current == AppMode.lecturer) {
      final plan = LecturerPlan.fromCurrent();
      return plan == null ? null : PlanTemplate.lecturer(id: id, plan: plan);
    }
    final plan = StudentPlan.fromCurrent();
    return plan == null ? null : PlanTemplate.student(id: id, plan: plan);
  }

  /// Te same dane pod innym identyfikatorem.
  PlanTemplate withId(String newId) =>
      PlanTemplate._(id: newId, role: role, student: student, lecturer: lecturer);

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role.name,
    if (student != null) 'student': student!.toJson(),
    if (lecturer != null) 'lecturer': lecturer!.toJson(),
  };

  static PlanTemplate? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    if (id is! String) return null;
    if (json['role'] == AppMode.lecturer.name) {
      final plan = LecturerPlan.fromJson(json['lecturer']);
      return plan == null ? null : PlanTemplate.lecturer(id: id, plan: plan);
    }
    final plan = StudentPlan.fromJson(json['student']);
    return plan == null ? null : PlanTemplate.student(id: id, plan: plan);
  }
}
