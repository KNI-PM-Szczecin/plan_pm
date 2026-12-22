// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get welcomeTagline =>
      'Przejrzysty i szybki plan zajęć z podglądem na żywo.';

  @override
  String get welcomeButton => 'Witaj w Plan PM';

  @override
  String get facultyLabel => 'Wydział';

  @override
  String get facultyHintText => 'Wybierz wydział';

  @override
  String get fieldLabel => 'Kierunek studiów';

  @override
  String get fieldHintText => 'Wybierz kierunek studiów';

  @override
  String get yearLabel => 'Aktualny Rok';

  @override
  String get specialisationLabel => 'Specjalizacja';

  @override
  String get specialisationHintText => 'Wybierz specjalizację';

  @override
  String get typeLabel => 'Tryb studiów';

  @override
  String get campusButton => 'Stacjonarne';

  @override
  String get extramuralButton => 'Zaoczne';

  @override
  String get yearText => 'Rok';

  @override
  String get dataNaN => 'Brak danych';

  @override
  String get studySettings => 'Ustawienia studiów';

  @override
  String get skipButton => 'Pomiń';

  @override
  String get groupSelection => 'Wybór grupy';

  @override
  String get groupSelectionHint =>
      'Wybierz swój wydział, kierunek i tryb, aby spersonalizować plan zajęć';

  @override
  String get groupSelectionIntro =>
      'Wybierz grupy, do których należysz — plan pokaże tylko Twoje zajęcia. Bez wyboru zobaczysz zajęcia całego kierunku.';

  @override
  String get groupLoading => 'Ładowanie grup...';

  @override
  String get groupSettings => 'Ustawienia studiów';

  @override
  String get save => 'Zapisz';

  @override
  String get todayDataNaN => 'Brak zajęć na dziś';

  @override
  String lectureLength(int lecturesLength) {
    String _temp0 = intl.Intl.pluralLogic(
      lecturesLength,
      locale: localeName,
      other: '$lecturesLength zajęcia',
      many: '$lecturesLength zajęć',
      few: '$lecturesLength zajęcia',
      one: '1 zajęcia',
    );
    return '$_temp0';
  }

  @override
  String get recentLecture => 'Twoje 3 najbliższe zajęcia';

  @override
  String get todayLecturesNaN => 'Brak zajęć na dziś';

  @override
  String get lectureWigetHint =>
      'Jesteś na bieżąco! Skorzystaj z wolnego czasu lub przejrzyj swój harmonogram.';

  @override
  String get daysShortMon => 'Pon';

  @override
  String get daysShortTue => 'Wt';

  @override
  String get daysShortWed => 'Śr';

  @override
  String get daysShortThu => 'Czw';

  @override
  String get daysShortFri => 'Pt';

  @override
  String get daysShortSat => 'Sob';

  @override
  String get daysShortSun => 'Nd';

  @override
  String get previousWeek => 'Poprzedni tydzień';

  @override
  String get nextWeek => 'Następny tydzień';

  @override
  String get selectedGroupsHeader => 'Wybrane grupy';

  @override
  String get changeGroupsButton => 'Zmień grupy';

  @override
  String get noDataAvailable => 'Brak danych';

  @override
  String get academicInfoHeader => 'Dane studenta';

  @override
  String get lecturerInfoHeader => 'Dane wykładowcy';

  @override
  String get editButton => 'Edytuj';

  @override
  String studyYear(int year) {
    return '$year. rok';
  }

  @override
  String get studyModeLabel => 'Tryb studiów';

  @override
  String get groupTypeAuditorium => 'Audytorium';

  @override
  String get groupTypeClasses => 'Ćwiczenia';

  @override
  String get groupTypeLabs => 'Laboratoria';

  @override
  String get groupTypeProject => 'Projekt';

  @override
  String get groupTypeSimulator => 'Symulator';

  @override
  String get groupTypeElective => 'Przedmioty obieralne';

  @override
  String get groupTypeOther => 'Inne';

  @override
  String get selectAllButton => 'Zaznacz wszystkie';

  @override
  String get deselectAllButton => 'Odznacz wszystkie';

  @override
  String selectedCount(int count) {
    return 'Wybrano: $count';
  }

  @override
  String get pageTitleHome => 'Strona główna';

  @override
  String get pageTitleLectures => 'Zajęcia';

  @override
  String get pageTitleSettings => 'Ustawienia';

  @override
  String get pageTitleNews => 'Nowości';

  @override
  String get debugHeader => 'Debug';

  @override
  String get professorLabel => 'Prowadzący';

  @override
  String get groupLabel => 'Grupa';

  @override
  String get lengthLabel => 'Czas trwania';

  @override
  String get additionalInformation => 'Informacje dodatkowe';

  @override
  String get remarksLabel => 'Uwagi';

  @override
  String get remarksEmpty => 'Brak';

  @override
  String get rectorHoursBadge => 'Godziny rektorskie';

  @override
  String get rectorDayBadge => 'Dzień rektorski';

  @override
  String get canceledClassBadge => 'Zajęcia odwołane';

  @override
  String get newsSectionLabel => 'Nowości z uczelni';

  @override
  String get feedbackHeader => 'Opinie i sugestie';

  @override
  String get sendFeedbackButton => 'Prześlij opinie';

  @override
  String daysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days dni temu',
      many: '$days dni temu',
      few: '$days dni temu',
      one: '1 dzień temu',
      zero: 'dzisiaj',
    );
    return '$_temp0';
  }

  @override
  String get professorNaN => 'Brak wykładowcy';

  @override
  String get roomNaN => 'Brak sali';

  @override
  String get details => 'Szczegóły';

  @override
  String get universityStructureLoading => 'Ładowanie struktury uczelni';

  @override
  String get noNews => 'Brak aktualności';

  @override
  String get universityStructureEmptyTitle => 'Brak danych o uczelni';

  @override
  String get universityStructureEmpty =>
      'Struktura uczelni jest pusta. Czy jesteś podłączony do internetu?';

  @override
  String get noSpecialisationOption => 'Brak specjalizacji';

  @override
  String get noSpecialisationForField => 'Brak specjalizacji dla tego kierunku';

  @override
  String get pePageTitle => 'Zapisy na WF';

  @override
  String get studentIdPageTitle => 'Legitymacja studencka';

  @override
  String get virtualUniversityPageTitle => 'Wirtualna uczelnia';

  @override
  String get academicYearPageTitle => 'Kalendarz akademicki';

  @override
  String get degreeLevelLabel => 'Stopień studiów';

  @override
  String get degreeLevelEngineering => 'Inż.';

  @override
  String get degreeLevelMasters => 'Mgr';

  @override
  String get degreeLevelBachelor => 'Lic.';

  @override
  String get unexpectedError => 'Ojej! Coś poszło nie tak.';

  @override
  String get networkErrorDescription =>
      'Sprawdź połączenie z internetem i spróbuj ponownie.';

  @override
  String get retryButton => 'Spróbuj ponownie';

  @override
  String get noGroupsAvailable => 'Brak dostępnych grup';

  @override
  String get noGroupsAvailableDescription =>
      'Dla tych ustawień nie ma opublikowanego planu. Od drugiego roku zajęcia są zwykle przypisane do specjalizacji — sprawdź, czy wybrałeś(aś) właściwą. Możesz też kontynuować bez grup i zobaczyć plan całego rocznika.';

  @override
  String noGroupsAvailableSettings(String settings) {
    return 'Wybrane ustawienia: $settings';
  }

  @override
  String get changeStudyDetails => 'Zmień dane studiów';

  @override
  String get announcementDismiss => 'Rozumiem';

  @override
  String get announcementUpdate => 'Aktualizuj';

  @override
  String get announcementSkip => 'Pomiń';

  @override
  String get appearanceHeader => 'Wygląd';

  @override
  String get themeLight => 'Jasny';

  @override
  String get themeDark => 'Ciemny';

  @override
  String get themeSystem => 'Systemowy';

  @override
  String get personalizationHeader => 'Personalizacja';

  @override
  String get languageHeader => 'Język';

  @override
  String get languageSystem => 'Systemowy';

  @override
  String get languagePolish => 'Polski';

  @override
  String get languageEnglish => 'Angielski';

  @override
  String get languageUkrainian => 'Ukraiński';

  @override
  String get languageHint => 'Wybierz język aplikacji';

  @override
  String get activeLanguageLabel => 'Aktywny język: ';

  @override
  String get accentColorTitle => 'Kolor wiodący';

  @override
  String get eventStyleTitle => 'Styl kolorowania zajęć';

  @override
  String get eventStyleCurrent => 'Domyślny';

  @override
  String get eventStylePastel => 'Pastelowe';

  @override
  String get eventStyleVibrant => 'Żywe';

  @override
  String get eventStyleMonochrome => 'Jednokolorowe';

  @override
  String get aboutApp => 'O aplikacji';

  @override
  String get version => 'Wersja';

  @override
  String get createdBy => 'Stworzono przez';

  @override
  String get kniName =>
      'Koło Naukowe Informatyki\nPolitechniki Morskiej w Szczecinie';

  @override
  String get openSourceInfo => 'Ta aplikacja jest open-source';

  @override
  String get openSourceHeader => 'Open source';

  @override
  String get themeSystemHint =>
      'Systemowy przełącza się razem z ustawieniami telefonu.';

  @override
  String get themeHeader => 'Motyw';

  @override
  String get githubRepo => 'Otwórz repozytorium na GitHubie';

  @override
  String get couldNotOpenRepo => 'Nie udało się otworzyć repozytorium';

  @override
  String get appDescription =>
      'Przejrzysty i szybki plan zajęć z podglądem na żywo. Stworzony specjalnie dla studentów Politechniki Morskiej, aby ułatwić organizację i śledzenie codziennych wykładów.';

  @override
  String get debugReturnToWelcome => 'Powrót do Welcome Screen';

  @override
  String get debugModeUnlocked => 'Jesteś już deweloperem';

  @override
  String debugTapsRemaining(int count) {
    return 'Zostało jeszcze $count naciśnięć, aby zostać deweloperem';
  }

  @override
  String get debugModeDisable => 'Wyłącz tryb dewelopera';

  @override
  String get debugModeDisabled => 'Tryb dewelopera wyłączony';

  @override
  String get infoSection => 'Informacje';

  @override
  String get readMore => 'Czytaj dalej';

  @override
  String get whatsNewTitle => 'Co nowego';

  @override
  String get whatsNewGotIt => 'Super!';

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get roleSelectionTitle => 'Jak chcesz korzystać z PlanPM?';

  @override
  String get roleSelectionSubtitle =>
      'Wybierz rolę, która najlepiej opisuje Twoje potrzeby';

  @override
  String get roleStudentButton => 'Jestem studentem';

  @override
  String get roleLecturerButton => 'Jestem wykładowcą';

  @override
  String get roleStudentSubtitle => 'Plan według kierunku i grupy';

  @override
  String get roleLecturerSubtitle => 'Plan według prowadzącego';

  @override
  String get nextButton => 'Dalej';

  @override
  String get lecturerSelectionTitle => 'Wybierz prowadzącego';

  @override
  String get lecturerSelectionSubtitle =>
      'Wpisz imię, nazwisko lub nazwę przedmiotu';

  @override
  String get lecturerSearchNoResults => 'Brak wyników';

  @override
  String get lecturerLabel => 'Wykładowca';

  @override
  String get roleSectionTitle => 'Rola';

  @override
  String get roleStudentViewTitle => 'Widok studenta';

  @override
  String get roleViewingAsStudent => 'Przeglądasz aktualnie plan jako student.';

  @override
  String get roleViewingAsLecturer =>
      'Przeglądasz aktualnie plan jako wykładowca.';

  @override
  String get roleLecturerViewTitle => 'Widok wykładowcy';

  @override
  String get debugRoleSelector => 'Wybór roli';

  @override
  String get debugClearCache => 'Wyczyść cache';

  @override
  String get debugCacheCleared => 'Cache wyczyszczony';

  @override
  String get debugSevenDayMode => 'Tryb 7-dniowy';

  @override
  String get newsNoDataDescription =>
      'Brak nowych wiadomości. Sprawdź później, aby zobaczyć aktualizacje.';

  @override
  String get searchHint => 'Szukaj...';

  @override
  String get debugShowGdpr => 'Pokaż ekran zgody RODO';

  @override
  String get gdprTitle => 'Prywatność i dane';

  @override
  String get gdprAccept => 'Rozumiem i akceptuję';

  @override
  String get gdprCard1Title => 'Dane uczelniane';

  @override
  String get gdprCard1Body =>
      'Plan PM wyświetla imiona, nazwiska, tytuły naukowe i plany zajęć wykładowców Politechniki Morskiej w Szczecinie. Dane te są pobierane z publicznie dostępnych systemów uczelni.';

  @override
  String get gdprCard2Title => 'RODO';

  @override
  String get gdprCard2Body =>
      'Dane te stanowią dane osobowe w rozumieniu Ogólnego Rozporządzenia o Ochronie Danych Osobowych (RODO).';

  @override
  String get gdprCard3Title => 'Twoja zgoda';

  @override
  String get gdprCard3Body =>
      'Korzystając z aplikacji potwierdzasz, że rozumiesz cel wyświetlania tych danych i wyrażasz zgodę na ich użycie.';

  @override
  String get gdprRevoke =>
      'Możesz cofnąć zgodę w dowolnym momencie w ustawieniach.';

  @override
  String get noticeTitle => 'Od studentów dla studentów';

  @override
  String get noticeSubtitle =>
      'Plan PM to nieoficjalna aplikacja tworzona przez członków Koła Naukowego Informatyki.';

  @override
  String get noticeAuthorsTitle => 'Tworzona przez studentów';

  @override
  String get noticeAuthorsBody =>
      'Aplikację rozwija Koło Naukowe Informatyki Politechniki Morskiej w Szczecinie. Uczelnia nie nadzoruje jej działania.';

  @override
  String get noticeSupplementaryTitle => 'Narzędzie dodatkowe';

  @override
  String get noticeSupplementaryBody =>
      'Plan w aplikacji może być nieaktualny. Aplikacja nie zwalnia z obowiązku śledzenia komunikatów na oficjalnej stronie uczelni.';

  @override
  String get noticeOfficialTitle => 'Obowiązuje strona uczelni';

  @override
  String get noticeOfficialBody =>
      'Nadrzędnym źródłem informacji jest plan na plany.am.szczecin.pl. Nieaktualny plan w aplikacji nie usprawiedliwia nieobecności na zajęciach.';

  @override
  String get noticeOpenOfficial => 'Otwórz oficjalny plan';

  @override
  String get noticeAccept => 'Rozumiem';

  @override
  String get noticeFooter =>
      'Nieoficjalna aplikacja KNI. Obowiązuje plan na plany.am.szczecin.pl';

  @override
  String get aboutDataSourceHeader => 'Źródło danych';

  @override
  String get aboutNoticeRow => 'Informacja o aplikacji';

  @override
  String get couldNotOpenLink => 'Nie udało się otworzyć linku';

  @override
  String get remarkIconLabel => 'Uwaga do zajęć';

  @override
  String groupWithTypeLabel(String type) {
    return 'Grupa · $type';
  }

  @override
  String get classTypeAuditorium => 'Audytorium';

  @override
  String get classTypeClasses => 'Ćwiczenia';

  @override
  String get classTypeLabs => 'Laboratorium';

  @override
  String get classTypeProject => 'Projekt';

  @override
  String get classTypeSimulator => 'Symulator';

  @override
  String get classTypeOther => 'Inne zajęcia';

  @override
  String get cancelAction => 'Anuluj';

  @override
  String get deleteAction => 'Usuń';

  @override
  String get noteMyNote => 'Moja notatka';

  @override
  String get noteAdd => 'Dodaj notatkę';

  @override
  String get noteEditorTitle => 'Notatka';

  @override
  String get noteEditorHint =>
      'Np. termin kolokwium, co przynieść, numer sali do konsultacji';

  @override
  String get noteEditorFieldLabel => 'Treść notatki';

  @override
  String noteEditorCounter(int count, int max) {
    return '$count / $max';
  }

  @override
  String get noteDelete => 'Usuń notatkę';

  @override
  String get noteDeleteTitle => 'Usunąć notatkę?';

  @override
  String noteDeleteMessage(String subject, String type) {
    return 'Notatka do przedmiotu $subject ($type) zostanie usunięta. Tego nie da się cofnąć.';
  }

  @override
  String get noteScopeOneOff => 'Tylko te zajęcia';

  @override
  String get noteScopeAll => 'Wszystkie zajęcia';

  @override
  String noteScopeOneOffHint(String date) {
    return 'Pokaże się tylko przy zajęciach: $date.';
  }

  @override
  String noteScopeAllHint(String type) {
    return 'Pokaże się przy każdych zajęciach z tego przedmiotu ($type).';
  }

  @override
  String get noteScopeOneOffOverrides =>
      'Przy tych zajęciach zastąpi notatkę do wszystkich zajęć.';

  @override
  String get noteScopeAllReplaces =>
      'Zastąpi obecną notatkę do wszystkich zajęć.';

  @override
  String get noteOneOffTitle => 'Notatka do tych zajęć';

  @override
  String noteDeleteOneOffMessage(String subject, String type, String date) {
    return 'Notatka do zajęć $subject ($type), $date, zostanie usunięta. Tego nie da się cofnąć.';
  }

  @override
  String get noteDiscardTitle => 'Odrzucić zmiany?';

  @override
  String get noteDiscardMessage =>
      'Masz niezapisane zmiany w tej notatce. Jeśli zamkniesz arkusz, przepadną.';

  @override
  String get noteDiscardConfirm => 'Odrzuć zmiany';

  @override
  String get noteKeepEditing => 'Edytuj dalej';

  @override
  String get myNotesTitle => 'Moje notatki';

  @override
  String get myNotesInPlan => 'W planie';

  @override
  String get myNotesOutsidePlan => 'Poza planem';

  @override
  String get myNotesFooter =>
      'Notatki są zapisane tylko na tym telefonie. Po odinstalowaniu aplikacji znikną.';

  @override
  String get myNotesEmpty => 'Nie masz jeszcze żadnych notatek';

  @override
  String get templatesButton => 'Szablony';

  @override
  String get templatesTitle => 'Szablony planów';

  @override
  String get templatesIntro => 'Przełączaj się między zapisanymi planami';

  @override
  String get templateRoleStudent => 'Student';

  @override
  String get templateRoleLecturer => 'Wykładowca';

  @override
  String templateStudentName(String course, int year) {
    return '$course · $year. rok';
  }

  @override
  String get templateActive => 'Aktywny';

  @override
  String get templateConfirm => 'Zatwierdź';

  @override
  String get templateAdd => 'Dodaj szablon';

  @override
  String get templateDelete => 'Usuń szablon';

  @override
  String get templateDeleteTitle => 'Usunąć szablon?';

  @override
  String templateDeleteMessage(String name) {
    return '„$name” zniknie z listy. Zawsze możesz dodać ten plan ponownie.';
  }
}
