// Synchronizuje dane z backendu do lokalnego SQLite ([DatabaseService]).
// Singleton — jedna instancja przez cały cykl życia aplikacji.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/notifiers/plan_templates_notifier.dart';
import 'package:plan_pm/global/utils/logger.dart';
import 'package:plan_pm/service/backend_service.dart';
import 'package:plan_pm/service/cache_utils.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:plan_pm/service/widget_service.dart';

class CacheService {
  static final CacheService _cacheService = CacheService._internal();

  CacheService._internal();
  factory CacheService() => _cacheService;

  BackendService _backendService = BackendService();

  /// Atrapa backendu w testach — sync bez Supabase i bez sieci.
  @visibleForTesting
  set backendService(BackendService backend) => _backendService = backend;

  // Re-entrancy guards: równoległe wywołania zwracają to samo Future
  // zamiast startować kolejny sync (który by się przeplatał z bieżącym i
  // produkował duplikaty po `clearLectures` + insert loop).
  Future<void>? _lecturesSync;
  Future<void>? _newsSync;

  /// Rośnie po każdym zakończonym syncu zajęć — ekrany, które trzymają
  /// odczyt bazy w stanie (strona główna), czytają ją wtedy od nowa. Bez
  /// tego przełączenie szablonu z ekranu szablonów zostawiało na stronie
  /// głównej plan poprzedniego szablonu (stare przepływy przebudowują cały
  /// ekran główny przez `/home`, szablony zostają na liście).
  final ValueNotifier<int> lecturesRevision = ValueNotifier(0);

  /// Szablon, dla którego trwa [_lecturesSync].
  String? _lecturesSyncTemplateId;
  Future<void>? _otherTemplatesSync;

  /// Sync planu AKTYWNEGO szablonu, a po nim — w tle — planów pozostałych
  /// szablonów, żeby przełączenie szablonu działało od razu i bez sieci.
  ///
  /// Równoległe wywołania dla tego samego szablonu dostają to samo Future.
  /// Gdy w trakcie syncu przełączono szablon, nowy sync czeka na poprzedni
  /// (nie przeplatają się zapisy) i dopiero wtedy pobiera nowy plan —
  /// wcześniej dostałby Future starego syncu i nowy plan by nie przyszedł.
  ///
  /// [retry] — `false` wyłącza ponawianie zapytań w postgreście (bez sieci
  /// błąd po chwili, nie po ~7 s; start aplikacji). Wywołanie w trakcie
  /// trwającego syncu tego samego szablonu dostaje tamto Future, niezależnie
  /// od swojego [retry].
  Future<void> syncLectures({bool retry = true}) {
    final templateId = planTemplatesNotifier.value.activeId;
    final running = _lecturesSync;
    if (running != null && _lecturesSyncTemplateId == templateId) {
      return running;
    }
    late final Future<void> sync;
    sync = (running ?? Future<void>.value())
        .catchError((_) {})
        .then((_) => _runLecturesSync(templateId, retry: retry))
        .then((_) {
          lecturesRevision.value++;
          unawaited(syncOtherTemplates());
        })
        .whenComplete(() {
          if (identical(_lecturesSync, sync)) _lecturesSync = null;
        });
    _lecturesSyncTemplateId = templateId;
    return _lecturesSync = sync;
  }

  /// Plan aktywnego szablonu — zapytanie idzie z bieżących ustawień planu
  /// ([BackendService.fetchLectures]), które są kopią aktywnego szablonu.
  Future<void> _runLecturesSync(
    String? templateId, {
    required bool retry,
  }) async {
    // Szablon przełączono, zanim przyszła kolej tego syncu (szybkie a → b →
    // c): ustawienia są już kopią innego szablonu, więc zapis pod
    // [templateId] dałby mu cudzy plan. Ten szablon odświeży sync w tle.
    if (templateId != planTemplatesNotifier.value.activeId) return;
    var lectures = await _backendService.fetchLectures(retry: retry);
    if (AppModeManager.current == AppMode.lecturer) {
      lectures = mergeLectures(lectures);
    }
    if (lectures.isEmpty) {
      // Pusta odpowiedź to prawdziwe „brak zajęć" dla tych ustawień (błąd
      // sieci rzuca wyjątkiem i tu nie dochodzi). Wcześniej zostawialiśmy
      // stary cache „na wszelki wypadek", przez co po zmianie kierunku
      // student widział plan poprzedniego kierunku. Czyścimy cache i widżet.
      AppLogger.w(
        "[CACHE-SERVICE] No lectures found for the current settings — clearing cache",
      );
    }
    final db = DatabaseService.instance;
    await db.replaceTemplateLectures(templateId, lectures);
    // Plan z onboardingu, zanim powstał pierwszy szablon (template_id NULL)
    // — po pierwszym syncu z szablonem jest już niepotrzebny.
    if (templateId != null) await db.clearTemplateLectures(null);
    await WidgetService.pushTodayLectures();
  }

  /// Plany wszystkich NIEaktywnych szablonów, równolegle. Błąd jednego
  /// (np. brak sieci) nie zatrzymuje pozostałych i zostawia jego poprzednią
  /// kopię w bazie.
  Future<void> syncOtherTemplates() {
    return _otherTemplatesSync ??= () async {
      final state = planTemplatesNotifier.value;
      await Future.wait([
        for (final template in state.templates)
          if (template.id != state.activeId) syncTemplate(template),
      ]);
    }().whenComplete(() => _otherTemplatesSync = null);
  }

  /// Plan jednego szablonu z jego danych (np. po edycji nieaktywnego).
  Future<void> syncTemplate(PlanTemplate template) async {
    try {
      var lectures = await _backendService.fetchLecturesFor(template);
      if (template.role == AppMode.lecturer) {
        lectures = mergeLectures(lectures);
      }
      await DatabaseService.instance.replaceTemplateLectures(
        template.id,
        lectures,
      );
    } catch (error) {
      AppLogger.w(
        "[CACHE-SERVICE] Template ${template.id} sync failed — keeping the cached copy",
        error,
      );
    }
  }

  /// Plan w bazie zmienił się bez syncu (przełączony szablon pokazuje swoją
  /// kopię) — odśwież ekrany i widżet.
  Future<void> notifyLecturesChanged() async {
    lecturesRevision.value++;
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
