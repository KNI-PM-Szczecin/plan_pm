// Synchronizuje dane z backendu do lokalnego SQLite ([DatabaseService]).
// Singleton — jedna instancja przez cały cykl życia aplikacji.
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/utils/logger.dart';
import 'package:plan_pm/service/backend_service.dart';
import 'package:plan_pm/service/cache_utils.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:plan_pm/service/widget_service.dart';

class CacheService {
  static final CacheService _cacheService = CacheService._internal();

  CacheService._internal();
  factory CacheService() => _cacheService;

  final BackendService _backendService = BackendService();

  // Re-entrancy guards: równoległe wywołania zwracają to samo Future
  // zamiast startować kolejny sync (który by się przeplatał z bieżącym i
  // produkował duplikaty po `clearLectures` + insert loop).
  Future<void>? _lecturesSync;
  Future<void>? _newsSync;

  /// [retry] — `false` wyłącza ponawianie zapytań w postgreście (bez sieci
  /// błąd po chwili, nie po ~7 s). Wywołanie w trakcie trwającego syncu
  /// dostaje tamto Future, niezależnie od swojego [retry].
  Future<void> syncLectures({bool retry = true}) {
    return _lecturesSync ??= _runLecturesSync(retry: retry).whenComplete(() {
      _lecturesSync = null;
    });
  }

  Future<void> _runLecturesSync({required bool retry}) async {
    var lectures = await _backendService.fetchLectures(retry: retry);
    final db = DatabaseService.instance;
    if (lectures.isEmpty) {
      // Pusta odpowiedź to prawdziwe „brak zajęć" dla tych ustawień (błąd
      // sieci rzuca wyjątkiem i tu nie dochodzi). Wcześniej zostawialiśmy
      // stary cache „na wszelki wypadek", przez co po zmianie kierunku
      // student widział plan poprzedniego kierunku. Czyścimy cache i widżet.
      AppLogger.w(
        "[CACHE-SERVICE] No lectures found for the current settings — clearing cache",
      );
      await db.clearLectures();
      await WidgetService.pushTodayLectures();
      return;
    }

    if (AppModeManager.current == AppMode.lecturer) {
      lectures = mergeLectures(lectures);
    }

    await db.clearLectures();

    for (var lecture in lectures) {
      await db.addLecture(
        name: lecture.name,
        startTime: lecture.startTime,
        endTime: lecture.endTime,
        room: lecture.room,
        building: lecture.building,
        location: lecture.location,
        professor: lecture.professor,
        group: lecture.group,
        duration: lecture.duration,
        date: lecture.date,
        notes: lecture.notes,
        programName: lecture.programName,
        year: lecture.year,
        degreeLevel: lecture.degreeLevel,
      );
    }

    await WidgetService.pushTodayLectures();
  }

  /// [retry] — jak w [syncLectures].
  Future<void> syncNews({bool retry = true}) {
    return _newsSync ??= _runNewsSync(retry: retry).whenComplete(() {
      _newsSync = null;
    });
  }

  Future<void> _runNewsSync({required bool retry}) async {
    AppLogger.i("[CACHE-SERVICE] syncNews — start");
    final news = await _backendService.fetchNews(retry: retry);
    if (news.isEmpty) {
      AppLogger.w("[CACHE-SERVICE] syncNews — backend zwrócił 0 newsów");
      return;
    }
    final db = DatabaseService.instance;
    await db.clearNews();
    for (var singleNews in news) {
      await db.addNews(
        createdAt: singleNews.createdAt,
        title: singleNews.title,
        imageUrl: singleNews.imageUrl,
        content: singleNews.content,
        messageType: singleNews.messageType,
      );
    }
    AppLogger.i("[CACHE-SERVICE] syncNews — zapisano ${news.length} newsów do bazy");
  }
}
