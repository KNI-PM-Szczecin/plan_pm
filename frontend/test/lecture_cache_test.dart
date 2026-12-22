// Cache planów szablonów w SQLite (DatabaseService): każdy szablon ma swój
// plan, odczyty bez szablonu dotyczą aktywnego, przełączenie pokazuje plan
// nowego szablonu bez sieci, a stara baza (v2) przechodzi migrację.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:plan_pm/global/models/plan_template.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/plan_templates_notifier.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

LectureModel _lecture(String name, {int day = 1}) => LectureModel(
  id: '0',
  name: name,
  startTime: '08:00',
  endTime: '09:30',
  group: 'L01/WI/2024',
  professor: 'dr Jan Kowalski',
  date: DateTime(2026, 12, day, 8),
  duration: '90 min',
);

PlanTemplate _template(String id) => PlanTemplate.student(
  id: id,
  plan: const StudentPlan(
    faculty: 'WIiT',
    degreeCourse: 'Informatyka',
    year: 2,
    studyMode: StudyMode.stationary,
    degreeLevel: 'inż',
  ),
);

void _activate(String id) {
  planTemplatesNotifier.value = PlanTemplatesState(
    templates: [_template('a'), _template('b')],
    activeId: id,
  );
}

void main() {
  final db = DatabaseService.instance;

  late Directory dbDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Własny katalog bazy: pliki testów biegną równolegle, a wspólny
    // `master_db.db` kasowały sobie nawzajem.
    dbDir = await Directory.systemTemp.createTemp('plan_pm_lecture_cache_test');
    await databaseFactory.setDatabasesPath(dbDir.path);
  });

  tearDownAll(() => dbDir.delete(recursive: true));

  setUp(() async {
    await db.resetForTest();
    await deleteDatabase(join(await getDatabasesPath(), 'master_db.db'));
    _activate('a');
  });

  test('odczyt bez szablonu zwraca plan aktywnego', () async {
    await db.replaceTemplateLectures('a', [_lecture('Fizyka')]);
    await db.replaceTemplateLectures('b', [_lecture('Chemia'), _lecture('BHP')]);

    expect((await db.fetchLectures()).map((l) => l.name), ['Fizyka']);
    _activate('b');
    expect((await db.fetchLectures()).map((l) => l.name), ['Chemia', 'BHP']);
  });

  test('przełączenie nie pokazuje ostatniego odczytu poprzedniego szablonu', () async {
    await db.replaceTemplateLectures('a', [_lecture('Fizyka')]);
    await db.fetchLectures();
    expect(db.lastLectures, isNotNull);

    _activate('b');
    expect(db.lastLectures, isNull);
  });

  test('odczyt planu innego szablonu (sync w tle) nie nadpisuje ostatniego odczytu', () async {
    await db.replaceTemplateLectures('a', [_lecture('Fizyka')]);
    await db.replaceTemplateLectures('b', [_lecture('Chemia')]);
    await db.fetchLectures();
    await db.fetchLectures(templateId: 'b');
    expect(db.lastLectures!.single.name, 'Fizyka');
  });

  test('podmiana i czyszczenie dotyczą tylko jednego szablonu', () async {
    await db.replaceTemplateLectures('a', [_lecture('Fizyka')]);
    await db.replaceTemplateLectures('b', [_lecture('Chemia')]);

    await db.replaceTemplateLectures('a', [_lecture('Analiza', day: 2)]);
    expect((await db.fetchLectures()).single.name, 'Analiza');
    expect((await db.fetchLectures(templateId: 'b')).single.name, 'Chemia');

    await db.clearLectures(); // aktywny = a
    expect(await db.fetchLectures(), isEmpty);
    expect(await db.fetchLectures(templateId: 'b'), hasLength(1));

    await db.clearTemplateLectures('b');
    expect(await db.fetchLectures(templateId: 'b'), isEmpty);
  });

  test('clearAllLectures czyści plany wszystkich szablonów', () async {
    await db.replaceTemplateLectures('a', [_lecture('Fizyka')]);
    await db.replaceTemplateLectures('b', [_lecture('Chemia')]);
    await db.clearAllLectures();
    expect(await db.fetchLectures(), isEmpty);
    expect(await db.fetchLectures(templateId: 'b'), isEmpty);
  });

  test('migracja z v2: stare wiersze bez szablonu znikają, kolumna dochodzi', () async {
    await db.resetForTest();
    final path = join(await getDatabasesPath(), 'master_db.db');
    final old = await openDatabase(
      path,
      version: 2,
      onCreate: (d, _) async {
        await d.execute('''
          CREATE TABLE lectures (
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
            start_time TEXT, end_time TEXT, room TEXT, building TEXT,
            location TEXT, professor TEXT, group_name TEXT, duration TEXT,
            date INTEGER, notes TEXT, program_name TEXT, year INTEGER,
            degree_level TEXT)''');
        await d.execute('''
          CREATE TABLE news (
            id INTEGER PRIMARY KEY AUTOINCREMENT, created_at INTEGER NOT NULL,
            title TEXT, content TEXT, messageType TEXT, image_url TEXT)''');
      },
    );
    await old.insert('lectures', {
      'name': 'Stare',
      'start_time': '08:00',
      'end_time': '09:30',
      'group_name': 'L01',
      'duration': '90 min',
      'date': 0,
    });
    await old.close();

    expect(await db.fetchLectures(), isEmpty);
    await db.replaceTemplateLectures('a', [_lecture('Fizyka')]);
    expect((await db.fetchLectures()).single.name, 'Fizyka');
  });

  test('baza v2, która już ma template_id (obniżona przez starszy build), '
      'otwiera się', () async {
    await db.resetForTest();
    final path = join(await getDatabasesPath(), 'master_db.db');
    final old = await openDatabase(
      path,
      version: 2,
      onCreate: (d, _) async {
        await d.execute('''
          CREATE TABLE lectures (
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
            start_time TEXT, end_time TEXT, room TEXT, building TEXT,
            location TEXT, professor TEXT, group_name TEXT, duration TEXT,
            date INTEGER, notes TEXT, program_name TEXT, year INTEGER,
            degree_level TEXT, template_id TEXT)''');
        await d.execute('''
          CREATE TABLE news (
            id INTEGER PRIMARY KEY AUTOINCREMENT, created_at INTEGER NOT NULL,
            title TEXT, content TEXT, messageType TEXT, image_url TEXT)''');
      },
    );
    await old.close();

    expect(await db.fetchLectures(), isEmpty);
    await db.replaceTemplateLectures('a', [_lecture('Fizyka')]);
    expect((await db.fetchLectures()).single.name, 'Fizyka');
  });
}
