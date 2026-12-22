# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

# Plan PM

Aplikacja mobilna (Flutter) planu zajęć dla Politechniki Morskiej w Szczecinie, z backendem Python do scrappowania i przetwarzania danych. Open-source, obsługuje studentów i wykładowców.

---

## Struktura repozytorium

```
plan_pm/
├── frontend/          # Aplikacja Flutter (iOS + Android)
├── backend/           # Pipeline Python (scraping → Supabase)
├── scripts/           # switch_env.py — przełącza tryb test/prod
├── docs/              # Dokumentacja deploymentu
└── .github/workflows/ # CI/CD (deploy, walidacje)
```

---

## Frontend (Flutter)

### Uruchamianie

```bash
cd frontend
flutter pub get
flutter run
```

Lokalizacje generuje się po zmianie plików `.arb`:
```bash
flutter gen-l10n
```

### Wersja

`pubspec.yaml` → `version: X.Y.Z+build` — **oba człony muszą być wyższe niż na branchu `deployment` przy PR**.

### Kluczowe pliki

| Plik | Rola |
|------|------|
| `lib/main.dart` | Inicjalizacja Supabase, notifierów, splash screen |
| `lib/app.dart` | Root `MaterialApp` — tema, lokalizacja, routing |
| `lib/app_initialization.dart` | Logika startowa: sprawdza wersję, ładuje prefs, syncuje dane |
| `lib/env_config.dart` | Flagi debug (zarządzane przez `scripts/switch_env.py`) |
| `lib/secrets.dart` | Klucze Supabase (generowany w CI, nie commitować ręcznie) |
| `CHANGELOG.md` | Release notes — **max 500 znaków na język**, format `## X.Y.Z → ### pl-PL / ### en-US` |

### Architektura

**State management:** `ValueNotifier` + `ValueListenableBuilder` — brak Providera/Riverpoda.

Notifery (`lib/global/notifiers/`):
- `themeNotifier` — jasny/ciemny/systemowy motyw
- `accentColorNotifier` — kolor akcentu
- `eventColorStyleNotifier` — styl kolorów kart zajęć
- `localeNotifier` — język (pl/en/uk)
- `sevenDayModeNotifier` — tryb 7-dniowy (domyślnie dla wykładowców)

**Dwa tryby aplikacji** (`AppMode` w `lib/global/models/app_mode.dart`):
- `AppMode.student` — dane w statycznym `Student` (wydział, kierunek, rok, grupy)
- `AppMode.lecturer` — dane w statycznym `Lecturer` (id, name, title)

Tryb persystowany w SharedPreferences, ładowany w `app_initialization.dart`.

**Dostępność kombinacji studiów (onboarding):**

`ProgramAvailability` ([`lib/service/program_availability.dart`](frontend/lib/service/program_availability.dart))
łączy drzewko struktury (`v_academic_structure`) z planami, które **mają grupy**
(`v_unique_groups`), i to po tym kaskaduje `InputPage` — nie po samym drzewku.
Powód: od 2. roku plan jest wystawiany pod nazwą **specjalizacji**, nie kierunku,
więc z samego drzewka dało się złożyć zestaw bez ani jednej grupy.

- Dopasowanie idzie po nazwie (jedyny wspólny klucz): normalizacja białych znaków
  + lowercase, a końcówka językowa (`ang.`) odcinana do osobnego wariantu.
  Znacznik jest **kanonizowany** do `ang.`: uczelnia pisze go w każdym roczniku
  inaczej (`ANG`, `ANG.`, `ang.` — jedna ścieżka Transportu Morskiego, scrape
  24.09.2026), a z niego powstaje `specialisationKey`. Surowy dawał trzy pozycje
  jednej ścieżki. `programName` zostaje 1:1 z bazą.
- Zapisujemy `programName` z bazy **1:1** (`Student.specialisation`/`degreeCourse`),
  żeby `.eq("program_name", …)` trafiało też przy nazwie z podwójną spacją.
- Wymiar z jedną możliwą wartością wybiera się sam; niedostępne lata/stopnie/tryby
  są wyszarzone, nie ukryte.
- Plan, którego nazwa nie pasuje do żadnego węzła struktury, trafia do
  `unmatchedProgramNames` — to samo liczy backendowy `structure_check`.
- Testy: [`test/program_availability_test.dart`](frontend/test/program_availability_test.dart)
  — jeden test na każdy kierunek, na snapshocie produkcji
  (`test/fixtures/availability_snapshot.json`, regeneracja:
  `backend/scripts/dump_availability_fixture.py`).

**Wybór grup (`group_categories.dart`):**

Kod grupy to `KOD/PULA/ROCZNIK`, np. `P0A04/WIET/2024/2025 ZS`.
[`buildGroupSections`](frontend/lib/service/group_categories.dart) dzieli grupy na sekcje:
audytorium / ćwiczenia / laboratoria / projekt / symulator / inne oraz **przedmioty
obieralne** (pula `WIET`, kod `P0<litera><numer>`). Ekran ma sekcję na rodzaj zajęć,
w niej pastylki z kodami (`AppGroupChip`, te same co w „Wybrane grupy" w ustawieniach)
**wielokrotnego wyboru**, wprost na tle, w siatce **po 4 w rzędzie** (równe szerokości, zaokrąglone rogi 12,
za długi kod się zmniejsza), a w nagłówku akcję „Zaznacz wszystkie" / „Odznacz wszystkie"
(od 2 grup). Pastylki wróciły zamiast menu z redesignu (11.2026): menu chowało wybór
i przy kilku grupach wymagało wielu tapnięć. Ekran startuje od pustego wyboru (pusta
lista = plan całego rocznika), ale `Student.selectedGroups` ustawia **dopiero przy
zapisie** — wyjście „wstecz" zostawia zapisane grupy (test:
`test/group_selection_page_test.dart`). Wcześniej kategoria brała pierwszą literę
kodu, więc grupa projektowa i cała pula obieralnych trafiały do jednego worka „Inne"
z jednym slotem, a plan wychodził niepełny (3 zgłoszenia); potem jeden slot na rodzaj
zajęć rocznika też okazał się za mały — uczelnia dzieli grupy per przedmiot (AiR 1. rok:
P01–P06, student jest w kilku projektowych naraz; 11.2026). Zapytanie o zajęcia używa
`inFilter("group", …)`, więc backend nie wymagał zmian.
Testy: [`test/group_categories_test.dart`](frontend/test/group_categories_test.dart) —
po jednym teście na każdy plan z obieralnymi, na kodach ze snapshotu produkcji.

**Litera O zamiast zera:** uczelnia miejscami wpisuje `LO2`, `AO1`, `PO1` (m.in.
PSM 2023/24, cały rocznik OiZwGM). Przy klasyfikacji O przed cyfrą czytamy jak
zero, ale `full` i etykieta zostają surowe. **Nie normalizować tego w parserze**:
kod grupy jest kluczem `inFilter("group", …)` i siedzi zapisany u studentów —
zmiana w bazie po cichu wycięłaby im zajęcia tej grupy z planu (regresja 1.3.0,
naprawiona w 1.3.1).

**Przepływ danych:**
```
BackendService.fetchLectures() [Supabase]
        ↓
CacheService.syncLectures/syncNews() — zawsze wywołuj OBA razem
        ↓
DatabaseService [SQLite lokalny cache]
        ↓
Widgety czytają z DatabaseService → opcjonalnie WidgetService.pushTodayLectures()
                                    pisze do natywnych home screen widgetów
```

> **Ważne:** `syncNews()` i `syncLectures()` muszą być wywoływane razem wszędzie, gdzie sync ma miejsce (onboarding, przełączanie roli, app_initialization). Pominięcie `syncNews()` powoduje brak aktualności przy pierwszym uruchomieniu.

> **Pusta odpowiedź backendu = brak zajęć.** `syncLectures()` czyści wtedy cache
> i widżet, zamiast zostawiać stare wiersze. Wcześniej zostawiał je „na wszelki
> wypadek", a po zmianie kierunku w `InputPage` stare grupy (np. `LO2/PSM/…`)
> nie pasowały do nowego zapytania, backend zwracał 0 i student oglądał plan
> poprzedniego kierunku do skutku. Dlatego `InputPage._continue` przy zmianie
> planu (kierunek/specjalizacja/rok/tryb/stopień) czyści też `groups` w prefs.

> **Startowy sync: równolegle i `retry: false`** (`startupSync` w `app_initialization.dart`).
> postgrest 2.x ponawia GET po **każdym** wyjątku (także brak DNS) 3 razy z
> backoffem 1 + 2 + 4 s — dwa syncy po kolei trzymały splash offline ~15 s.
> Na starcie jest cache, więc nieudany sync po prostu zostawia stary plan;
> pull-to-refresh i reszta wywołań zostają z retry. Test: `test/startup_sync_test.dart`.

> **Re-entrancy guard:** `CacheService.syncLectures()` i `syncNews()` cache'ują aktualnie trwający `Future`. Równoległe wywołania zwracają to samo Future zamiast startować drugi sync — chroni przed duplikacją w SQLite (każdy sync robi `clearLectures()` + insert loop na auto-incremented ID). Nie obchodź tego mechanizmu wywołując prywatne `_runLecturesSync`.

**Fetchowanie zajęć z SQLite:**
- `DatabaseService.fetchLectures()` zawsze używa `ORDER BY date ASC, start_time ASC`
- Kolor karty zajęć zależy od `idx` — licznika incremented w loopie budującym widgety. `idx` **musi być zadeklarowany wewnątrz callbacka FutureBuildera**, nie w `build()` — inaczej stale-while-revalidate przesuwa indeksy między renderami i kolory się zmieniają.

**Pierwsza klatka bez migania (ciepły cache odczytu + szkielety):**
- `DatabaseService` trzyma ostatni wynik `fetchLectures()`/`fetchNews()`
  (`lastLectures`, `lastNews(limit)`); `app_initialization.dart` rozgrzewa go
  po syncu, **zanim zejdzie splash**. `TodayLectures`, `NewsBuilder` i
  `LecturesPage` podają go jako `initialData`/cache stanu, więc po starcie
  rysują się od razu z danymi — wcześniej odczyt SQLite dawał 1–2 klatki
  „ładowania" i treść skakała. `clearLectures()`/`clearNews()` kasują snapshot,
  żeby po zmianie roli/grup nie mignęły stare dane.
- Pull-to-refresh na Home **nie tworzy sekcji na nowo** (`NewsBuilder` i
  `TodayLectures` słuchają `refreshNotifier` i trzymają starą listę do czasu
  nowej). Nie wracać do `NewsBuilder(key: ValueKey(refresh))`.
- Zimny start (brak snapshotu: pierwszy onboarding, zmiana roli) pokazuje
  szkielet o kształcie docelowej listy: `LectureListSkeleton`
  (`lecture_skeleton.dart` — prawdziwe karty `Lecture` z atrapą pod
  `Skeletonizer`) i `NewsCard.placeholder()`. `GenericLoading` usunięty.

### Struktura stron

```
lib/pages/
├── home/           # Ekran główny (dzisiejsze zajęcia + newsy)
│   ├── home_shell.dart        # Główna nawigacja (AppLargeTitleBar, BottomBar, Sidebar)
│   ├── home_page.dart         # RefreshIndicator + TodayLectures + NewsBuilder
│   └── utils/lecture_filters.dart  # getClosestLectures() — filtruje i sortuje
├── lectures/       # Pełny plan (widok dzienny/tygodniowy)
├── news/           # Feed aktualności
├── settings/       # Ustawienia (wygląd, język, rola, grupy, o aplikacji)
├── welcome/        # Onboarding (welcome → role → input → group_selection)
└── lecturer/       # Wybór wykładowcy
```

### Onboarding i przełączanie roli

**Pierwsza instalacja — student:**
`WelcomePage` → `NoticePage` → `RoleSelectionPage` → `InputPage` → `GroupSelectionPage` → home

**Pierwsza instalacja — wykładowca:**
`WelcomePage` → `NoticePage` → `RoleSelectionPage` → `LecturerSelectionPage` (przy `kDebugGdpr=true` najpierw `GdprConsentPage` — ekran zgody RODO; back = anuluj) → `onContinue`:
  1. Zapisz dane w SharedPreferences
  2. `AppModeManager.setMode(AppMode.lecturer)`
  3. `sevenDayModeNotifier.value = true`
  4. `DatabaseService.clearLectures()`
  5. `CacheService().syncLectures()` + `CacheService().syncNews()` ← oba!
  6. Nawiguj do `/home`

**`NoticePage` — wymóg uczelni (10.2026):** warunkowa zgoda JMR na udostępnianie
aplikacji wymaga informacji „od studentów dla studentów" (logo **KNI**, nie PM) i
zastrzeżenia, że wiążący jest plan na `plany.am.szczecin.pl`. Ekran z „Rozumiem"
zapisuje `unofficial_notice_acknowledged`; `app_initialization.dart` pokazuje go
raz każdemu, kto przeszedł onboarding wcześniej. Stale: `OfficialScheduleNote` pod
planem i sekcja „Źródło danych" w „O aplikacji". Nie usuwać bez zgody uczelni.

**Link do planu na stronie uczelni:** stopka `OfficialScheduleNote` otwiera plan
studenta (`/Plany/PlanyTokow/{flowId}`), nie stronę główną. Id toku to
`programs."flowId"`: mapper zna go dla każdego planu, scrapper dokłada go do
wpisu, parser trzyma go per „Plan dla toku" (ta sama nazwa pod dwoma id → większe,
nowsze), a `json2db` wysyła go tylko, gdy jest — osobną paczką, bo bulk upsert
postgresta bierze sumę kluczy i brakujący zapisałby `NULL`. Aplikacja pyta o
ścieżkę przy tapnięciu (`fetchActiveOfficialPlanPath`, 3 s, bez retry); brak id,
błąd albo timeout = strona główna. **Wykładowca** dostaje swój plan
(`/Plany/PlanyProwadzacych/{personId}`): numer
`teachers."personId"` przychodzi ze scrapera (link przy nazwisku), a wiersze, których
w nim nie ma, uzupełnia osobny moduł `lecturer_links` — przechodzi strony
prowadzących na stronie uczelni (id 1–1200, w 12.2026 zajęte 327–789) i dopasowuje
nagłówek „Plan dla prowadzącego: <tytuł> <imię nazwisko>": najpierw dokładnie
tytuł + nazwisko, potem samo nazwisko, gdy pasuje do jednej osoby (awans „mgr" →
„dr inż.", sklejony tytuł z parsera); to samo nazwisko pod dwoma id → większe.
Upsert pełnych wierszy, tylko zmienionych; mniej niż 50 stron = nic nie zapisuje.
Ekran zastrzeżenia i „O aplikacji" zostają przy stronie głównej. Testy:
`test/official_schedule_link_test.dart`, `backend/lecturer_links/test_lecturer_links.py`.

**Przełączanie roli w ustawieniach** (`role_info.dart`):
- Wykładowca → student: `_switchToStudent()` **nie zmienia trybu od razu** — tylko otwiera `InputPage(isRoleSwitch: true)`. Tryb zmienia się dopiero w `GroupSelectionPage.onConfirm/onSkip`.
- Student → wykładowca: `_switchToLecturer()` → `LecturerSelectionPage` → po wyborze: zmień tryb, sync obu cache.

**Wybór wykładowcy — jedna ścieżka** (`lib/global/utils/lecturer_flow.dart`):
`loadLecturers(context)` (pobranie listy; błąd sieci = snackbar + `null`) i
`applyLecturerSelection(context, item)` (prefs, tryb, tryb 7-dniowy, clear +
sync obu cache, `/home`). Używają jej onboarding, `RoleInfo` i `LecturerInfo`
— wcześniej trzy kopie bez obsługi błędów. `LecturerSelectionPage.onContinue`
zwraca `Future` i „Dalej" czeka na niego ze spinnerem (dubel tapnięcia robił
drugie `clearLectures()` w trakcie syncu). Porażka syncu po wyborze **nie cofa
wyboru** — dane są w prefs, pull-to-refresh dociągnie plan.

**Linki zewnętrzne** (`external_links.dart`): `openExternalLink` łapie też
`PlatformException` z `launchUrl` (zwraca `false`), a `openExternalLinkOrNotify`
pokazuje snackbar. Nie wołać `launchUrl` bezpośrednio w ekranach.

**„Kalendarz akademicki" w menu bocznym** (`ExternalLinks.academicYear`,
12.2026): otwiera `pm.szczecin.pl/pl/studenci/plany-zajec/org` — stałe
przekierowanie uczelni na listę „Organizacja roku akademickiego" w intranecie
(SharePoint, **logowanie kontem uczelni**), bieżący rok zawsze na górze.
Nie linkować do pliku: nazwa zmienia się co roku (`kalendarz 2025-2026.xls`,
`kalendarz screen.pdf`) i bez sesji jest przekierowanie na logowanie, więc
backend go nie pobierze. Publiczna jest tylko wersja angielska
(`/en/students/timetables/` → PDF, też bez stałej nazwy) — świadomie pominięta.
Etykieta jest krótka, bo pełna nazwa łamie wiersz na dwie linie. Test:
`test/sidebar_test.dart`.

### UI — wzorce

**Górne paski (`app_bar.dart`) — „scroll edge":** `CustomAppBar` (podstrony) i
`AppLargeTitleBar` (zakładki Home/Zajęcia/Nowości: przycisk menu + duży tytuł) są
przezroczyste, gdy treść jest na górze, a po przewinięciu pod pasek dostają
`ScrollEdgeBackground`: iOS — `BackdropFilter(blur 20)` + tło `alpha 0.92/0.5` + linia,
Android — pełne tło. Ekran musi mieć `extendBodyBehindAppBar: true`.
- `CustomAppBar` nasłuchuje sam (`ScrollNotificationObserver` Scaffoldu).
  `AppLargeTitleBar` **dostaje `scrolledUnder` z `home_shell.dart`**: zakładki
  siedzą w jednym Scaffoldzie i `PreloadPageView` trzyma wszystkie trzy, więc
  pasek słuchający sam widział ostatnio przewijaną zakładkę, a po zmianie
  zakładki zerował stan — tytuł „Nowości" lądował na zdjęciu newsa. Każdą
  zakładkę, której lista wjeżdża pod pasek (`scrollsUnderBar` w `getPages`),
  owija `ScrollEdgeListener` (reaguje też na `ScrollMetricsNotification`,
  czyli na listę zbudowaną już przewiniętą). Plan zajęć ma nagłówek pod
  paskiem, więc tła nie dostaje. Test: `test/scroll_edge_listener_test.dart`.
- **Nie** owijaj `BackdropFilter` w `Opacity`/`AnimatedOpacity` — na iOS się wtedy nie
  rysuje; animuj siłę blura i krycie (tak robi `ScrollEdgeBackground`).
- `flexibleSpace` dostaje luźne ograniczenia — tło musi być w `SizedBox.expand`,
  inaczej zwija się do 0 px (test: `test/app_bar_scroll_edge_test.dart`).
- Linia musi być **na zewnątrz** `ClipRect`/`BackdropFilter`, inaczej blenduje się z tłem.

**Powiększony tekst systemu: najwyżej 200%** (`MediaQuery.withClampedTextScaling`
w builderze `MaterialApp`, `app.dart`). Tyle daje Android i na tym układ jest
sprawdzony (12.2026, PL/UK/EN); rozmiary dostępności iOS idą do ~310%, przy
których rozpadał się wybór dnia („Mo n") i nagłówek listy. Elementy z tekstem
mają **minimalną**, nie stałą wysokość (pigułka „Szablony", „Dodaj notatkę",
nagłówek edytora notatki), a glif-ikona „i" uwagi nie skaluje się
(`TextScaler.noScaling`). Zrzuty: `screenshots/notes-and-templates/*font200*`,
`*ax_xxxl*`.

**Tylko pion:** orientacja zablokowana w trzech miejscach — `Info.plist`
(`UISupportedInterfaceOrientations`, także `~ipad`), `AndroidManifest.xml`
(`android:screenOrientation="portrait"`) i `SystemChrome.setPreferredOrientations`
w `main.dart`. Nie dodawać landscape z powrotem bez decyzji produktowej.

**BottomNavBar (blur):** `BackdropFilter(blur 20) + Container(alpha: isLight ? 0.92 : 0.5)` —
poza zakresem redesignu, nie ruszać.

**Platform-aware back button:** Zawsze używaj `AppBackButton` z `lib/global/widgets/back_button.dart` (albo `AppNavButton` dla innych ikon, np. menu) — iOS daje natywny `CNButton.icon(glass)` (Liquid Glass zostaje świadomie, mimo płaskich makiet — spójnie z `CNTabBar`), Android daje `IconButton` ze strzałką ←. Szkło daje plugin `cupertino_native_better` (fork `cupertino_native` z obsługą Swift Package Manager — oryginał stoi od 09.2025); wymaga `navigatorObservers: [CNTabBarRouteObserver()]` w `MaterialApp`, inaczej szkło prześwituje przez okienka. W odróżnieniu od oryginału przekazuje rozmiar symbolu do natywnego paska (domyślnie 24 pt), dlatego `CNTabBar` ma `iconSize: 18`.
**CocoaLumberjack przypięty do 3.9.0** w obu `ios/**/swiftpm/Package.resolved`: `cupertino_native_better` ciągnie SVGKit 3.0.0 (iOS 12), a CocoaLumberjack 3.10.0 wymaga iOS 15 — Xcode 26.5 na Jenkinsie odrzuca archiwizację (lokalny Xcode 27 przepuszcza, więc lokalnie tego nie widać). Nie podbijać przy „Update Packages".
**`flutter build ios --config-only` przed fastlane'em** (`Jenkinsfile.deploy`): tylko ten krok podnosi `FlutterGeneratedPluginSwiftPackage` z domyślnego iOS 13.0 do 15.0 z projektu — lane archiwizuje prosto przez Xcode.

**Komponenty redesignu (`lib/global/widgets/app_*.dart`, design: Claude Design „PlanPM Redesign"):**
nowe i przerabiane ekrany składa się z `AppButton`, `AppListRow` w `AppGroupedSection`,
`AppSection` (nagłówek/akcja/stopka), `AppMenuField`, `AppSegmentedControl`,
`AppBottomActions`, `AppDialog`, `AppStateCard`, `AppScreenHeader`. Design jest jeden,
**zachowanie zależy od platformy** i siedzi wyłącznie w komponentach (`AppPressable`:
iOS przygaszenie/podświetlenie, Android ripple; nagłówki sekcji na iOS wersalikami,
na Androidzie zdaniem w akcencie) — ekrany nie sprawdzają platformy same.
Tło podawaj przez `AppPressable.color`, nie w dziecku (inaczej ripple jest pod spodem).
Widok zajęć też jest przerobiony (nagłówek z datą, wybór dnia z animacją zmiany
tygodnia, stany przez `AppStateCard`) i karta `Lecture`: promień 22 jak inne karty,
typografia z `AppTextStyle`, kolory pochodne od koloru tekstu (pastel), **bez własnego
marginesu** — odstępy między kartami ustawia lista (12 pt). Dzienne gradienty kart i
wyboru dnia zostają. Pusty stan wszędzie to `AppStateCard` (na ekranach
niegrupowanych z `color: AppColor.surfaceSecondary`); `GenericNoResource`
usunięty. Rozwijanie karty: 100 ms `easeOutCubic` (250 ms `easeInOut` „ciągnęło").
**Nie ruszać dolnego paska** (`navigation_bar.dart`).

**Kilka sal w jednym polu** (`lib/global/utils/rooms.dart`): uczelnia wpisuje
sale po przecinku w dowolnej pisowni (`Willowa B1 117,Willowa B4 104,…`,
`WChrobrego 19 , WChrobrego 110`, `Willowa B1 14,15`) — zajęcia odbywają się
w jednej z nich (Nawigacja 2. rok, 11.2026). Backend **celowo nie rozbija**
tego pola (`parseRooms` dzieli tylko po `", "`, a `sala_idx` i tak bierze
pierwszą salę — rozbicie gubiłoby pozostałe). Rozbija dopiero aplikacja:
`splitRooms` (dedupe, goły numer dziedziczy budynek poprzedniego wpisu), karta
`Lecture` pokazuje kilka sal zwykłym tekstem pod godziną, linia na budynek przez
`groupRoomsByBuilding` („Willowa – B1 117, B4 104, 107, 119"; powtórzone
skrzydło pomijane — pastylki per sala były za ciężkie), widżety ekranu głównego
dostają `compactRooms` („Willowa B1 117 +3").
Testy: [`test/rooms_test.dart`](frontend/test/rooms_test.dart).

**Nagłówki (11.2026):** zakładki (Home/Zajęcia/Nowości) mają `AppLargeTitleBar`
w JEDNYM wierszu: menu 44 + tytuł obok, pasek ma stałe 48 pt (4 + 44) na
wszystkich zakładkach — odstęp pod nim i podtytuł rysuje zakładka. Data
Zajęć stoi pod tytułem w `DaySelection`, strzałki tygodnia są w pasku
(`trailing`), więc wybrany dzień trzyma `LecturesDateController` tworzony
w `home_shell.dart`. Tapnięcie „Zajęcia" w dolnym pasku (także ponowne, na
otwartej zakładce) wraca na dziś (`goToToday`, ten sam dzień startowy co przy
starcie); przesunięcie stron palcem zostawia wybrany dzień (prośba
użytkownika, 12.2026). Ekrany z cofaniem: tytuł w `CustomAppBar`, nigdy duży
tytuł pod przyciskiem (poza onboardingiem z ikoną).
Małe przyciski z ikoną: `AppCircleButton` (pole dotyku 44 pt przez
`AppTapTarget`, gdy kółko jest mniejsze).

**Alerty:** jeden wzór — `AppDialog` (kółko 56, tytuł, opis, przycisk główny,
opcjonalnie szary drugi 8 pt niżej), karta `groupedSurfaceElevated`
(#2C2C2E w ciemnym) z obwódką `separator` i cieniem. Zawsze przez
`showAppDialog(builder:)`, potwierdzenia usunięcia/odrzucenia przez
`showAppConfirmDialog` (czerwony `AppButtonVariant.destructive`).

**Uwaga ≠ notatka.** *Uwaga* to pole `notes` zajęć z planu uczelni (wiersz
„Uwagi", ikona ⓘ przed strzałką karty). Uczelnia wpisuje w puste pole
dosłowne „Brak" (scrape 24.09.2026: 4842×) — `normalizeRemark` traktuje je,
`null` i pusty tekst jako brak, inaczej ikona świeci na każdej karcie.
*Notatka* to tekst usera (`LectureNote`, `lectureNotesNotifier`, tylko
SharedPreferences, wspólne dla szablonów). Klucz: znormalizowana nazwa
przedmiotu + typ zajęć z kodu grupy (`classTypeOf`: tylko kod, nie pula —
obieralne P0**L**06 to laboratorium). Edytor: `note_editor_sheet.dart` —
ściągnięcie arkusza `showModalBottomSheet` pomija `PopScope`, dlatego przy
zmienionej treści arkusz sam przejmuje przeciągnięcie (`maybePop`).
Przełącznik w edytorze: „Wszystkie zajęcia" (klucz jak wyżej, domyślny) albo
„Tylko te zajęcia" — `LectureNote.occurrence` (dzień + godzina rozpoczęcia,
klucz `…|2026-12-03 08:00`), działa jak wyjątek w kalendarzu:
`noteForLecture` przy tym terminie oddaje wyjątek, przy innych notatkę pary.
Zapis „Wszystkie zajęcia" z wyjątku nadpisuje notatkę pary i zdejmuje
wyjątek (`save(replacing:)`). Stary zapis bez `occurrence` = notatka do
wszystkich zajęć; uszkodzony termin pomija wpis. Karta musi dostać `date`,
inaczej przełącznika nie ma (szkielet, „Moje notatki" dla notatki pary).
Testy: `lecture_notes_test.dart`, `note_editor_scope_test.dart`.
Ciemne pola karty mają 45% (nie 40% z makiety) — test
`lecture_contrast_test.dart` pilnuje ≥ 4,5:1 na każdym gradiencie; pastel
zostaje przy ciemnym tekście i jasnych polach.

**Szablony planów:** źródłem prawdy o AKTYWNYM planie zostają ustawienia
planu (prefs + `Student`/`Lecturer`/`AppModeManager`) — z nich czyta cała
aplikacja. `planTemplatesNotifier.captureActivePlan()` kopiuje je do
aktywnego szablonu przy starcie (migracja: jeden szablon z BIEŻĄCEJ roli,
dane drugiej roli w prefs są ignorowane) i po każdej zmianie planu
(`GroupSelectionPage._finish`, `applyLecturerSelection`). Przełączenie:
`activatePlanTemplate` (prefs, tryb — wykładowca włącza widok 7-dniowy —
i sync obu cache). Dodawanie/edycja idą tymi samymi ekranami co onboarding,
z `PlanFlowTarget`: `TemplateTarget` nie pisze do ustawień, oddaje szkic do
`finishTemplateFlow` (nowy szablon = aktywny; edycja nie aktywuje) i wraca
`popUntil` na listę. Nie zapisuj planu z ekranów przepływu z pominięciem
celu — przerwanie przepływu szablonu ma niczego nie zmieniać.
Wybór roli jest tylko przy **dodawaniu**. „Edytuj" go pomija (rola szablonu
jest znana): student ląduje od razu na grupach, z `InputPage` pod spodem
(wstecz = zmiana kierunku/roku), wykładowca od razu na liście prowadzących
(`pushLecturerSelection`, spinner na „Edytuj" w trakcie pobierania).
Ekran szablonów działa jak inne ekrany wyboru: tapnięcie karty ją zaznacza
(kółko + obramowanie), „Aktywny" zostaje przy bieżącym planie, a na dole jest
**„Zatwierdź"** — przełącza na zaznaczony (`activatePlanTemplate` bez czekania
na sync) i wraca do planu. „Dodaj szablon" to „+" w pasku i kafelek na końcu
listy, **nigdy** przycisk na dole — tam z przyzwyczajenia wciska się
zatwierdzenie. Gdy aktywny zmieni się sam (nowy szablon, usunięcie),
zaznaczenie wraca na aktywny. Test: `plan_templates_page_test.dart`.

**Cache planów szablonów:** tabela `lectures` ma `template_id` (baza v3) i
trzyma plan KAŻDEGO szablonu. `DatabaseService.fetchLectures()`/
`clearLectures()` bez argumentu działają na aktywnym szablonie (Home,
Zajęcia, widżety, „Moje notatki" nic o szablonach nie wiedzą);
`clearAllLectures()` przy nowej wersji i „Wyczyść pamięć". `syncLectures()`
odświeża aktywny, podbija `lecturesRevision`, a potem `syncOtherTemplates()`
pobiera w tle plany pozostałych (jedno zapytanie na szablon, ~kilkadziesiąt
KB). Sync jest powiązany z id szablonu: przełączenie w trakcie syncu czeka na
poprzedni zamiast dostać jego Future. Sync aktywnego pobiera z bieżących
ustawień (InputPage synchronizuje przed zapisem do szablonu), więc sync,
którego szablon przestał być aktywny, zanim przyszła jego kolej (szybkie
a → b → c), nic nie robi — inaczej b dostałby plan c. „Użyj" NIE czyści bazy przed
pobraniem — pokazuje zapisaną kopię (`notifyLecturesChanged`) i dociąga
świeżą; bez sieci zostaje kopia + snackbar. Migracje dokładają kolumny przez
`_addColumnIfMissing`: starszy build (np. z `main`) otwarty na nowszej bazie
obniża jej numer wersji, ale kolumn nie usuwa, a goły `ALTER TABLE` padał wtedy
na „duplicate column name" i z nim cały odczyt bazy. Testy: `lecture_cache_test.dart`
(baza) i `cache_service_test.dart` (sync na atrapie backendu:
`CacheService().backendService = …`); oba na sqflite_common_ffi, każdy we
własnym katalogu bazy — pliki testów biegną równolegle.

**AnimatedSwitcher na checkmarkach:** Wzorzec `ScaleTransition + FadeTransition` z `ValueKey('check')`/`ValueKey('empty')` — użyty w language_page i appearance_page.

**RefreshIndicator za AppBarem:** Ustaw `edgeOffset: MediaQuery.of(context).padding.top` — przy `extendBodyBehindAppBar` `padding.top` zawiera już całą wysokość paska (także duży tytuł), więc dokładanie `kToolbarHeight` przesuwa spinner za nisko.

### Native home screen widgets

Architektura "data bridge": Flutter zapisuje JSON do shared storage, natywny widget go odczytuje i renderuje.

**Pliki Dart:**
- [`lib/service/widget_service.dart`](frontend/lib/service/widget_service.dart) — `WidgetService.pushTodayLectures()` zapisuje dzisiejsze zajęcia do App Group (iOS) / `HomeWidgetPreferences` (Android). Wywoływane na końcu `CacheService.syncLectures()`.
- Flaga `kDebugWidget` (w `env_config.dart`) podstawia stałe fake dane (`_debugLectures`) zamiast czytać z DB — przydatne do iteracji nad UI widgetów.

**iOS (WidgetKit):**
- Extension target: `ios/com.piotrwittig.plan_pm.ScheduleWidget/`
- **`IPHONEOS_DEPLOYMENT_TARGET` extension = `17.0`, aplikacja = `15.0`** — rozjazd
  jest celowy i wymuszony przez kod. `.containerBackground(for: .widget)` oraz
  `.contentMarginsDisabled()` są iOS 17+ i użyte **bez** `#available`, więc niżej
  widget się nie kompiluje (sprawdzone: przy 15.0 cztery błędy, wiążący jest
  `containerBackground`). Wyższe minimum na extension niż na hoście jest legalne
  — widget jest po prostu niedostępny poniżej 17. Nie zrównywać z aplikacją bez
  przepisania tych dwóch wywołań; nie zostawiać też domyślnego z Xcode (było
  `26.0`, czyli widget dla prawie nikogo).
- Widget `kind` musi być **dokładnie** `PlanPMScheduleWidget` (matchuje `_iosName` w Dart)
- App Group: `group.com.piotrwittig.plan_pm` (dodany w `Info.plist` jako `HomeWidgetAppGroupName`)
- URL scheme `planpm://schedule` (`CFBundleURLTypes` w `Info.plist`) — `widgetURL` na widoku otwiera apkę po tapnięciu
- Wielkości: `systemSmall` i `systemMedium` (do 2 kart; small bez sali), `systemLarge` (do 5 kart)
- Live progress bar przez `ProgressView(timerInterval:)` (iOS 16+) — aktualizuje się sam, bez timeline refresh
- `Provider.getTimeline()` generuje wpisy przy każdym końcu zajęcia — widget przechodzi do następnego stanu automatycznie

**Android (RemoteViews / `AppWidgetProvider`):**
- **Jeden skalowalny (resizable) widżet** — pojedyncza klasa `ScheduleWidgetProvider` w [`ScheduleWidgetProvider.kt`](frontend/android/app/src/main/kotlin/com/piotrwittig/plan_pm/ScheduleWidgetProvider.kt) (iOS ma osobne, stałe rozmiary — to dotyczy tylko Androida):
  - **Liczba kart dopasowuje się do realnej wysokości** przez `cardCountForHeight()` — czyta bieżącą wysokość z `getAppWidgetOptions()` (`onUpdate` i `onAppWidgetOptionsChanged`), więc jeden kod obsługuje widżet od 1 karty (mały) do `MAX_CARDS` (=10) kart (pełna wysokość). Wzór rezerwuje stały border (`2 × CARD_INSET_DP`) i upycha tyle kart, ile się mieści. **Brak dynamicznego paddingu w runtime** — border jest wpieczony w layout (patrz niżej), więc marginesy nie „skaczą" przy resize. `MAX_CARDS` **musi równać się** liczbie slotów `widget_card_*` w layoucie; gradienty (grad_0..7, 8 szt.) cyklują dla slotów 9–10.
  - Provider-info: [`schedule_widget.xml`](frontend/android/app/src/main/res/xml/schedule_widget.xml) z `android:resizeMode="horizontal|vertical"` → skalowalny w obu osiach. Domyślny rozmiar `targetCellWidth=4`/`targetCellHeight=3` (Android 12+) oraz `minWidth`/`minHeight` (starsze). Zakres skalowania: `minResizeWidth`(110dp ≈ 2 kolumny)/`minResizeHeight` … `maxResizeWidth`/`maxResizeHeight`. **Uwaga na stary algorytm launchera `ceil((minHeight+30)/70)` wierszy** — za duże `minHeight` sprawia, że launcher **chowa widżet z pickera**; dlatego `minHeight=224dp` (≈3 karty), nie więcej.
  - **Skracanie nazw do inicjałów przy wąskim widżecie:** provider mierzy szerokość tytułu (`Paint.measureText`, bold) względem realnej szerokości widżetu (`OPTION_APPWIDGET_MIN_WIDTH` − inset − padding karty). Rozmiar tytułu i padding karty to `@dimen/widget_title_text_size`/`widget_card_text_padding`, wspólne z layoutem i czytane w Kotlinie przez `getDimensionPixelSize` — **tak jak robi to TextView**. TextView zaokrągla 14sp do pełnych pikseli (36,75 → 37 px przy gęstości 2,625), a przy zhintowanych szerokościach glifów te 0,25 px nie skaluje się liniowo: na 36,75 px „Systemy transportowe" miało 361 px, narysowane 378 px, w tytule 365 px — więc „mieściło się" i kończyło jako „Systemy transporto…" (12.2026). Nie mierz na `applyDimension`. Gdy nazwa się nie mieści, `fitTitle()` woła czystą funkcję `WidgetTitle.fit()` ([`WidgetTitle.kt`](frontend/android/app/src/main/kotlin/com/piotrwittig/plan_pm/WidgetTitle.kt)): skraca słowa do inicjału **od lewej, po jednym, aż się zmieści**. Ostatnie słowo skraca się dopiero na końcu, gdy reszta to już inicjały i dalej się nie mieści („Systemy transportowe" → „S.Transportowe" → „S.T.", „Konstrukcja maszyn i grafika inżynierska" → … → „K.M. i G.I."), a słowa 1–2 znakowe (spójniki/przyimki „w", „i", „na", skróty „VR", „3D", myślnik) zostają dosłownie, z wielkością liter. To samo dotyczy tokenów bez małej litery lub z cyfrą („III", „B+R", „4.0") i niezaczynających się od litery („(ang.)"). Inicjał skleja się z następnym inicjałem albo długim słowem (to dostaje wielką literę), a krótkie słowa oddziela spacja: „Bazy danych" → „B.Danych", „Programowanie w silnikach graficznych i VR" → … → „P. w S.G. i VR" (wcześniej „P.W.S.G.I.VR", zgłoszenie 12.2026). Jednowyrazowe nazwy zostają bez zmian; gdy nie mieści się nawet najkrótsza wersja, ostatecznym fallbackiem jest `maxLines=1 ellipsize=end`. Testy JVM: `WidgetTitleTest` (`cd frontend/android && ./gradlew :app:testDebugUnitTest --tests '*WidgetTitleTest'`). iOS nie skraca (tylko `lineLimit(1)`). Karty rektorskie rezerwują dodatkowo miejsce na ikonę ostrzeżenia.
  - **Sala chowana na najmniejszym widżecie:** poniżej `LOCATION_MIN_WIDTH_DP` (200dp ≈ 2 kolumny) `showLocation=false` → pole sali jest `GONE` (nie zawija się, nie ściska czasu). Powyżej progu sala pokazuje się w całości; ma `maxLines=1`+`ellipsize=end`, więc przy średniej szerokości nie zawija się (najwyżej ucina).
  - Jeden `<receiver name=".ScheduleWidgetProvider">` w `AndroidManifest.xml`, etykieta `widget_label` w `res/values/strings.xml`. Flutter odświeża tę jedną nazwę w `widget_service.dart` (`_androidWidgetName`).
- Layout współdzielony: [`widget_schedule.xml`](frontend/android/app/src/main/res/layout/widget_schedule.xml) — 10 slotów kart. **Białe tło (`widget_box`) jest `match_parent`** — wypełnia cały footprint (brak przezroczystej martwej strefy, cały widżet klikalny). Karty są przyklejone do góry (`gravity="top"`) ze **stałym** paddingiem `@dimen/widget_card_inset` — border góra/boki jest zawsze jednakowy, a karty **nie ruszają się** przy resize (brak pulsowania). Gdy footprint jest wyższy niż potrzeba na karty, nadwyżka to białe wypełnienie pod ostatnią kartą (pojawia się tylko gdy widżet jest wyższy niż wypełniają go zajęcia).
- **Wysokość kart:** na Androidzie 12+ (API 31) karty mają **elastyczną** wysokość w zakresie `[MIN_CARD_DP, MAX_CARD_DP]` (60–74dp) — provider liczy `flexCapacity()` (ile kart wejdzie przy MIN) i rozdziela wysokość równo przez `RemoteViews.setViewLayoutHeight(...)`, więc stos kart **wypełnia box dokładnie**: karty rosną (do MAX), żeby zjeść mały nadmiar, albo kurczą się (do MIN), żeby zmieścić jeszcze jedną. Na starszych API — fallback: stała wysokość `@dimen/widget_card_height` (62dp) i `cardCountForHeight()`. **`widget_card_height` w layoucie to wartość nominalna/fallback; runtime i tak ją nadpisuje na 12+.** Nie wracać do `layout_weight="1"` (rozciągało karty do absurdu przy 2 zajęciach). **Wartości MUSZĄ się zgadzać:** `CARD_INSET_DP` ↔ `widget_card_inset` (Kotlin ↔ [`dimens.xml`](frontend/android/app/src/main/res/values/dimens.xml)).
- Czyta z `HomeWidgetPreferences` shared preferences plik, klucz `schedule_data` (**nie** `flutter.schedule_data` z `FlutterSharedPreferences`)
- Każdy wpis `schedule_data` ma datę `yyyy-MM-dd`; provider odrzuca stare lub bezdatowe dane po północy. Cały `widget_box` ma `PendingIntent` otwierający `planpm://schedule`.
- **Progress bar statyczny** — RemoteViews nie obsługuje live timerów. Pasek odświeża się przy `updateAppWidget` (push z apki, resize, kolejny entry timeline w iOS-sty­lu nie istnieje)
- **Glance przypięty do 1.2.0 w [`android/app/build.gradle.kts`](frontend/android/app/build.gradle.kts):** sami używamy klasycznego `AppWidgetProvider`, ale `home_widget` 0.10.0 woła Glance już w `onAttachedToEngine` (`HomeWidgetPreviews`) — **wykluczenie `glance-appwidget` = crash aplikacji przy starcie** (`NoClassDefFoundError`). Dlatego `resolutionStrategy.force(...:1.2.0)` (wersja deklarowana przez plugin) + wykluczony `remote-creation-android` (nowsze alpha Glance'a ciągną go i wymagają AGP 9.1+, compileSdk 37).
- **`android.builtInKotlin=false`** (jak szablon Fluttera 3.44.4): KGP nakłada sam Flutter Gradle Plugin na każdy moduł, także na aplikację. Przy `true` AGP 9 odrzuca to na czysto javowych pluginach (`app_links`) i build pada.

### Lokalizacja

Pliki źródłowe: `lib/l10n/app_pl.arb` (szablon), `app_en.arb`, `app_uk.arb`.
**Nigdy nie edytuj wygenerowanych plików** `lib/l10n/app_localizations*.dart`.
Po każdej zmianie ARB: `flutter gen-l10n`.

### Flagi debug (`env_config.dart`)

| Flaga | Opis | Wymagana wartość przed deployem |
|-------|------|--------------------------------|
| `kUseTestDb` | Używaj testowego Supabase | `false` |
| `kSimulateNetworkErrors` | Symuluj błędy sieci | `false` |
| `kDebugAnnouncement` | Wymuszaj dialog ogłoszenia | `false` |
| `kDebugAnnouncementType` | Typ podglądanego ogłoszenia (`info`/`warning`/`update`) | bez znaczenia (string, używane tylko przy `kDebugAnnouncement`) |
| `kDebugWhatsNew` | Wymuszaj dialog "Co nowego" | `false` |
| `kDebugNews` | Mock newsy | `false` |
| `kDebugNewsImageUrl` | URL (ImgBB) obrazka dla mock newsów, pusty = brak | bez znaczenia (string, używane tylko przy `kDebugNews`) |
| `kDebugRectorHours` | Wymuszaj baner godzin rektorskich | `false` |
| `kDebugWidget` | Fake dane w widgecie ekranu głównego | `false` |
| `kDebugWidgetCount` | Liczba fake zajęć (0–7) w widgecie gdy `kDebugWidget=true` (0 = pusty stan) | bez znaczenia (używane tylko przy `kDebugWidget`) |
| `kDebugEmptyGroups` | Symuluj pustą listę grup | `false` |
| `kDebugGdpr` | Pokazuj ekran zgody RODO przed potwierdzeniem wyboru wykładowcy | `false` |

Przełączane przez: `python scripts/switch_env.py [test|prod]`

> **WAŻNE:** `switch_env.py` **nadpisuje cały plik** `env_config.dart` przy każdym wywołaniu. Dodając nową flagę do `env_config.dart`, **zawsze jednocześnie** dodaj ją też do `switch_env.py` (w bloku `ENV_CONFIG_DART.write_text(...)`). Pominięcie tego powoduje utratę flagi po następnym przełączeniu środowiska i błąd kompilacji.

---

## Backend (Python)

### Setup

Zależności i wersja Pythona (>=3.13) opisane w `pyproject.toml` (+ `uv.lock`). Środowisko możesz postawić **uv** albo klasycznym **venv + pip** — wybór należy do Ciebie.

```bash
cd backend

# Wariant A — uv (szybszy, używa uv.lock)
uv sync                    # tworzy .venv i instaluje zależności
# polecenia: uv run python main.py / uv run pytest

# Wariant B — venv + pip
python -m venv .venv
source .venv/bin/activate   # lub .venv\Scripts\activate na Windows
pip install -e .            # instaluje zależności z pyproject.toml

cp .env.example .env        # uzupełnij klucze Supabase (jeśli plik istnieje)
```

### Pipeline

```
main.py
  └── Mapper      → odkrywa ID planów (output/mapper.json)
  └── HttpScrapper → pobiera dane HTML przez POST, dokłada flow_id i lecturers (output/scrapper.json)
  └── Parser      → normalizuje, deduplikuje, parsuje (output/parser.json)
  └── json2db     → upsertuje do Supabase
```

Pipeline jest tylko HTTP — `HttpScrapper` (`scrapper/http_scrapper.py`).

**Uruchamianie:**
```bash
python main.py [--workers N]      # pełny pipeline (domyślnie 10 workerów)
python -m json2db.json2db --input ./output/parser.json [--clear] [--dry-run]
python -m structure_updater.structure_updater [--dry-run]
python -m structure_check.structure_check [--no-notify] [--strict]
python -m lecturer_links.lecturer_links [--dry-run]   # teachers.personId (link do planu wykładowcy)
python -m admin.app               # panel admina pod localhost:5050
python -m mcp_server.server        # MCP server (stdio) do sterowania backendem przez agenta
```

> **Sanity gates:** `json2db(clear=True)` sam sprawdza `MIN_CLASSES_TO_CLEAR` (100), więc ochrona obejmuje pełny pipeline, CLI, admina i MCP. `structure_updater` analogicznie wymaga co najmniej 2 wydziałów i 5 kierunków. `--force`/`force=True` omija bramkę wyłącznie do świadomego użycia po ręcznej weryfikacji artefaktu.

> **Niepobrany plan ≠ odwołane zajęcia.** `--refresh-upcoming` kasuje wszystkie
> nadchodzące zajęcia i wgrywa pobrane, więc plan, który po cichu wypadł, zostawiał
> rocznik z pustym planem do następnej nocy. Mapper i scrapper ponawiają próby
> (3 rundy co 10 s), a potem plan jedzie dalej jako porażka: `null` w `mapper.json` →
> wiersz `failed` w `scrapper.json` → `failed_programs` w `parser.json` → json2db
> zostawia jego zajęcia (po `flowId` albo nazwie) i zgłasza to na Discordzie. Nie
> zamieniać błędu na pustą listę: „nie ma takiego planu" to tylko strona z
> formularzem dat, ale bez nazwy toku. `--clear` odmawia, gdy czegoś brakuje. Gdy nie
> odpowiada ponad połowa stron, mapper przerywa pipeline.

> **Prowadzących czytamy z linków, nie z tekstu.** Uczelnia daje każdą osobę jako
> osobny `<a href="/Plany/PlanyProwadzacych/{numer}">`; sam tekst komórki nie ma
> separatora i zgadywanie granic po tytułach sklejało osoby („January Szafraniak
> mgr … Tomasz Pluta", 12.2026). Scrapper zapisuje je w polu `lecturers`
> (`person_id` + `name`), a kolumny tabeli znajduje **po nagłówku** — brak kolumny
> to błąd planu, nie dane z sąsiedniej. `Parser.parseTeachers` (zgadywanie) zostaje
> tylko dla osób bez linku i starego `scrapper.json`; takie wpisy i podejrzane
> nazwiska trafiają do `warnings` w `parser.json`, a stamtąd do statystyk na
> Discordzie. 12.2026: 27 760 wpisów z całego semestru, wszystkie z linkiem.

> **Jeden wpis w `teachers` na osobę, z aktualnym stopniem.** Tabela nie jest
> czyszczona przy `--refresh-upcoming`, a klucz to `(fullName, title)`, więc zmiana
> stopnia dokładała drugi wpis i plan dzielił się między oba (12.2026: aktualny
> tytuł trzech osób miał pusty plan). `load_teachers` rozpoznaje osobę po
> `personId` i przepisuje stopień na istniejący wiersz — **id musi zostać**, bo
> aplikacja trzyma je jako wybór wykładowcy. Historii stopni celowo nie ma:
> uczelnia też pokazuje dzisiejszy stopień przy zajęciach sprzed awansu.
> Kolejność dopasowania w `_match_teachers` (najpierw dokładnie to samo nazwisko
> i tytuł) chroni przed kolizją klucza, która wywróciłaby zapis już **po**
> wyczyszczeniu nadchodzących zajęć.

**Testy:**
```bash
pytest -m "not slow"     # szybkie (bez sieci)
pytest -m slow           # wymaga sieci
pytest path/to/test.py::test_name   # pojedynczy test
```

Pliki testów leżą obok kodu (`*/test_*.py`).
W workerach używaj `return`, nie `os._exit()`.
MagicMock dla Supabase: cachuj obiekty tabel w dict lub `assert_called_once_with` może sprawdzać inny obiekt.

### Zmiana trybu bazy

Dwa poziomy wyboru środowiska (test/prod):

1. **Globalny** — plik `.env_mode` (`prod` lub `test`). Moduły czytają go i dobierają klucze: prefix `TEST_` dla testu (`TEST_SUPABASE_URL`/`TEST_SUPABASE_SERVICE_KEY`), bez prefiksu dla produkcji.
   ```bash
   python scripts/switch_env.py test   # test DB
   python scripts/switch_env.py prod   # produkcja
   ```
   `.env_mode` musi zawierać `prod` przed PR do `main`.

2. **Per-run override** — zmienna `PLANPM_ENV=prod|test` ma pierwszeństwo nad `.env_mode` dla jednego uruchomienia. Ustawiają ją admin panel i MCP server, żeby celować w wybraną bazę bez globalnego przełączania. `json2db` i `structure_updater` ją honorują.

### Admin Panel (`admin/`)

Flask, localhost-only (`python -m admin.app`, port 5050). `create_app()` rejestruje blueprinty z `admin/routes/`:
- **news** — CRUD newsów + upload/resize zdjęć (Pillow → imgbb.com)
- **pipeline** — uruchamia kroki pipeline'u przez SSE z live logami; single-flight guard (zakłada jednoprocesowy dev server)
- **stats** — recenzje i wskaźniki z Google Play (Reviews + Play Developer Reporting API) oraz App Store Connect (JWT ze sklucza Apple)
- **settings** — przełącza `.env_mode` przez `switch_env.py`

Zabezpieczenia (`@app.before_request`): odrzuca żądania, których `Sec-Fetch-Site` nie jest `same-origin`/`none`/brak (blokuje cross-site **i** same-site — CSRF, w tym SSE), oraz spoza loopbacka. `admin/db.py` dobiera klienta Supabase wg `.env_mode`.

### MCP Server (`mcp_server/server.py`)

FastMCP (`plan-pm-backend`), narzędzia agenta do sterowania backendem: `run_pipeline_step` (kroki: `mapper|scrapper|parser|json2db|structure`), `run_full_pipeline`, `get_logs`, `list_news`/`create_news`/`delete_news`, `get_env_mode`/`set_env_mode`. Narzędzia pipeline'owe i newsowe przyjmują `env="prod"|"test"` (**domyślnie `prod`**, niezależnie od `.env_mode`!) i propagują je do podprocesów przez `PLANPM_ENV`; `get_logs` i `get_env_mode`/`set_env_mode` nie mają parametru `env`.

### Structure check (`structure_check/`)

Strażnik: aplikacja dopasowuje studenta do planu po **nazwie**, więc plan, którego
nazwy nie ma w drzewku struktury, jest dla studenta niewidoczny (tak przez miesiące
znikał rocznik z `Inżynieria i Bezpieczeństwo  w Transporcie Drogowym` — podwójna
spacja). Moduł odtwarza reguły dopasowania z `program_availability.dart`
(normalizacja spacji, lowercase, końcówka językowa) i raportuje rozjazdy: log +
Discord. Wołany automatycznie na końcu `main.py` oraz jako osobny etap w Jenkinsie;
**nie przerywa pipeline'u** — dane są poprawne, rozjechała się nazwa. `--strict`
zwraca kod 1 (do CI).

### Powiadomienia (`notifier.py`)

`notify_discord(...)` wysyła embed na webhook z `DISCORD_WEBHOOK_URL` (brak zmiennej = no-op). Współdzielony przez admin panel i MCP dla operacji destrukcyjnych (zapisy do DB). Błędy powiadomienia nigdy nie przerywają operacji. `structure_updater` powiadamia się sam — nie dubluj.

---

## CI/CD

### Branching strategy

```
feature/*  ──PR──►  main  ──PR──►  deployment  ──push──►  App Store / Play Store
```

### Jenkins — dzienna propagacja ([`Jenkinsfile`](Jenkinsfile))

`Checkout → Set up Python → Scrape → Sanity gate → Load into production →
Refresh structure → Structure check → Lecturer plan links`. Ostatni etap
(`lecturer_links`) uzupełnia `teachers."personId"` pod link w stopce
wykładowcy; porażka = `UNSTABLE`, nic nie czyści i nie zgłasza się na Discord
(`main.py` też go woła, a błąd tylko wypisuje). Etapy `Refresh structure` i
`Structure check` pilnują tego, co widzi
student: `structure_updater` odświeża listy w onboardingu (bez tego nowa
specjalizacja jest niewybieralna), a `structure_check` raportuje plany, których
nazwa wypadła z drzewka. Żaden z nich nie czyści zajęć — bramka bezpieczeństwa
dotyczy wyłącznie `json2db`.

> **Kolejność `Load` przed `Refresh structure` jest celowa.** To dwa niezależne
> zapisy destrukcyjne bez wspólnej transakcji, więc jeden może wejść bez
> drugiego. Zajęcia najpierw + nieodświeżona struktura = nowa specjalizacja
> jeszcze niewybieralna (stan normalny każdego dnia przed zmianą nazwy, zgłasza
> to `structure_check`). Odwrotnie = onboarding oferuje kombinacje bez zajęć,
> czyli aplikacja wygląda na zepsutą. Nie zamieniać z powrotem.

> **Powiadomienia Discord w tym jobie.** Tylko prawdziwy (nie dry-run) przebieg
> `json2db` raportuje swoją porażkę sam (`finally`), więc etap `Load` ustawia
> `env.STEP_REPORTED_ITSELF='true'` — **wewnątrz** `withCredentials`, tuż przed
> CLI — i `post { failure }` nie dokłada drugiego embeda. Wcześniej = cisza, gdy
> credential się nie zbinduje albo przy `DRY_RUN`. `structure_updater` zgłasza
> **wyłącznie** nieudany zapis do bazy (padnięta strona uczelni, własna bramka
> i dry-run przechodzą bez słowa), więc jego etap trzyma flagę na `false`;
> `structure_check` milczy o własnej wywrotce — tak samo `false`.
> Sam webhook jest **opcjonalny naprawdę**: `withCredentials` rzuca
> `CredentialNotFoundException` jeszcze przed wejściem w blok, więc jest
> sondowany raz w `Checkout` (`webhookConfigured()`) i bindowany tylko tam,
> gdzie istnieje.

### Jenkins — deploy na store'y ([`Jenkinsfile.deploy`](Jenkinsfile.deploy))

`Checkout → Preflight → Provision Flutter → Release metadata → Generate
secrets.dart → Flutter dependencies → iOS → Android → GitHub release`. Deploy **zszedł z GitHub
Actions** (`deploy.yml` usunięty): workflow nie przypinał ani Fluttera, ani
fastlane'a, więc psuł się od zmian w toolchainie runnera, nie od zmian w repo —
5 z ostatnich 9 przebiegów padło z tego powodu.

Tu toolchain jest przypięty: Flutter przez `FLUTTER_VERSION` (job sam klonuje SDK
do `~/.jenkins-toolchains/flutter-<wersja>`), fastlane przez
`frontend/{ios,android}/Gemfile`, Xcode przez `DEVELOPER_DIR` (globalny
`xcode-select` na tej maszynie wskazuje CommandLineTools i ma tak zostać).

> **Fastlane ↔ Fastfile są sprzężone.** Od 2.237 gym sam wstrzykuje
> `-authenticationKey*` do `-exportArchive`, więc `ios/fastlane/Fastfile` podaje
> je wyłącznie przez `xcargs`. Zejście poniżej 2.237 wymaga przywrócenia
> `export_xcargs: signing_xcargs` **w tym samym commicie**.

iOS i Android idą sekwencyjnie (jeden workspace, jeden `frontend/build`), ale
każdy w `catchError` — porażka jednego nie blokuje drugiego. `DRY_RUN` ustawia
`PLANPM_SKIP_UPLOAD=true`, które oba Fastfile'e honorują tuż przed
`upload_to_*`; tak puszcza się pierwszy build na nowej maszynie, bo store'y nie
przyjmą dwa razy tego samego numeru builda.

**Trzy lane'y:** `ios deploy` wysyła iOS, `android deploy` wysyła AAB do Play,
a `android github` pobiera i publikuje APK niezależnie od uploadu do sklepów.
W Jenkinsie `DEPLOY_GITHUB` pozwala uruchomić tylko publikację istniejącej wersji.

**GitHub release z APK:** osobny lane pobiera universal APK
wygenerowane przez Google (`download_play_apk` w Android Fastfile), sprawdza
brak ochrony instalatora/licencji Play, podpis i kompletność paczki, a job
publikuje je jako release `vX.Y.Z` (credential `planpm-github-token`). Celowo
nie lokalny `flutter build apk`: Play App Signing podpisuje apkę kluczem
Google, więc APK z kluczem uploadowym nie instaluje się na wersję ze sklepu.
Porażka etapu = `UNSTABLE`, nie `FAILURE`.
Przed nowym wydaniem APK do sideloadingu wyłącz wymóg instalacji z Google Play
w ustawieniach automatycznej ochrony Play Console. Chroniony APK jest usuwany
i nie trafia do release. Samo wyłączenie ustawienia nie naprawia starego pliku.

### Workflow checks (GitHub Actions — zostały tylko bramki PR)

| Workflow | Trigger | Co sprawdza |
|----------|---------|-------------|
| `check_env_mode.yml` | PR → main | `.env_mode` == `prod` |
| `deployment-env-check.yml` | PR → deployment | 4 flagi debug == `false` (`kUseTestDb`, `kSimulateNetworkErrors`, `kDebugAnnouncement`, `kDebugWhatsNew` — **pozostałe flagi NIE są sprawdzane przez CI**, weryfikuj ręcznie) |
| `deployment-changelog-check.yml` | PR → deployment | `CHANGELOG.md` ma wpis dla aktualnej wersji |
| `deployment-l10n-check.yml` | PR → deployment | każdy `.arb` ma dokładnie te same klucze co `app_en.arb` (baseline; szablon `gen-l10n` to nadal `app_pl.arb`), bez pustych wartości (`scripts/check_l10n.py`, lokalnie: `python scripts/check_l10n.py`) |
| `version-check.yml` | PR → deployment lub production | wersja w `pubspec.yaml` > bazy |
| `deployment-source-check.yml` | PR → deployment | źródłowy branch == `main` |

### Pomijanie deployu

Dodaj do **treści commita** (nie tytułu PR) — czyta to `Jenkinsfile.deploy`:
- `[skip ios]` — pomija etap iOS
- `[skip android]` — pomija etap Android
- `[skip deploy]` — pomija oba

### Secrets w CI

`secrets.dart` jest generowany w trakcie buildu z credentiali Jenkinsa
(`planpm-supabase-prod-url`, `planpm-supabase-prod-anon-key`) — nie istnieje
w repo i jest kasowany w `post { always }`. Lokalnie utwórz go ręcznie (skopiuj
`lib/secrets_example.dart` i uzupełnij klucze — `switch_env.py` go **nie**
generuje). Pełna lista credentiali: [`docs/deployment.md`](docs/deployment.md).

---

## Konwencje

- **Wszystkie artefakty Git po angielsku** — commit subject + body, PR title, PR description (włącznie z sekcjami "Summary"/"Test plan"/"Out of scope" i punktami). Konwersacja z użytkownikiem może być po polsku; tylko historia git i UI GitHuba muszą być po angielsku.
- Format commita: `type: opis` (fix, feat, chore, refactor, docs)
- **Nigdy nie commituj/pushuj bez wyraźnej zgody użytkownika** w danej rozmowie. Pull request też wymaga zgody przed `gh pr create`.
- Push bezpośrednio na `main` jest dozwolony. PR mile widziany przy większych
  zmianach, ale nie jest wymagany (ochrona zdjęta 15.09.2026 decyzją zespołu).
  Force push i usunięcie `main` pozostają zablokowane.
- Nie używaj `git push --force` (na żadnym branchu) bez wyraźnej zgody w danym momencie
- Nie commituj `.env`, `secrets.dart`, kluczy API
- Nie dodawaj atrybucji Claude w commitach (`Co-Authored-By: Claude …` ani podobnych)
