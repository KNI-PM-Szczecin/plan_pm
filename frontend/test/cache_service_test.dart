// Sync planów szablonów ([CacheService]) na atrapie backendu: brak sieci
// zostawia zapisane plany, przełączenie szablonu w trakcie syncu nie miesza
// planów między szablonami, a „Użyj" bez sieci pokazuje zapisaną kopię.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:plan_pm/api/models/news_model.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/plan_templates_notifier.dart';
import 'package:plan_pm/global/utils/plan_template_flow.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/service/backend_service.dart';
import 'package:plan_pm/service/cache_service.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

LectureModel _lecture(String name) => LectureModel(
  id: '0',
  name: name,
  startTime: '08:00',
  endTime: '09:30',
  group: 'L01/WI/2024',
  professor: 'dr Jan Kowalski',
  date: DateTime(2026, 12, 1, 8),
  duration: '90 min',
);

/// Szablony a, b, c: kierunki „A", „B", „C" — atrapa rozpoznaje po kierunku,
/// czyj plan zwrócić.
PlanTemplate _template(String id) => PlanTemplate.student(
  id: id,
  plan: StudentPlan(
    faculty: 'WIiT',
    degreeCourse: id.toUpperCase(),
    year: 2,
    studyMode: StudyMode.stationary,
    degreeLevel: 'inż',
  ),
);

/// Backend bez Supabase. Plan kierunku X to jedne zajęcia „X"; kierunek z
/// [offline] (albo `offline = true` dla wszystkich) rzuca jak brak sieci.
/// [gates] wstrzymują odpowiedź dla kierunku do czasu `complete()`.
class _FakeBackend implements BackendService {
  final Set<String> offlineCourses = {};

  /// Kierunki bez zajęć — pusta odpowiedź, nie błąd.
  final Set<String> emptyCourses = {};
  bool offline = false;
  final Map<String, Completer<void>> gates = {};

  /// Zapytania z bieżących ustawień planu (sync aktywnego szablonu).
  final List<String> settingsCalls = [];

  /// Zapytania z danych szablonu (sync pozostałych w tle).
  final List<String> templateCalls = [];

  Future<List<LectureModel>> _plan(String course) async {
    await gates[course]?.future;
    if (offline || offlineCourses.contains(course)) {
      throw const SocketException('offline');
    }
    if (emptyCourses.contains(course)) return const [];
    return [_lecture(course)];
  }

  @override
  Future<List<LectureModel>> fetchLectures({bool retry = true}) {
    final course = Student.degreeCourse!;
    settingsCalls.add(course);
    return _plan(course);
  }

  @override
  Future<List<LectureModel>> fetchLecturesFor(PlanTemplate template) {
    final course = template.student!.degreeCourse;
    templateCalls.add(course);
    return _plan(course);
  }

  @override
  Future<List<NewsModel>> fetchNews({
    int limit = 20,
    bool retry = true,
  }) async {
    if (offline) throw const SocketException('offline');
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// To samo, co robi „Użyj" przed syncem: aktywny szablon + jego ustawienia.
Future<void> _switchTo(String id) async {
  await planTemplatesNotifier.setActive(id);
  await writeActivePlan(_template(id));
}

Future<List<String>> _stored(String templateId) async =>
    (await DatabaseService.instance.fetchLectures(
      templateId: templateId,
    )).map((l) => l.name).toList();

void main() {
  final db = DatabaseService.instance;
  final cache = CacheService();
  late _FakeBackend backend;

  late Directory dbDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Własny katalog bazy: pliki testów biegną równolegle, a wspólny
    // `master_db.db` kasowały sobie nawzajem.
    dbDir = await Directory.systemTemp.createTemp('plan_pm_cache_service_test');
    await databaseFactory.setDatabasesPath(dbDir.path);
  });

  tearDownAll(() => dbDir.delete(recursive: true));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await db.resetForTest();
    await deleteDatabase(join(await getDatabasesPath(), 'master_db.db'));
    backend = _FakeBackend();
    cache.backendService = backend;
    planTemplatesNotifier.value = PlanTemplatesState(
      templates: [_template('a'), _template('b'), _template('c')],
      activeId: 'a',
    );
    await writeActivePlan(_template('a'));
  });

  tearDown(() async {
    for (final gate in backend.gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
    // Sync pozostałych szablonów idzie w tle — niech skończy przed
    // skasowaniem bazy w następnym teście.
    await cache.syncOtherTemplates();
  });

  test('bez sieci sync rzuca, a zapisany plan zostaje', () async {
    await db.replaceTemplateLectures('a', [_lecture('stary A')]);
    backend.offline = true;

    await expectLater(cache.syncLectures(), throwsA(isA<SocketException>()));
    expect(await _stored('a'), ['stary A']);
  });

  test('pusta odpowiedź (brak zajęć) czyści plan aktywnego szablonu', () async {
    await db.replaceTemplateLectures('a', [_lecture('stary A')]);
    backend.emptyCourses.add('A');

    await cache.syncLectures();
    expect(await _stored('a'), isEmpty);
  });

  test(
    'równoległe wywołania dla jednego szablonu to jedno zapytanie',
    () async {
      backend.gates['A'] = Completer();
      final first = cache.syncLectures();
      final second = cache.syncLectures();
      expect(identical(first, second), isTrue);

      backend.gates['A']!.complete();
      await first;
      expect(backend.settingsCalls, ['A']);
    },
  );

  test('po syncu aktywnego w tle dociągają się pozostałe szablony', () async {
    await cache.syncLectures();
    await cache.syncOtherTemplates();

    expect(await _stored('a'), ['A']);
    expect(await _stored('b'), ['B']);
    expect(await _stored('c'), ['C']);
    expect(backend.templateCalls..sort(), ['B', 'C']);
  });

  test('błąd jednego szablonu w tle nie rusza pozostałych', () async {
    await db.replaceTemplateLectures('b', [_lecture('stary B')]);
    backend.offlineCourses.add('B');

    await cache.syncLectures();
    await cache.syncOtherTemplates();

    expect(await _stored('b'), ['stary B']);
    expect(await _stored('c'), ['C']);
  });

  test('przełączenie w trakcie syncu: nowy czeka na stary, plany się nie '
      'mieszają', () async {
    backend.gates['A'] = Completer();
    final syncA = cache.syncLectures();
    await pumpEventQueue();

    await _switchTo('b');
    final syncB = cache.syncLectures();
    expect(identical(syncA, syncB), isFalse);
    await pumpEventQueue();
    expect(backend.settingsCalls, ['A'], reason: 'B czeka na koniec A');

    backend.gates['A']!.complete();
    await syncB;

    expect(backend.settingsCalls, ['A', 'B']);
    expect(await _stored('a'), ['A']);
    expect(await _stored('b'), ['B']);
  });

  test('szybkie przełączenie a → b → c: b nie dostaje planu c', () async {
    // Sync w tle wstrzymany, żeby sprawdzić, co zapisały same synci
    // aktywnego szablonu.
    backend.gates['B'] = Completer();
    backend.gates['A'] = Completer();
    final syncA = cache.syncLectures();
    await pumpEventQueue();

    await _switchTo('b');
    final syncB = cache.syncLectures();
    await _switchTo('c');
    final syncC = cache.syncLectures();

    backend.gates['A']!.complete();
    await Future.wait([syncA, syncB, syncC]);

    // Gdy przyszła kolej b, ustawienia były już planem c — sync b nie może
    // ich pobrać i zapisać pod b.
    expect(backend.settingsCalls, ['A', 'C']);
    expect(await _stored('b'), isEmpty);
    expect(await _stored('c'), ['C']);

    backend.gates['B']!.complete();
    await cache.syncOtherTemplates();
    expect(await _stored('b'), ['B']);
  });

  testWidgets('„Użyj" bez sieci pokazuje zapisaną kopię i komunikat', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await db.replaceTemplateLectures('a', [_lecture('A')]);
      await db.replaceTemplateLectures('b', [_lecture('zapisany B')]);
    });
    backend.offline = true;

    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pl'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    await tester.runAsync(() => activatePlanTemplate(context, _template('b')));
    await tester.pump();

    expect(planTemplatesNotifier.value.activeId, 'b');
    expect(Student.degreeCourse, 'B');
    final shown = await tester.runAsync(
      () async => (await db.fetchLectures()).map((l) => l.name).toList(),
    );
    expect(shown, ['zapisany B']);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
