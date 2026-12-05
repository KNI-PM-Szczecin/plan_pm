// Przechodzi przez wszystkie ekrany aplikacji i robi zrzut każdego — materiał
// do Figmy (standaryzacja designu), nie do App Store.
//
// Zrzuty robi host (`tool/figma_screens/shot_server.py` → `simctl io
// screenshot`), bo flutterowy takeScreenshot gubi status bar i natywne
// platform views (CNButton, CNTabBar). Całość odpala
// `tool/figma_screens/run.sh`.
//
//   --dart-define=SHOT_ROLE=student|lecturer
//   --dart-define=SHOT_LECTURER=<fragment nazwiska>   (domyślnie pierwszy z listy)

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:preload_page_view/preload_page_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:plan_pm/api/models/announcement_model.dart';
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/utils/routing.dart';
import 'package:plan_pm/global/widgets/announcement_dialog.dart';
import 'package:plan_pm/main.dart' as app;
import 'package:plan_pm/pages/lecturer/lecturer_selection_page.dart';
import 'package:plan_pm/pages/settings/about_page.dart';
import 'package:plan_pm/pages/settings/appearance_page.dart';
import 'package:plan_pm/pages/settings/language_page.dart';
import 'package:plan_pm/pages/settings/settings_page.dart';
import 'package:plan_pm/pages/welcome/gdpr_consent_page.dart';
import 'package:plan_pm/pages/welcome/group_selection_page.dart';
import 'package:plan_pm/pages/welcome/input_page.dart';
import 'package:plan_pm/pages/welcome/role_selection_page.dart';
import 'package:plan_pm/pages/welcome/welcome_page.dart';
import 'package:plan_pm/service/database_service.dart';

const _role = String.fromEnvironment('SHOT_ROLE', defaultValue: 'student');
const _lecturerQuery = String.fromEnvironment('SHOT_LECTURER');

// Informatyka, 2. rok, stacjonarne, inż. — kody grup ze snapshotu produkcji
// (test/fixtures/availability_snapshot.json).
const _studentPrefs = <String, Object>{
  'course': '',
  'faculty': 'Informatyki i Telekomunikacji',
  'degree_course': 'Informatyka',
  'specialisation': '',
  'year': 2,
  'study_mode': 'S',
  'degree_level': 'inż.',
  'groups': [
    'A01/INF/2025/2026 ZS',
    'C01/INF/2025/2026 ZS',
    'L01/INF/2025/2026 ZS',
  ],
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Testowa baza włącza baner DEBUG (debugShowCheckedModeBanner: kUseTestDb).
  WidgetsApp.debugAllowBannerOverride = false;

  testWidgets(
    'figma: zrzuty wszystkich ekranów ($_role)',
    (tester) async {
      await _seedPrefs();

      app.main();
      await _settle(tester, seconds: 2);

      if (_role == 'lecturer') {
        await _lecturerOnboarding(tester);
      }
      await _waitFor(tester, find.byType(PreloadPageView), seconds: 30);

      // Puste stany z prawdziwej (testowej) bazy — zanim podmienimy cache.
      await _dismissAnnouncement(tester, '${_role}_light');
      await _emptyStates(tester, '${_role}_light');

      // Testowa baza nie ma zajęć ani newsów, więc do Figmy wstrzykujemy
      // realistyczny tydzień do lokalnego SQLite, z którego czytają widoki.
      await _injectFakeData();
      // Home i newsy czytają SQLite raz, w initState — świeży home (tak jak
      // robi to aplikacja po onboardingu) pokaże wstrzyknięte dane.
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamedAndRemoveUntil('/home', (_) => false);
      await _waitFor(tester, find.byType(PreloadPageView));
      await _settle(tester);

      for (final theme in [ThemeMode.light, ThemeMode.dark]) {
        await themeNotifier.setTheme(theme);
        await _settle(tester);
        await _walk(tester, '${_role}_${theme.name}');
      }
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

Future<void> _seedPrefs() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  final version = (await PackageInfo.fromPlatform()).version;
  // Bez tego przy starcie wyskakuje "Co nowego" — zrzucamy go osobno, z sidebara.
  await prefs.setString('last_app_version', version);
  await prefs.setString('last_whats_new_version', version);
  await prefs.setString('locale', 'pl');
  await prefs.setString('theme_mode', 'light');
  await prefs.setBool('skip_welcome', true);
  await prefs.setString('app_mode', _role);

  if (_role == 'student') {
    for (final e in _studentPrefs.entries) {
      switch (e.value) {
        case final String v:
          await prefs.setString(e.key, v);
        case final int v:
          await prefs.setInt(e.key, v);
        case final List<String> v:
          await prefs.setStringList(e.key, v);
      }
    }
  }
  // Wykładowca: brak lecturer_id → app_initialization pokazuje RoleSelectionPage,
  // więc przechodzimy prawdziwy onboarding (i przy okazji go zrzucamy).
}

Future<void> _lecturerOnboarding(WidgetTester tester) async {
  await _waitFor(tester, find.byType(RoleSelectionPage));
  await _shot(tester, 'lecturer_light_onboarding_role');

  await tester.tap(find.byIcon(LucideIcons.monitor));
  await _waitFor(tester, find.byType(LecturerSelectionPage), seconds: 20);
  await _shot(tester, 'lecturer_light_onboarding_lecturer_list');

  if (_lecturerQuery.isNotEmpty) {
    await tester.enterText(find.byType(TextField), _lecturerQuery);
    await _settle(tester);
    if (find.byType(ListView).evaluate().isEmpty) {
      debugPrint('figma: brak "$_lecturerQuery" w bazie — biorę pierwszego');
      await tester.enterText(find.byType(TextField), '');
      await _settle(tester);
    }
  }
  final tiles = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(GestureDetector),
  );
  await tester.tap(tiles.first);
  await _settle(tester);
  await _shot(tester, 'lecturer_light_onboarding_lecturer_selected');

  await tester.tap(find.byType(FilledButton));
  await _settle(tester, seconds: 3);
}

Future<void> _emptyStates(WidgetTester tester, String p) async {
  final pager = tester
      .widget<PreloadPageView>(find.byType(PreloadPageView))
      .controller;
  for (final (i, name) in [(0, 'home'), (1, 'lectures'), (2, 'news')]) {
    pager.jumpToPage(i);
    await _settle(tester);
    await _shot(tester, '${p}_90_empty_$name');
  }
  pager.jumpToPage(0);
  await _settle(tester);
}

Future<void> _injectFakeData() async {
  final db = DatabaseService.instance;
  await db.clearLectures();
  await db.clearNews();

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final nextMonday = today.add(Duration(days: 8 - today.weekday));

  // (dzień: 0 = dziś, 1-5 = pon-pt następnego tygodnia; start; koniec;
  //  przedmiot; grupa; prowadzący; sala; uwagi)
  const week = [
    (
      0,
      '08:00',
      '09:30',
      'Bazy danych',
      'A01',
      'dr inż. Anna Nowak',
      '176',
      null,
    ),
    (
      0,
      '09:45',
      '11:15',
      'Programowanie obiektowe',
      'L01',
      'mgr inż. Piotr Zieliński',
      '312',
      null,
    ),
    (
      0,
      '11:30',
      '13:00',
      'Sieci komputerowe',
      'C01',
      'dr hab. inż. Marek Wiśniewski',
      '210',
      null,
    ),
    (
      0,
      '13:15',
      '14:45',
      'Matematyka dyskretna',
      'A01',
      'dr Katarzyna Lewandowska',
      '101',
      null,
    ),
    (
      1,
      '08:00',
      '09:30',
      'Systemy operacyjne',
      'A01',
      'dr inż. Tomasz Kamiński',
      '176',
      null,
    ),
    (
      1,
      '09:45',
      '11:15',
      'Systemy operacyjne',
      'L01',
      'mgr inż. Ewa Dąbrowska',
      '314',
      null,
    ),
    (
      1,
      '11:30',
      '13:00',
      'Inżynieria oprogramowania',
      'C01',
      'dr inż. Anna Nowak',
      '205',
      'Zajęcia odwołane',
    ),
    (
      2,
      '10:00',
      '11:30',
      'Bazy danych',
      'L01',
      'mgr inż. Piotr Zieliński',
      '312',
      null,
    ),
    (
      2,
      '11:45',
      '13:15',
      'Grafika komputerowa',
      'L01',
      'dr inż. Michał Wójcik',
      '318',
      'Godziny rektorskie',
    ),
    (
      3,
      '08:00',
      '09:30',
      'Sieci komputerowe',
      'A01',
      'dr hab. inż. Marek Wiśniewski',
      '176',
      null,
    ),
    (
      3,
      '09:45',
      '11:15',
      'Programowanie obiektowe',
      'A01',
      'dr inż. Tomasz Kamiński',
      '101',
      null,
    ),
    (
      3,
      '11:30',
      '13:00',
      'Język angielski',
      'C01',
      'mgr Joanna Kaczmarek',
      '22',
      null,
    ),
    (
      3,
      '13:15',
      '14:45',
      'Sieci komputerowe',
      'L01',
      'mgr inż. Ewa Dąbrowska',
      '316',
      null,
    ),
    (
      4,
      '09:45',
      '11:15',
      'Matematyka dyskretna',
      'C01',
      'dr Katarzyna Lewandowska',
      '203',
      null,
    ),
    (
      4,
      '11:30',
      '13:00',
      'Inżynieria oprogramowania',
      'A01',
      'dr inż. Anna Nowak',
      '176',
      null,
    ),
    (
      5,
      '08:00',
      '09:30',
      'Grafika komputerowa',
      'A01',
      'dr inż. Michał Wójcik',
      '101',
      null,
    ),
  ];

  int minutes(String hhmm) {
    final [h, m] = hhmm.split(':').map(int.parse).toList();
    return h * 60 + m;
  }

  // Plan aktywnego szablonu — tak samo zapisuje go sync.
  await db.replaceTemplateLectures(planTemplatesNotifier.value.activeId, [
    for (final (day, start, end, name, group, prof, room, notes) in week)
      LectureModel(
        id: '0',
        name: name,
        startTime: start,
        endTime: end,
        room: room,
        building: 'Wały Chrobrego',
        location: 'Wały Chrobrego $room',
        professor: prof,
        group: '$group/INF/2025/2026 ZS',
        duration: '${minutes(end) - minutes(start)} min',
        date: (day == 0 ? today : nextMonday.add(Duration(days: day - 1)))
            .add(Duration(minutes: minutes(start))),
        notes: notes,
        programName: 'Informatyka',
        year: 2,
        degreeLevel: 'inż.',
      ),
  ]);

  const news = [
    (
      0,
      'Inauguracja roku akademickiego 2026/2027',
      'Wydarzenie',
      '<p>Zapraszamy na uroczystą inaugurację roku akademickiego, która odbędzie się <b>1 października o godz. 10:00</b> w auli przy Wałach Chrobrego.</p><p>Po części oficjalnej zapraszamy na spotkanie z samorządem studenckim.</p>',
    ),
    (
      1,
      'Zmiana godzin pracy dziekanatu',
      'Komunikat',
      '<p>W pierwszym tygodniu semestru dziekanat Wydziału Informatyki i Telekomunikacji będzie czynny w godzinach <b>8:00–15:00</b>.</p>',
    ),
    (
      3,
      'Zapisy na zajęcia z wychowania fizycznego',
      'Ważne',
      '<p>Zapisy na zajęcia WF ruszają w poniedziałek o 12:00. Liczba miejsc w poszczególnych grupach jest ograniczona.</p>',
    ),
    (
      6,
      'Nowa wersja aplikacji Plan PM',
      'Aktualizacja',
      '<p>Poprawiliśmy wybór grup i dodaliśmy przedmioty obieralne. Dziękujemy za wszystkie zgłoszenia!</p>',
    ),
  ];
  for (final (daysAgo, title, type, content) in news) {
    await db.addNews(
      createdAt: now.subtract(Duration(days: daysAgo, hours: 2)),
      title: title,
      content: content,
      messageType: type,
    );
  }
}

/// Jeden pełny obchód ekranów w bieżącym motywie.
Future<void> _walk(WidgetTester tester, String p) async {
  NavigatorState nav() =>
      tester.state<NavigatorState>(find.byType(Navigator).first);
  PreloadPageController pager() =>
      tester.widget<PreloadPageView>(find.byType(PreloadPageView)).controller;

  Future<void> push(Widget page, String name, {int seconds = 1}) async {
    nav().push(appRoute((_) => page));
    await _settle(tester, seconds: seconds);
    // Input/Grupy dociągają dane z sieci — czekamy, aż zniknie "Ładowanie…".
    for (var i = 0; i < 40; i++) {
      if (find.textContaining('Ładowanie').evaluate().isEmpty) break;
      await tester.pump(const Duration(milliseconds: 500));
    }
    await _settle(tester);
    await _shot(tester, '${p}_$name');
    nav().pop();
    await _settle(tester);
  }

  await _dismissAnnouncement(tester, p);

  // ── Zakładki ────────────────────────────────────────────────────────
  pager().jumpToPage(0);
  await _settle(tester);
  await _shot(tester, '${p}_01_home');

  pager().jumpToPage(1);
  await _settle(tester);
  await _shot(tester, '${p}_02_lectures_today');
  await _goToFirstLectureDay(tester);
  await _shot(tester, '${p}_03_lectures_first_day');
  final card = find.byWidgetPredicate(
    (w) => w.runtimeType.toString() == 'Lecture',
  );
  if (card.evaluate().isNotEmpty) {
    await tester.tap(card.first);
    await _settle(tester);
    await _shot(tester, '${p}_03b_lecture_expanded');
  }
  // Stany specjalne kart: wtorek = odwołane, środa = godziny rektorskie.
  for (final (day, name) in [('Wt', 'canceled'), ('Śr', 'rector_hours')]) {
    await tester.tap(find.text(day).last);
    await _settle(tester);
    await _shot(tester, '${p}_03c_lectures_$name');
  }

  pager().jumpToPage(2);
  await _settle(tester, seconds: 2);
  await _shot(tester, '${p}_04_news');
  final newsCard = find.byWidgetPredicate(
    (w) => w.runtimeType.toString() == 'NewsCard',
  );
  if (newsCard.evaluate().isNotEmpty) {
    await tester.tap(newsCard.first);
    await _settle(tester, seconds: 2);
    await _shot(tester, '${p}_05_news_full');
    nav().pop();
    await _settle(tester);
  }
  pager().jumpToPage(0);
  await _settle(tester);

  // ── Sidebar ─────────────────────────────────────────────────────────
  await tester.flingFrom(const Offset(5, 400), const Offset(300, 0), 1500);
  await _settle(tester);
  await _shot(tester, '${p}_06_sidebar');
  await tester.tap(find.byIcon(LucideIcons.activity));
  await _settle(tester);
  await _shot(tester, '${p}_07_external_link');
  nav().pop();
  await _settle(tester);

  // ── Ustawienia ──────────────────────────────────────────────────────
  await push(const SettingsPage(), '10_settings');
  await push(const AppearancePage(), '11_appearance');
  await push(const LanguagePage(), '12_language');
  await push(const AboutPage(), '13_about');

  // ── Dialogi ─────────────────────────────────────────────────────────
  for (final type in ['info', 'warning', 'update']) {
    showDialog<void>(
      context: tester.element(find.byType(PreloadPageView)),
      barrierDismissible: false,
      builder: (_) => AnnouncementDialog(announcement: _announcement(type)),
    );
    await _settle(tester);
    await _shot(tester, '${p}_20_announcement_$type');
    nav().pop();
    await _settle(tester);
  }

  // ── Onboarding (jako pojedyncze ekrany) ─────────────────────────────
  await push(const WelcomePage(), '30_onboarding_welcome');
  await push(const RoleSelectionPage(), '31_onboarding_role');
  await push(GdprConsentPage(onAccepted: () {}), '32_onboarding_gdpr');
  if (_role == 'student') {
    await push(const InputPage(), '33_onboarding_input', seconds: 3);
    await push(const GroupSelectionPage(), '34_onboarding_groups', seconds: 3);
  }
}

/// Chevronami do tygodnia z najbliższymi zajęciami i tap w ten dzień — dzisiaj
/// (przed startem semestru) plan bywa pusty, a do Figmy chcemy karty.
Future<void> _goToFirstLectureDay(WidgetTester tester) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final lectures = await DatabaseService.instance.fetchLectures();
  final upcoming =
      lectures
          .map((l) => DateTime(l.date.year, l.date.month, l.date.day))
          .where((d) => d.isAfter(today) && d.weekday <= DateTime.friday)
          .toList()
        ..sort();
  if (upcoming.isEmpty) return;
  final target = upcoming.first;
  DateTime monday(DateTime d) => d.subtract(Duration(days: d.weekday - 1));
  final weeks = monday(target).difference(monday(today)).inDays ~/ 7;
  for (var i = 0; i < weeks; i++) {
    await tester.tap(find.byIcon(LucideIcons.chevronRight));
    await tester.pumpAndSettle();
  }
  const days = ['Pon', 'Wt', 'Śr', 'Czw', 'Pt'];
  await tester.tap(find.text(days[target.weekday - 1]).last);
  await _settle(tester);
}

AnnouncementModel _announcement(String type) => AnnouncementModel(
  id: 'figma',
  title: switch (type) {
    'warning' => 'Uwaga!',
    'update' => 'Dostępna aktualizacja!',
    _ => 'Komunikat systemowy',
  },
  message: switch (type) {
    'warning' =>
      'Trwają prace serwisowe dla kierunku Mechatronika. Przepraszamy za utrudnienia.',
    'update' =>
      'Wprowadziliśmy nowe funkcje i poprawiliśmy wydajność. Zaktualizuj aplikację do najnowszej wersji, aby działała jeszcze lepiej.',
    _ => 'Mamy dla Ciebie ważną informację. Sprawdź szczegóły poniżej.',
  },
  type: type,
  storeUrl: 'https://example.com',
);

/// Prawdziwe ogłoszenie z backendu wyskakuje przy starcie — zrzucamy i zamykamy.
Future<void> _dismissAnnouncement(WidgetTester tester, String p) async {
  if (find.byType(AnnouncementDialog).evaluate().isEmpty) return;
  await _shot(tester, '${p}_00_announcement_live');
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester, {int seconds = 1}) async {
  try {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 4),
    );
  } on FlutterError {
    // Ekrany z nieskończoną animacją (np. WelcomePage) nigdy się nie "ustalą".
  }
  // Natywne platform views (glass) dorysowują się po klatce Fluttera.
  await Future<void>.delayed(Duration(milliseconds: 400 + 600 * seconds));
  await tester.pump();
}

Future<void> _waitFor(WidgetTester tester, Finder f, {int seconds = 10}) async {
  for (var i = 0; i < seconds * 2; i++) {
    if (f.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 500));
  }
  expect(f, findsWidgets, reason: 'nie doczekano się: $f');
}

Future<void> _shot(WidgetTester tester, String name) async {
  final client = HttpClient();
  try {
    final req = await client.get('127.0.0.1', 8765, '/shot?name=$name');
    final res = await req.close();
    await res.drain<void>();
    expect(res.statusCode, 200, reason: 'shot_server nie zrobił zrzutu $name');
  } finally {
    client.close();
  }
}
