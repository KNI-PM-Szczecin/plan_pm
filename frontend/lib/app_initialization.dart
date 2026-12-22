// Logika startowa aplikacji — odczytuje SharedPreferences i decyduje który widok pokazać.
// Wywoływana raz przy starcie przez [App], przed zdjęciem splash screena.
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/lecturer.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/utils/logger.dart';
import 'package:plan_pm/pages/home/home_shell.dart';
import 'package:plan_pm/pages/welcome/input_page.dart';
import 'package:plan_pm/pages/welcome/notice_page.dart';
import 'package:plan_pm/pages/welcome/role_selection_page.dart';
import 'package:plan_pm/pages/welcome/welcome_page.dart';
import 'package:plan_pm/service/cache_service.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Widget> appInitialization() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  return _buildTargetPage(prefs);
}

Future<Widget> _buildTargetPage(SharedPreferences prefs) async {
  AppLogger.i("[APP-INIT] Start");

  final info = await PackageInfo.fromPlatform();
  final currentVersion = info.version;
  final lastVersion = prefs.getString('last_app_version');
  await prefs.setString('last_app_version', currentVersion);

  if (lastVersion != null && lastVersion != currentVersion) {
    AppLogger.i(
      "[APP-INIT] Version changed $lastVersion → $currentVersion, clearing cache",
    );
    await DatabaseService.instance.clearAllLectures();
    await DatabaseService.instance.clearNews();
  }

  if (!prefs.containsKey("skip_welcome")) {
    return const WelcomePage();
  }

  final target = await _buildOnboardedPage(prefs);

  // Informację o nieoficjalnym charakterze aplikacji musi zobaczyć każdy —
  // także ci, którzy przeszli onboarding przed jej dodaniem (wymóg uczelni).
  if (prefs.getBool(kNoticeAcknowledgedKey) != true) {
    return NoticePage(next: target);
  }
  return target;
}

Future<Widget> _buildOnboardedPage(SharedPreferences prefs) async {
  await AppModeManager.loadFromPrefs();

  if (AppModeManager.current == AppMode.lecturer) {
    Lecturer.id = prefs.getString('lecturer_id');
    Lecturer.name = prefs.getString('lecturer_name');
    Lecturer.title = prefs.getString('lecturer_title');

    if (Lecturer.id == null || Lecturer.name == null) {
      return const RoleSelectionPage();
    }

    sevenDayModeNotifier.value = true;

    // Szablony: przy pierwszym uruchomieniu po aktualizacji tworzy pierwszy
    // szablon z obecnych ustawień (patrz [PlanTemplatesNotifier]).
    await planTemplatesNotifier.captureActivePlan();
    await _syncAndWarmCache();

    return const MyHomePage(title: "Strona główna");
  }

  // Ścieżka studenta
  Student.course = prefs.getString("course");
  Student.degreeCourse = prefs.getString("degree_course");
  Student.faculty = prefs.getString("faculty");
  final String? spec = prefs.getString("specialisation");
  Student.specialisation = (spec != null && spec.isNotEmpty) ? spec : null;
  Student.year = prefs.getInt("year");

  final String? rawStudyMode =
      prefs.getString("study_mode") ?? prefs.getString("term");
  Student.studyMode = switch (rawStudyMode) {
    "S" || "Stacjonarne" => StudyMode.stationary,
    "N" || "Niestacjonarne" => StudyMode.notStationary,
    _ => null,
  };
  Student.degreeLevel = prefs.getString("degree_level");
  Student.selectedGroups = prefs.getStringList("groups");

  final bool allFieldsArePresent =
      Student.course != null &&
      Student.degreeCourse != null &&
      Student.faculty != null &&
      Student.year != null &&
      Student.studyMode != null &&
      Student.selectedGroups != null;

  if (!allFieldsArePresent) {
    return const InputPage();
  }

  await planTemplatesNotifier.captureActivePlan();
  await _syncAndWarmCache();

  return const MyHomePage(title: "Strona główna");
}

/// Sync obu cache'ów (zawsze razem — patrz CLAUDE.md) i rozgrzanie odczytu
/// z bazy, zanim zejdzie splash: strona główna i plan dostają
/// `DatabaseService.lastLectures`/`lastNews` jako `initialData` i rysują się
/// od razu z danymi, bez klatki szkieletu i skoku treści.
Future<void> _syncAndWarmCache() async {
  await startupSync(
    lectures: () => CacheService().syncLectures(retry: false),
    news: () => CacheService().syncNews(retry: false),
  );
  try {
    await DatabaseService.instance.fetchLectures();
    await DatabaseService.instance.fetchNews(
      limit: DatabaseService.newsLimitAll,
    );
  } catch (error) {
    AppLogger.e("[APP-INIT] warm-up read error", error);
  }
}

/// Startowy sync: oba równolegle i bez ponawiania zapytań, błąd każdego
/// tylko logowany.
///
/// Splash czeka na sync, a postgrest bez sieci ponawia każde zapytanie
/// 3 razy (1 + 2 + 4 s) — dwa syncy po kolei trzymały splash ~15 s, zanim
/// pokazał się plan z cache'u. Bez ponawiania i równolegle offline schodzi
/// po chwili; online czas jest ten sam albo krótszy (dwa zapytania naraz).
/// Nieudany sync zostawia cache, pull-to-refresh ponawia już z retry.
@visibleForTesting
Future<void> startupSync({
  required Future<void> Function() lectures,
  required Future<void> Function() news,
}) async {
  Future<void> guarded(String name, Future<void> Function() sync) async {
    try {
      await sync();
    } catch (error) {
      AppLogger.e("[APP-INIT] $name error", error);
    }
  }

  await Future.wait([
    guarded("syncLectures", lectures),
    guarded("syncNews", news),
  ]);
}
