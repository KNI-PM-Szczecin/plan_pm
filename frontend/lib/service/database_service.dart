// Lokalny cache SQLite — dwie tabele: lectures i news.
// Singleton otwierający bazę przy pierwszym dostępie przez getter [database].
//
// Zajęcia trzymamy dla KAŻDEGO szablonu planu osobno (kolumna template_id):
// aktywny szablon i pozostałe są odświeżane przy każdym syncu
// ([CacheService.syncLectures]), więc przełączenie szablonu pokazuje plan od
// razu, także bez internetu. Odczyty i czyszczenie bez podanego szablonu
// dotyczą AKTYWNEGO — Home, Zajęcia, widżety i „Moje notatki" nie muszą
// wiedzieć o szablonach. Bez szablonu (pominięty onboarding) wiersze mają
// template_id NULL.
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:flutter/foundation.dart';
import 'package:plan_pm/api/models/news_model.dart';
import 'package:plan_pm/global/notifiers/plan_templates_notifier.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._constructor();
  static Database? _db;

  DatabaseService._constructor();

  static const int dbVersion = 3;

  /// „Wszystkie" newsy — limit dla pełnej listy (zakładka Nowości).
  static const int newsLimitAll = 9999;

  // Ostatni odczyt każdej tabeli — widżety podają go jako
  // `FutureBuilder.initialData`, więc po starcie i przy odświeżeniu rysują
  // się od razu z danymi zamiast klatki szkieletu (odczyt SQLite trwa
  // 1–2 klatki i treść „skakała"). Kasowany przy czyszczeniu tabeli, żeby po
  // zmianie roli/grup nie mignęły stare zajęcia. Rozgrzewa go
  // `app_initialization.dart`, zanim zdejmie splash.
  List<LectureModel>? _lastLectures;
  String? _lastLecturesTemplateId;
  List<NewsModel>? _lastNews;
  int _lastNewsLimit = 0;

  /// Szablon, którego plan pokazuje aplikacja.
  static String? get _activeTemplateId =>
      planTemplatesNotifier.value.activeId;

  /// Ostatni odczyt planu AKTYWNEGO szablonu (po przełączeniu szablonu
  /// odczyt poprzedniego nie jest zwracany).
  List<LectureModel>? get lastLectures =>
      _lastLecturesTemplateId == _activeTemplateId ? _lastLectures : null;

  /// Ostatnio odczytane newsy przycięte do [limit] — albo `null`, gdy
  /// poprzedni odczyt był węższy i nie wiadomo, czy w tabeli jest ich więcej.
  List<NewsModel>? lastNews(int limit) {
    final news = _lastNews;
    if (news == null) return null;
    if (limit > _lastNewsLimit && news.length >= _lastNewsLimit) return null;
    return news.take(limit).toList();
  }

  // Lectures
  static const String _lecturesTableName = "lectures";
  static const String _lecturesIdColumnName = "id";
  static const String _lecturesNameColumnName = "name";
  static const String _lecturesStartTimeColumnName = "start_time";
  static const String _lecturesEndTimeColumnName = "end_time";
  static const String _lecturesRoomColumnName = "room";
  static const String _lecturesBuildingColumnName = "building";
  static const String _lecturesLocationColumnName = "location";
  static const String _lecturesProfessorColumnName = "professor";
  static const String _lecturesGroupColumnName = "group_name";
  static const String _lecturesDurationColumnName = "duration";
  static const String _lecturesDateColumnName = "date";
  static const String _lecturesNotesColumnName = "notes";
  static const String _lecturesProgramNameColumnName = "program_name";
  static const String _lecturesYearColumnName = "year";
  static const String _lecturesDegreeLevelColumnName = "degree_level";
  static const String _lecturesTemplateIdColumnName = "template_id";

  // News
  static const String _newsTableName = "news";
  static const String _newsIdColumnName = "id";
  static const String _newsCreatedAtColumnName = "created_at";
  static const String _newsImageUrlColumnName = "image_url";
  static const String _newsContentColumnName = "content";
  static const String _newsMessageTypeColumnName = "messageType";
  static const String _newsTitleColumnName = "title";

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await getDatabase();
    return _db!;
  }

  /// `ALTER TABLE … ADD COLUMN` tylko, gdy kolumny jeszcze nie ma. Baza
  /// mogła ją już mieć przy niższym numerze wersji — starsza wersja
  /// aplikacji otwarta na nowszej bazie (np. build z innego brancha na tym
  /// samym urządzeniu) obniża numer, ale kolumn nie usuwa, i migracja
  /// padała na „duplicate column name", a z nią cały odczyt bazy.
  static Future<void> _addColumnIfMissing(
    Database db,
    String column,
    String type,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($_lecturesTableName)');
    if (columns.any((c) => c['name'] == column)) return;
    await db.execute('ALTER TABLE $_lecturesTableName ADD COLUMN $column $type');
  }

  /// Testy: zamyka bazę i otwiera kolejną od zera.
  @visibleForTesting
  Future<void> resetForTest() async {
    await _db?.close();
    _db = null;
    _lastLectures = null;
    _lastNews = null;
  }

  Future<Database> getDatabase() async {
    final databaseDirPath = await getDatabasesPath();
    final databasePath = join(databaseDirPath, "master_db.db");

    final database = await openDatabase(
      databasePath,
      version: dbVersion,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _addColumnIfMissing(db, _lecturesProgramNameColumnName, 'TEXT');
          await _addColumnIfMissing(db, _lecturesYearColumnName, 'INTEGER');
          await _addColumnIfMissing(db, _lecturesDegreeLevelColumnName, 'TEXT');
        }
        if (oldVersion < 3) {
          // Stare wiersze nie wiedzą, do którego szablonu należą — start i
          // tak synchronizuje plan od nowa.
          await db.delete(_lecturesTableName);
          await _addColumnIfMissing(db, _lecturesTemplateIdColumnName, 'TEXT');
        }
      },
      onCreate: (db, version) async {
        await db.execute('''
        CREATE TABLE $_lecturesTableName (
          $_lecturesIdColumnName INTEGER PRIMARY KEY AUTOINCREMENT,
          $_lecturesNameColumnName TEXT NOT NULL,
          $_lecturesStartTimeColumnName TEXT,
          $_lecturesEndTimeColumnName TEXT,
          $_lecturesRoomColumnName TEXT,
          $_lecturesBuildingColumnName TEXT,
          $_lecturesLocationColumnName TEXT,
          $_lecturesProfessorColumnName TEXT,
          $_lecturesGroupColumnName TEXT,
          $_lecturesDurationColumnName TEXT,
          $_lecturesDateColumnName INTEGER,
          $_lecturesNotesColumnName TEXT,
          $_lecturesProgramNameColumnName TEXT,
          $_lecturesYearColumnName INTEGER,
          $_lecturesDegreeLevelColumnName TEXT,
          $_lecturesTemplateIdColumnName TEXT
        );
        ''');
        await db.execute('''
        CREATE TABLE $_newsTableName(
          $_newsIdColumnName INTEGER PRIMARY KEY AUTOINCREMENT,
          $_newsCreatedAtColumnName INTEGER NOT NULL,
          $_newsTitleColumnName TEXT,
          $_newsContentColumnName TEXT,
          $_newsMessageTypeColumnName TEXT,
          $_newsImageUrlColumnName TEXT
        );
        ''');
      },
    );
    return database;
  }

  /// Warunek WHERE dla planu szablonu [templateId] (NULL = bez szablonu).
  static (String, List<Object?>) _templateWhere(String? templateId) =>
      templateId == null
      ? ('$_lecturesTemplateIdColumnName IS NULL', const [])
      : ('$_lecturesTemplateIdColumnName = ?', [templateId]);

  /// Podmienia plan szablonu [templateId] na [lectures] w jednej transakcji —
  /// odczyt nigdy nie widzi planu w połowie zapisu.
  Future<void> replaceTemplateLectures(
    String? templateId,
    List<LectureModel> lectures,
  ) async {
    final db = await database;
    final (where, args) = _templateWhere(templateId);
    await db.transaction((txn) async {
      await txn.delete(_lecturesTableName, where: where, whereArgs: args);
      final batch = txn.batch();
      for (final lecture in lectures) {
        batch.insert(_lecturesTableName, {
          _lecturesNameColumnName: lecture.name,
          _lecturesStartTimeColumnName: lecture.startTime,
          _lecturesEndTimeColumnName: lecture.endTime,
          _lecturesRoomColumnName: lecture.room,
          _lecturesBuildingColumnName: lecture.building,
          _lecturesLocationColumnName: lecture.location,
          _lecturesProfessorColumnName: lecture.professor,
          _lecturesGroupColumnName: lecture.group,
          _lecturesDurationColumnName: lecture.duration,
          _lecturesDateColumnName: lecture.date.toUtc().millisecondsSinceEpoch,
          _lecturesNotesColumnName: lecture.notes,
          _lecturesProgramNameColumnName: lecture.programName,
          _lecturesYearColumnName: lecture.year,
          _lecturesDegreeLevelColumnName: lecture.degreeLevel,
          _lecturesTemplateIdColumnName: templateId,
        });
      }
      await batch.commit(noResult: true);
    });
    if (templateId == _lastLecturesTemplateId) _lastLectures = null;
  }

  /// Czyści plan AKTYWNEGO szablonu (zmiana planu w Ustawieniach, zmiana roli).
  Future<int> clearLectures() => clearTemplateLectures(_activeTemplateId);

  /// Czyści plan szablonu [templateId] (np. usuniętego).
  Future<int> clearTemplateLectures(String? templateId) async {
    if (templateId == _lastLecturesTemplateId) _lastLectures = null;
    final db = await database;
    final (where, args) = _templateWhere(templateId);
    return db.delete(_lecturesTableName, where: where, whereArgs: args);
  }

  /// Czyści plany wszystkich szablonów (nowa wersja aplikacji, „Wyczyść
  /// pamięć podręczną").
  Future<int> clearAllLectures() async {
    _lastLectures = null;
    final db = await database;
    return db.delete(_lecturesTableName);
  }

  Future<int> clearNews() async {
    _lastNews = null;
    final db = await database;
    return await db.delete(_newsTableName);
  }

  /// Plan szablonu [templateId] — domyślnie AKTYWNEGO.
  Future<List<LectureModel>> fetchLectures({String? templateId}) async {
    final id = templateId ?? _activeTemplateId;
    final db = await database;
    final (where, args) = _templateWhere(id);
    final data = await db.query(
      _lecturesTableName,
      where: where,
      whereArgs: args,
      orderBy: '$_lecturesDateColumnName ASC, $_lecturesStartTimeColumnName ASC',
    );
    final lectures = data.map((row) {
      final date = DateTime.fromMillisecondsSinceEpoch(
        row[_lecturesDateColumnName] as int,
      );
      return LectureModel(
        id: row[_lecturesIdColumnName].toString(),
        name: row[_lecturesNameColumnName] as String,
        startTime: row[_lecturesStartTimeColumnName] as String,
        endTime: row[_lecturesEndTimeColumnName] as String,
        room: row[_lecturesRoomColumnName] as String?,
        building: row[_lecturesBuildingColumnName] as String?,
        location: row[_lecturesLocationColumnName] as String?,
        professor: row[_lecturesProfessorColumnName] as String?,
        group: row[_lecturesGroupColumnName] as String,
        duration: row[_lecturesDurationColumnName] as String,
        date: date,
        notes: row[_lecturesNotesColumnName] as String?,
        programName: row[_lecturesProgramNameColumnName] as String?,
        year: row[_lecturesYearColumnName] as int?,
        degreeLevel: row[_lecturesDegreeLevelColumnName] as String?,
      );
    }).toList();
    // Ostatni odczyt trzymamy tylko dla aktywnego szablonu — odczyt planu
    // innego szablonu (sync w tle) nie może go nadpisać.
    if (templateId == null) {
      _lastLecturesTemplateId = id;
      _lastLectures = lectures;
    }
    return lectures;
  }

  Future<int> addNews({
    int? id,
    required DateTime createdAt,
    required String title,
    String? imageUrl,
    required String content,
    required String messageType,
  }) async {
    final db = await database;
    final Map<String, dynamic> values = {
      _newsIdColumnName: ?id,
      _newsTitleColumnName: title,
      _newsCreatedAtColumnName: createdAt.toUtc().millisecondsSinceEpoch,
      _newsImageUrlColumnName: imageUrl,
      _newsContentColumnName: content,
      _newsMessageTypeColumnName: messageType,
    };
    return await db.insert(
      _newsTableName,
      values,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<NewsModel>> fetchNews({int limit = 5}) async {
    final db = await database;
    final data = await db.query(
      _newsTableName,
      orderBy: '$_newsCreatedAtColumnName DESC',
      limit: limit,
    );
    _lastNewsLimit = limit;
    return _lastNews = data.map((row) {
      final createdAt = DateTime.fromMillisecondsSinceEpoch(
        row[_newsCreatedAtColumnName] as int,
      );
      return NewsModel(
        id: row[_newsIdColumnName].toString(),
        title: row[_newsTitleColumnName] as String,
        createdAt: createdAt,
        imageUrl: row[_newsImageUrlColumnName] as String?,
        content: row[_newsContentColumnName] as String? ?? '',
        messageType: row[_newsMessageTypeColumnName] as String? ?? '',
      );
    }).toList();
  }
}
