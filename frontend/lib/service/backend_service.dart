import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:intl/intl.dart';
// import 'dart:developer' as developer;
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/env_config.dart';
import 'package:plan_pm/api/models/announcement_model.dart';
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:plan_pm/api/models/lecturer_item.dart';
import 'package:plan_pm/api/models/news_model.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/lecturer.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:plan_pm/service/program_availability.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:plan_pm/global/utils/logger.dart';

/// Pobiera wszystkie wiersze zapytania, strona po stronie.
///
/// PostgREST ucina każdą odpowiedź do `max-rows` (w Supabase domyślnie 1000)
/// po cichu — bez błędu, który ktoś by zauważył; w onboardingu objawiłoby się
/// to znikaniem kierunków z końca listy. Kończy dopiero na PUSTEJ stronie i
/// przesuwa się o tyle, ile faktycznie przyszło, więc działa także wtedy, gdy
/// serwer ma limit niższy niż [pageSize] (kosztem jednego pustego zapytania).
Future<List<Map<String, dynamic>>> fetchAllPages(
  Future<List<Map<String, dynamic>>> Function(int from, int to) fetchPage, {
  int pageSize = 1000,
}) async {
  final rows = <Map<String, dynamic>>[];
  var from = 0;
  while (true) {
    final page = await fetchPage(from, from + pageSize - 1);
    if (page.isEmpty) return rows;
    rows.addAll(page);
    from += page.length;
  }
}

class BackendService {
  static final BackendService _backendService = BackendService._internal();

  factory BackendService() {
    return _backendService;
  }

  BackendService._internal();

  /// Klient Supabase — podmieniany w testach (np. klient z `MockClient`).
  @visibleForTesting
  static SupabaseClient Function() clientProvider = () =>
      Supabase.instance.client;

  SupabaseClient get _client => clientProvider();

  void messToText(List<Map<String, dynamic>> response) {
    for (final value in response) {
      AppLogger.d(
        "${value["group"]}|${DateFormat.EEEE().format(DateTime.parse(value["start_time"]))}|${value["start_time"]} - ${value["end_time"]}, Subject: ${value["subject"]}, ",
      );
    }
  }

  String dateTimeToSupabase(DateTime datetime) {
    return DateFormat(
      "yyyy-MM-dd",
    ).format(DateTime(datetime.year, datetime.month, datetime.day));
  }

  /// [retry] — postgrest domyślnie ponawia GET po KAŻDYM wyjątku (także
  /// braku sieci/DNS) 3 razy z odstępami 1 + 2 + 4 s, więc bez sieci zapytanie
  /// pada dopiero po ~7 s. Start aplikacji wyłącza to (`retry: false`), bo i
  /// tak ma plan z cache'u — patrz `app_initialization.dart`.
  Future<List<LectureModel>> fetchLectures({bool retry = true}) async {
    if (AppModeManager.current == AppMode.lecturer) {
      return _fetchLecturesForLecturer(retry: retry);
    }
    return _fetchLecturesForStudent(retry: retry);
  }

  Future<List<LectureModel>> _fetchLecturesForStudent({
    required bool retry,
  }) async {
    if (Student.specialisation == null) {
      AppLogger.w("Specjalizacja studenta nie została ustawiona");
    }
    return _fetchStudentLectures(
      programType: Student.studyMode?.programType ?? "S",
      programName: Student.specialisation ?? Student.degreeCourse ?? "",
      year: Student.year ?? 0,
      degreeLevel: Student.degreeLevel ?? "",
      groups: Student.selectedGroups ?? const [],
      retry: retry,
    );
  }

  /// Plan szablonu [template] — z jego danych, nie z bieżących ustawień
  /// (sync planów nieaktywnych szablonów w tle).
  Future<List<LectureModel>> fetchLecturesFor(PlanTemplate template) {
    final lecturer = template.lecturer;
    if (lecturer != null) return fetchTeacherLectures(lecturer.id);
    final plan = template.student!;
    return _fetchStudentLectures(
      programType: plan.studyMode.programType,
      programName: plan.programName,
      year: plan.year,
      degreeLevel: plan.degreeLevel,
      groups: plan.groups,
    );
  }

  /// Ścieżka oficjalnego planu aktywnej roli na plany.am.szczecin.pl:
  /// student — `/Plany/PlanyTokow/{programs.flowId}` (po tych samych polach,
  /// po których [fetchLectures] pobiera zajęcia; kilka toków pod jednym
  /// planem, np. zima i lato — najwyższe id, czyli najnowszy), wykładowca —
  /// `/Plany/PlanyProwadzacych/{teachers.personId}`. `null`, gdy baza nie zna
  /// id (wpis sprzed jego zapisywania, nowy wykładowca przed nocnym jobem).
  Future<String?> fetchActiveOfficialPlanPath() async {
    if (AppModeManager.current == AppMode.lecturer) {
      final lecturerId = Lecturer.id;
      if (lecturerId == null) return null;
      final row = await _client
          .from("teachers")
          .select("personId")
          .eq("id", lecturerId)
          .maybeSingle()
          .retry(enabled: false);
      final personId = row?["personId"] as int?;
      return personId == null ? null : "/Plany/PlanyProwadzacych/$personId";
    }
    final row = await _client
        .from("programs")
        .select("flowId")
        .eq("programType", Student.studyMode?.programType ?? "S")
        .eq("name", Student.specialisation ?? Student.degreeCourse ?? "")
        .eq("year", Student.year ?? 0)
        .eq("degreeLevel", Student.degreeLevel ?? "")
        .not("flowId", "is", null)
        .order("flowId", ascending: false)
        .limit(1)
        .maybeSingle()
        .retry(enabled: false);
    final flowId = row?["flowId"] as int?;
    return flowId == null ? null : "/Plany/PlanyTokow/$flowId";
  }

  Future<List<LectureModel>> _fetchStudentLectures({
    required String programType,
    required String programName,
    required int year,
    required String degreeLevel,
    required List<String> groups,
    bool retry = true,
  }) async {
    var query = _client
        .from("v_lectures")
        .select()
        .eq("program_type", programType)
        .eq("program_name", programName)
        .eq("year", year)
        .eq("degree_level", degreeLevel);

    if (groups.isNotEmpty) {
      query = query.inFilter("group", groups);
    }

    final response = await query.retry(enabled: retry);
    final lectures = response
        .map((json) => LectureModel.fromJson(json))
        .toList();
    lectures.sort((a, b) => a.date.compareTo(b.date));
    return lectures;
  }

  Future<List<LectureModel>> _fetchLecturesForLecturer({
    required bool retry,
  }) async {
    if (Lecturer.id == null) {
      AppLogger.w("Brak ID prowadzącego");
      return [];
    }
    return fetchTeacherLectures(Lecturer.id!, retry: retry);
  }

  /// Grupy planu [plan] (szablon w edycji) albo bieżącego planu studenta.
  Future<List<String>> fetchGroups({StudentPlan? plan}) async {
    if (kDebugEmptyGroups) return [];
    final response = await Supabase.instance.client
        .from("v_unique_groups")
        .select("group")
        .eq(
          "program_name",
          plan?.programName ??
              Student.specialisation ??
              Student.degreeCourse ??
              "",
        )
        .eq(
          "program_type",
          (plan?.studyMode ?? Student.studyMode)?.programType ?? "S",
        )
        .eq("year", plan?.year ?? Student.year ?? 0)
        .eq("degree_level", plan?.degreeLevel ?? Student.degreeLevel ?? "");

    return response.map((row) => row["group"] as String).toList()..sort();
  }

  Future<List<LecturerItem>> fetchTeachers() async {
    final response = await Supabase.instance.client
        .from("teachers")
        .select("id, fullName, title")
        .order("fullName", ascending: true);
    return response.map((json) => LecturerItem.fromJson(json)).toList();
  }

  /// [retry] — jak w [fetchLectures].
  Future<List<NewsModel>> fetchNews({int limit = 20, bool retry = true}) async {
    if (kDebugNews) {
      return [
        NewsModel(
          id: 'debug-1',
          createdAt: DateTime.now(),
          title: 'Mock news — test obrazu',
          content:
              'To jest testowy news do weryfikacji ładowania zdjęć z ImgBB.',
          messageType: 'info',
          imageUrl: kDebugNewsImageUrl.isNotEmpty ? kDebugNewsImageUrl : null,
        ),
        NewsModel(
          id: 'debug-2',
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
          title: 'Mock news — bez zdjęcia',
          content: 'Ten news nie ma zdjęcia — sprawdza fallback.',
          messageType: 'warning',
        ),
      ];
    }
    AppLogger.d(
      "[BACKEND-SERVICE] fetchNews — wysyłam zapytanie (limit=$limit)",
    );
    try {
      final response = await _client
          .from("news")
          .select()
          .order("created_at", ascending: false)
          .limit(limit)
          .retry(enabled: retry);
      AppLogger.d(
        "[BACKEND-SERVICE] fetchNews — odpowiedź: ${response.length} wierszy",
      );
      if (response.isEmpty) return [];
      return response.map((json) {
        final id = json["id"].toString();
        return NewsModel(
          id: id,
          createdAt: DateTime.parse(json["created_at"]),
          title: json["title"] as String,
          content: json["content"] as String,
          messageType: json["message_type"] as String,
          imageUrl: json["image_url"] as String?,
        );
      }).toList();
    } catch (e, st) {
      AppLogger.e("[BACKEND-SERVICE] fetchNews — błąd zapytania", e, st);
      rethrow;
    }
  }

  Future<AnnouncementModel?> fetchAnnouncement() async {
    try {
      final response = await Supabase.instance.client
          .from("app_announcements")
          .select()
          .eq("active", true)
          .order("created_at", ascending: false)
          .limit(1);
      if (response.isEmpty) return null;
      return AnnouncementModel.fromJson(response.first);
    } catch (e) {
      AppLogger.w("[BACKEND-SERVICE] fetchAnnouncement — pominięto", e);
      return null;
    }
  }

  Future<void> clearCache() async {
    final db = DatabaseService.instance;
    await db.clearAllLectures();
    await db.clearNews();
    AppLogger.i("[BACKEND-SERVICE] Cache cleared");
  }

  /// Kombinacje studiów, dla których w bazie naprawdę są grupy — drzewko
  /// struktury złączone z planami po nazwie. Formularz onboardingu kaskaduje
  /// po tym, żeby nie dało się wybrać zestawu bez ani jednej grupy.
  Future<ProgramAvailability> fetchProgramAvailability() async {
    final structureRows = await Supabase.instance.client
        .from('v_academic_structure')
        .select();
    // Widok ma wiersz na każdą GRUPĘ (516 po scrape'ie z 24.09.2026), a nie na
    // kombinację studiów, więc bez stron wyrósłby ponad limit odpowiedzi.
    // Sortowanie po wszystkich kolumnach, żeby strony się nie nakładały.
    final programRows = await fetchAllPages(
      (from, to) => Supabase.instance.client
          .from('v_unique_groups')
          .select('program_name, year, program_type, degree_level')
          .order('program_name')
          .order('year')
          .order('program_type')
          .order('degree_level')
          .order('group')
          .range(from, to),
    );

    final availability = ProgramAvailability.from(
      structure: structureRows
          .map(
            (row) => StructureEntry(
              faculty: row['faculty_name'] as String,
              degreeCourse: row['degree_course_name'] as String,
              specialisation: row['specialisation_name'] as String?,
            ),
          )
          .toList(),
      programs: programRows
          .map(
            (row) => ProgramRow(
              programName: row['program_name'] as String,
              year: (row['year'] as num).toInt(),
              programType: row['program_type'] as String,
              degreeLevel: row['degree_level'] as String,
            ),
          )
          .toList(),
    );

    if (availability.unmatchedProgramNames.isNotEmpty) {
      // Plan, którego nazwa nie pasuje do żadnego węzła struktury, jest dla
      // studenta niewidoczny. Backend raportuje to samo na Discorda po każdym
      // przebiegu pipeline'u (structure_check) — tu zostaje ślad w logach.
      AppLogger.w(
        "[BACKEND-SERVICE] Plany bez węzła w strukturze: "
        "${availability.unmatchedProgramNames.join(', ')}",
      );
    }
    return availability;
  }

  Future<List<Map<String, dynamic>>> fetchAllTeachers() async {
    final response = await Supabase.instance.client
        .from('v_teachers_search')
        .select()
        .order('full_name', ascending: true);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<List<LectureModel>> fetchTeacherLectures(
    String teacherId, {
    bool retry = true,
  }) async {
    final response = await _client
        .from("v_teacher_lectures")
        .select()
        .eq("teacher_id", teacherId)
        .retry(enabled: retry);

    final List<dynamic> data = response;
    final lectures = data.map((json) => LectureModel.fromJson(json)).toList();
    lectures.sort((a, b) => a.date.compareTo(b.date));
    return lectures;
  }
}
