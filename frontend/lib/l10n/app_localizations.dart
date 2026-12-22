import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_uk.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pl'),
    Locale('uk'),
  ];

  /// welcome_page.dart - App tagline under the app name on the welcome screen.
  ///
  /// In pl, this message translates to:
  /// **'Przejrzysty i szybki plan zajęć z podglądem na żywo.'**
  String get welcomeTagline;

  /// welcome_page.dart - Button that finishes the welcome screen and starts setup.
  ///
  /// In pl, this message translates to:
  /// **'Witaj w Plan PM'**
  String get welcomeButton;

  /// input_page.dart - Label for the 'Faculty' selection field.
  ///
  /// In pl, this message translates to:
  /// **'Wydział'**
  String get facultyLabel;

  /// input_page.dart - Placeholder text for the faculty selection.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz wydział'**
  String get facultyHintText;

  /// input_page.dart - Label for the 'Field of Study' selection field.
  ///
  /// In pl, this message translates to:
  /// **'Kierunek studiów'**
  String get fieldLabel;

  /// input_page.dart - Placeholder text for the field of study selection.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz kierunek studiów'**
  String get fieldHintText;

  /// input_page.dart - Label for the 'Current Year' selector.
  ///
  /// In pl, this message translates to:
  /// **'Aktualny Rok'**
  String get yearLabel;

  /// input_page.dart - Label for the 'Specialization' selection field.
  ///
  /// In pl, this message translates to:
  /// **'Specjalizacja'**
  String get specialisationLabel;

  /// input_page.dart - Placeholder text for the specialization selection.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz specjalizację'**
  String get specialisationHintText;

  /// input_page.dart - Label for the Study Mode selection section.
  ///
  /// In pl, this message translates to:
  /// **'Tryb studiów'**
  String get typeLabel;

  /// input_page.dart - Option button for 'Full-time' study mode.
  ///
  /// In pl, this message translates to:
  /// **'Stacjonarne'**
  String get campusButton;

  /// input_page.dart - Option button for 'Part-time/Extramural' study mode.
  ///
  /// In pl, this message translates to:
  /// **'Zaoczne'**
  String get extramuralButton;

  /// home_page.dart - Label for the displayed 'Year' value.
  ///
  /// In pl, this message translates to:
  /// **'Rok'**
  String get yearText;

  /// home_page.dart - Message shown when specific academic data is missing.
  ///
  /// In pl, this message translates to:
  /// **'Brak danych'**
  String get dataNaN;

  /// settings_page.dart - Title for the study settings section or button.
  ///
  /// In pl, this message translates to:
  /// **'Ustawienia studiów'**
  String get studySettings;

  /// group_selection_page.dart - Button to skip the current configuration step.
  ///
  /// In pl, this message translates to:
  /// **'Pomiń'**
  String get skipButton;

  /// group_selection_page.dart - Title for the Group Selection screen/section.
  ///
  /// In pl, this message translates to:
  /// **'Wybór grupy'**
  String get groupSelection;

  /// group_selection_page.dart - Initial hint/instruction for group selection.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz swój wydział, kierunek i tryb, aby spersonalizować plan zajęć'**
  String get groupSelectionHint;

  /// Wstęp nad listą grup na ekranie wyboru grup
  ///
  /// In pl, this message translates to:
  /// **'Wybierz grupy, do których należysz — plan pokaże tylko Twoje zajęcia. Bez wyboru zobaczysz zajęcia całego kierunku.'**
  String get groupSelectionIntro;

  /// group_selection_page.dart - Loading message while fetching available groups.
  ///
  /// In pl, this message translates to:
  /// **'Ładowanie grup...'**
  String get groupLoading;

  /// group_selection_page.dart - Header for the study settings context within group selection.
  ///
  /// In pl, this message translates to:
  /// **'Ustawienia studiów'**
  String get groupSettings;

  /// group_selection_page.dart - Action button to save settings or selected groups.
  ///
  /// In pl, this message translates to:
  /// **'Zapisz'**
  String get save;

  /// schedule_view.dart - Message shown on the 'Today' tab when no classes are scheduled.
  ///
  /// In pl, this message translates to:
  /// **'Brak zajęć na dziś'**
  String get todayDataNaN;

  /// No description provided for @lectureLength.
  ///
  /// In pl, this message translates to:
  /// **'{lecturesLength, plural, one{1 zajęcia} few{{lecturesLength} zajęcia} many{{lecturesLength} zajęć} other{{lecturesLength} zajęcia}}'**
  String lectureLength(int lecturesLength);

  /// today_lectures.dart - Label for the next upcoming class/lecture.
  ///
  /// In pl, this message translates to:
  /// **'Twoje 3 najbliższe zajęcia'**
  String get recentLecture;

  /// today_lectures.dart - Message shown when there are no lectures for the current day.
  ///
  /// In pl, this message translates to:
  /// **'Brak zajęć na dziś'**
  String get todayLecturesNaN;

  /// today_lectures.dart - Hint/message shown after the last lecture of the day has finished.
  ///
  /// In pl, this message translates to:
  /// **'Jesteś na bieżąco! Skorzystaj z wolnego czasu lub przejrzyj swój harmonogram.'**
  String get lectureWigetHint;

  /// day_selection.dart - Short name for Monday (Poniedziałek).
  ///
  /// In pl, this message translates to:
  /// **'Pon'**
  String get daysShortMon;

  /// day_selection.dart - Short name for Tuesday (Wtorek).
  ///
  /// In pl, this message translates to:
  /// **'Wt'**
  String get daysShortTue;

  /// day_selection.dart - Short name for Wednesday (Środa).
  ///
  /// In pl, this message translates to:
  /// **'Śr'**
  String get daysShortWed;

  /// day_selection.dart - Short name for Thursday (Czwartek).
  ///
  /// In pl, this message translates to:
  /// **'Czw'**
  String get daysShortThu;

  /// day_selection.dart - Short name for Friday (Piątek).
  ///
  /// In pl, this message translates to:
  /// **'Pt'**
  String get daysShortFri;

  /// day_selection.dart - Short name for Saturday (Sobota).
  ///
  /// In pl, this message translates to:
  /// **'Sob'**
  String get daysShortSat;

  /// day_selection.dart - Short name for Sunday (Niedziela).
  ///
  /// In pl, this message translates to:
  /// **'Nd'**
  String get daysShortSun;

  /// day_selection.dart - Accessibility label of the previous-week button.
  ///
  /// In pl, this message translates to:
  /// **'Poprzedni tydzień'**
  String get previousWeek;

  /// day_selection.dart - Accessibility label of the next-week button.
  ///
  /// In pl, this message translates to:
  /// **'Następny tydzień'**
  String get nextWeek;

  /// group_info.dart - Header for the selected groups section.
  ///
  /// In pl, this message translates to:
  /// **'Wybrane grupy'**
  String get selectedGroupsHeader;

  /// group_info.dart - Label for the button to navigate to group selection.
  ///
  /// In pl, this message translates to:
  /// **'Zmień grupy'**
  String get changeGroupsButton;

  /// group_info.dart - Placeholder text displayed when no groups have been selected.
  ///
  /// In pl, this message translates to:
  /// **'Brak danych'**
  String get noDataAvailable;

  /// student_info.dart - Header for the section displaying the user's academic details.
  ///
  /// In pl, this message translates to:
  /// **'Dane studenta'**
  String get academicInfoHeader;

  /// No description provided for @lecturerInfoHeader.
  ///
  /// In pl, this message translates to:
  /// **'Dane wykładowcy'**
  String get lecturerInfoHeader;

  /// student_info.dart - Label for the button to navigate to the input/edit page.
  ///
  /// In pl, this message translates to:
  /// **'Edytuj'**
  String get editButton;

  /// student_info.dart - Displays the current year of study as ordinal (e.g., 1. rok, 2. rok).
  ///
  /// In pl, this message translates to:
  /// **'{year}. rok'**
  String studyYear(int year);

  /// student_info.dart - Label for the study mode (e.g., 'Full-time').
  ///
  /// In pl, this message translates to:
  /// **'Tryb studiów'**
  String get studyModeLabel;

  /// group_builder.dart - Full name for group type 'A' (Audytorium).
  ///
  /// In pl, this message translates to:
  /// **'Audytorium'**
  String get groupTypeAuditorium;

  /// group_builder.dart - Full name for group type 'C' (Classes/Ćwiczenia).
  ///
  /// In pl, this message translates to:
  /// **'Ćwiczenia'**
  String get groupTypeClasses;

  /// group_builder.dart - Full name for group type 'L' (Laboratoria).
  ///
  /// In pl, this message translates to:
  /// **'Laboratoria'**
  String get groupTypeLabs;

  /// group_builder.dart - Section header for project groups (P01).
  ///
  /// In pl, this message translates to:
  /// **'Projekt'**
  String get groupTypeProject;

  /// group_builder.dart - Section header for simulator groups (SYM01).
  ///
  /// In pl, this message translates to:
  /// **'Symulator'**
  String get groupTypeSimulator;

  /// group_builder.dart - Section header for the faculty-wide elective pool (P0A04/WIET).
  ///
  /// In pl, this message translates to:
  /// **'Przedmioty obieralne'**
  String get groupTypeElective;

  /// group_builder.dart - Default name for unmapped group types.
  ///
  /// In pl, this message translates to:
  /// **'Inne'**
  String get groupTypeOther;

  /// group_selection_page.dart - Header action that selects every group of one class type.
  ///
  /// In pl, this message translates to:
  /// **'Zaznacz wszystkie'**
  String get selectAllButton;

  /// group_selection_page.dart - Header action that clears every group of one class type once all are selected.
  ///
  /// In pl, this message translates to:
  /// **'Odznacz wszystkie'**
  String get deselectAllButton;

  /// group_selection_page.dart - Counter next to the electives header.
  ///
  /// In pl, this message translates to:
  /// **'Wybrano: {count}'**
  String selectedCount(int count);

  /// main.dart - Title for the Home page in the navigation bar.
  ///
  /// In pl, this message translates to:
  /// **'Strona główna'**
  String get pageTitleHome;

  /// main.dart - Title for the Lectures/Schedule page in the navigation bar.
  ///
  /// In pl, this message translates to:
  /// **'Zajęcia'**
  String get pageTitleLectures;

  /// main.dart - Title for the Settings page in the navigation bar.
  ///
  /// In pl, this message translates to:
  /// **'Ustawienia'**
  String get pageTitleSettings;

  /// news_page.dart - Title for the NewsPage page in the navigation bar.
  ///
  /// In pl, this message translates to:
  /// **'Nowości'**
  String get pageTitleNews;

  /// menu_page.dart - Header for the debug/development section.
  ///
  /// In pl, this message translates to:
  /// **'Debug'**
  String get debugHeader;

  /// lecture.dart - Label for the lecture wiget professor header.
  ///
  /// In pl, this message translates to:
  /// **'Prowadzący'**
  String get professorLabel;

  /// lecture.dart - Label for the lecture wiget group header.
  ///
  /// In pl, this message translates to:
  /// **'Grupa'**
  String get groupLabel;

  /// lecture.dart - Label for the lecture wiget lecture length header.
  ///
  /// In pl, this message translates to:
  /// **'Czas trwania'**
  String get lengthLabel;

  /// No description provided for @additionalInformation.
  ///
  /// In pl, this message translates to:
  /// **'Informacje dodatkowe'**
  String get additionalInformation;

  /// lecture.dart - Row in the expanded card with the remark from the university schedule (not the user's own note).
  ///
  /// In pl, this message translates to:
  /// **'Uwagi'**
  String get remarksLabel;

  /// lecture.dart - Value of the remarks row when the schedule has no remark.
  ///
  /// In pl, this message translates to:
  /// **'Brak'**
  String get remarksEmpty;

  /// lecture.dart - Label for the lecture rector hours widget header.
  ///
  /// In pl, this message translates to:
  /// **'Godziny rektorskie'**
  String get rectorHoursBadge;

  /// lecture.dart - Label for the lecture rector day widget header.
  ///
  /// In pl, this message translates to:
  /// **'Dzień rektorski'**
  String get rectorDayBadge;

  /// lecture.dart - Label for the lecture rector hours widget header.
  ///
  /// In pl, this message translates to:
  /// **'Zajęcia odwołane'**
  String get canceledClassBadge;

  /// news_page.dart - Label/header for the section showing university news.
  ///
  /// In pl, this message translates to:
  /// **'Nowości z uczelni'**
  String get newsSectionLabel;

  /// settings_page.dart - Header for the feedback and suggestions section.
  ///
  /// In pl, this message translates to:
  /// **'Opinie i sugestie'**
  String get feedbackHeader;

  /// settings_page.dart - Button label to submit feedback/suggestions.
  ///
  /// In pl, this message translates to:
  /// **'Prześlij opinie'**
  String get sendFeedbackButton;

  /// General - Relative time label like '1 dzień temu', '0 dni temu (dzisiaj)', '4 dni temu'.
  ///
  /// In pl, this message translates to:
  /// **'{days, plural, =0{dzisiaj} one{1 dzień temu} few{{days} dni temu} many{{days} dni temu} other{{days} dni temu}}'**
  String daysAgo(int days);

  /// lecture.dart - Message shown when a lecture has no professor assigned.
  ///
  /// In pl, this message translates to:
  /// **'Brak wykładowcy'**
  String get professorNaN;

  /// lecture.dart - Message shown when a lecture has no assigned room.
  ///
  /// In pl, this message translates to:
  /// **'Brak sali'**
  String get roomNaN;

  /// No description provided for @details.
  ///
  /// In pl, this message translates to:
  /// **'Szczegóły'**
  String get details;

  /// university_structure.dart - Loading message while fetching the university structure.
  ///
  /// In pl, this message translates to:
  /// **'Ładowanie struktury uczelni'**
  String get universityStructureLoading;

  /// news_page.dart - Message shown when there are no news items.
  ///
  /// In pl, this message translates to:
  /// **'Brak aktualności'**
  String get noNews;

  /// input_page.dart - Title of the empty state when the university structure has no entries.
  ///
  /// In pl, this message translates to:
  /// **'Brak danych o uczelni'**
  String get universityStructureEmptyTitle;

  /// university_structure.dart - Message shown when the university structure couldn't be loaded; suggests checking internet connection.
  ///
  /// In pl, this message translates to:
  /// **'Struktura uczelni jest pusta. Czy jesteś podłączony do internetu?'**
  String get universityStructureEmpty;

  /// input_page.dart - Option in specialization dropdown to clear a previously selected specialization.
  ///
  /// In pl, this message translates to:
  /// **'Brak specjalizacji'**
  String get noSpecialisationOption;

  /// group_selection_page.dart - Message shown when there are no specialisations available for the selected field.
  ///
  /// In pl, this message translates to:
  /// **'Brak specjalizacji dla tego kierunku'**
  String get noSpecialisationForField;

  /// No description provided for @pePageTitle.
  ///
  /// In pl, this message translates to:
  /// **'Zapisy na WF'**
  String get pePageTitle;

  /// No description provided for @studentIdPageTitle.
  ///
  /// In pl, this message translates to:
  /// **'Legitymacja studencka'**
  String get studentIdPageTitle;

  /// No description provided for @virtualUniversityPageTitle.
  ///
  /// In pl, this message translates to:
  /// **'Wirtualna uczelnia'**
  String get virtualUniversityPageTitle;

  /// sidebar.dart - Shortcut to the university's academic year organisation (calendar); opens the intranet, which requires a university login. Kept short so the row stays on one line; the full name "Organizacja roku akademickiego" wraps.
  ///
  /// In pl, this message translates to:
  /// **'Kalendarz akademicki'**
  String get academicYearPageTitle;

  /// input_page.dart - Label for the degree level selector.
  ///
  /// In pl, this message translates to:
  /// **'Stopień studiów'**
  String get degreeLevelLabel;

  /// input_page.dart - Button label for engineering degree level.
  ///
  /// In pl, this message translates to:
  /// **'Inż.'**
  String get degreeLevelEngineering;

  /// input_page.dart - Button label for masters degree level.
  ///
  /// In pl, this message translates to:
  /// **'Mgr'**
  String get degreeLevelMasters;

  /// input_page.dart - Button label for bachelor degree level.
  ///
  /// In pl, this message translates to:
  /// **'Lic.'**
  String get degreeLevelBachelor;

  /// Ogólny komunikat wyświetlany, gdy w kodzie wystąpi wyjątek.
  ///
  /// In pl, this message translates to:
  /// **'Ojej! Coś poszło nie tak.'**
  String get unexpectedError;

  /// Opis wyświetlany gdy żądanie sieciowe zawiedzie.
  ///
  /// In pl, this message translates to:
  /// **'Sprawdź połączenie z internetem i spróbuj ponownie.'**
  String get networkErrorDescription;

  /// input_page.dart - Button that retries loading after a network error.
  ///
  /// In pl, this message translates to:
  /// **'Spróbuj ponownie'**
  String get retryButton;

  /// group_selection_page.dart - Title shown when no groups exist for the selected study settings.
  ///
  /// In pl, this message translates to:
  /// **'Brak dostępnych grup'**
  String get noGroupsAvailable;

  /// group_selection_page.dart - Description shown when no groups exist for the selected study settings.
  ///
  /// In pl, this message translates to:
  /// **'Dla tych ustawień nie ma opublikowanego planu. Od drugiego roku zajęcia są zwykle przypisane do specjalizacji — sprawdź, czy wybrałeś(aś) właściwą. Możesz też kontynuować bez grup i zobaczyć plan całego rocznika.'**
  String get noGroupsAvailableDescription;

  /// group_selection_page.dart - Summary of the study settings that returned no groups.
  ///
  /// In pl, this message translates to:
  /// **'Wybrane ustawienia: {settings}'**
  String noGroupsAvailableSettings(String settings);

  /// group_selection_page.dart - Button that returns to the study details form when no groups were found.
  ///
  /// In pl, this message translates to:
  /// **'Zmień dane studiów'**
  String get changeStudyDetails;

  /// No description provided for @announcementDismiss.
  ///
  /// In pl, this message translates to:
  /// **'Rozumiem'**
  String get announcementDismiss;

  /// No description provided for @announcementUpdate.
  ///
  /// In pl, this message translates to:
  /// **'Aktualizuj'**
  String get announcementUpdate;

  /// No description provided for @announcementSkip.
  ///
  /// In pl, this message translates to:
  /// **'Pomiń'**
  String get announcementSkip;

  /// settings_page.dart - Header for the appearance/theme section.
  ///
  /// In pl, this message translates to:
  /// **'Wygląd'**
  String get appearanceHeader;

  /// settings_page.dart - Label for the light theme option.
  ///
  /// In pl, this message translates to:
  /// **'Jasny'**
  String get themeLight;

  /// settings_page.dart - Label for the dark theme option.
  ///
  /// In pl, this message translates to:
  /// **'Ciemny'**
  String get themeDark;

  /// settings_page.dart - Label for the system default theme option.
  ///
  /// In pl, this message translates to:
  /// **'Systemowy'**
  String get themeSystem;

  /// settings_page.dart - Header for the personalization section.
  ///
  /// In pl, this message translates to:
  /// **'Personalizacja'**
  String get personalizationHeader;

  /// settings_page.dart - Header for the language section.
  ///
  /// In pl, this message translates to:
  /// **'Język'**
  String get languageHeader;

  /// language_page.dart - Label for the system default language option.
  ///
  /// In pl, this message translates to:
  /// **'Systemowy'**
  String get languageSystem;

  /// language_page.dart - Label for the Polish language option.
  ///
  /// In pl, this message translates to:
  /// **'Polski'**
  String get languagePolish;

  /// language_page.dart - Label for the English language option.
  ///
  /// In pl, this message translates to:
  /// **'Angielski'**
  String get languageEnglish;

  /// language_page.dart - Label for the Ukrainian language option.
  ///
  /// In pl, this message translates to:
  /// **'Ukraiński'**
  String get languageUkrainian;

  /// language_page.dart - Hint text describing the language selection.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz język aplikacji'**
  String get languageHint;

  /// language_page.dart - Label showing the currently active language.
  ///
  /// In pl, this message translates to:
  /// **'Aktywny język: '**
  String get activeLanguageLabel;

  /// No description provided for @accentColorTitle.
  ///
  /// In pl, this message translates to:
  /// **'Kolor wiodący'**
  String get accentColorTitle;

  /// No description provided for @eventStyleTitle.
  ///
  /// In pl, this message translates to:
  /// **'Styl kolorowania zajęć'**
  String get eventStyleTitle;

  /// No description provided for @eventStyleCurrent.
  ///
  /// In pl, this message translates to:
  /// **'Domyślny'**
  String get eventStyleCurrent;

  /// No description provided for @eventStylePastel.
  ///
  /// In pl, this message translates to:
  /// **'Pastelowe'**
  String get eventStylePastel;

  /// No description provided for @eventStyleVibrant.
  ///
  /// In pl, this message translates to:
  /// **'Żywe'**
  String get eventStyleVibrant;

  /// No description provided for @eventStyleMonochrome.
  ///
  /// In pl, this message translates to:
  /// **'Jednokolorowe'**
  String get eventStyleMonochrome;

  /// No description provided for @aboutApp.
  ///
  /// In pl, this message translates to:
  /// **'O aplikacji'**
  String get aboutApp;

  /// No description provided for @version.
  ///
  /// In pl, this message translates to:
  /// **'Wersja'**
  String get version;

  /// No description provided for @createdBy.
  ///
  /// In pl, this message translates to:
  /// **'Stworzono przez'**
  String get createdBy;

  /// No description provided for @kniName.
  ///
  /// In pl, this message translates to:
  /// **'Koło Naukowe Informatyki\nPolitechniki Morskiej w Szczecinie'**
  String get kniName;

  /// No description provided for @openSourceInfo.
  ///
  /// In pl, this message translates to:
  /// **'Ta aplikacja jest open-source'**
  String get openSourceInfo;

  /// about_page.dart - Header of the section with the repository link.
  ///
  /// In pl, this message translates to:
  /// **'Open source'**
  String get openSourceHeader;

  /// appearance_page.dart - Footer under the theme picker explaining the System option.
  ///
  /// In pl, this message translates to:
  /// **'Systemowy przełącza się razem z ustawieniami telefonu.'**
  String get themeSystemHint;

  /// appearance_page.dart - Header of the theme picker section.
  ///
  /// In pl, this message translates to:
  /// **'Motyw'**
  String get themeHeader;

  /// No description provided for @githubRepo.
  ///
  /// In pl, this message translates to:
  /// **'Otwórz repozytorium na GitHubie'**
  String get githubRepo;

  /// No description provided for @couldNotOpenRepo.
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się otworzyć repozytorium'**
  String get couldNotOpenRepo;

  /// No description provided for @appDescription.
  ///
  /// In pl, this message translates to:
  /// **'Przejrzysty i szybki plan zajęć z podglądem na żywo. Stworzony specjalnie dla studentów Politechniki Morskiej, aby ułatwić organizację i śledzenie codziennych wykładów.'**
  String get appDescription;

  /// No description provided for @debugReturnToWelcome.
  ///
  /// In pl, this message translates to:
  /// **'Powrót do Welcome Screen'**
  String get debugReturnToWelcome;

  /// about_page.dart - Snackbar message shown when debug mode is unlocked after 7 taps.
  ///
  /// In pl, this message translates to:
  /// **'Jesteś już deweloperem'**
  String get debugModeUnlocked;

  /// about_page.dart - Hint shown after 3+ taps on version number, showing remaining taps needed.
  ///
  /// In pl, this message translates to:
  /// **'Zostało jeszcze {count} naciśnięć, aby zostać deweloperem'**
  String debugTapsRemaining(int count);

  /// No description provided for @debugModeDisable.
  ///
  /// In pl, this message translates to:
  /// **'Wyłącz tryb dewelopera'**
  String get debugModeDisable;

  /// No description provided for @debugModeDisabled.
  ///
  /// In pl, this message translates to:
  /// **'Tryb dewelopera wyłączony'**
  String get debugModeDisabled;

  /// No description provided for @infoSection.
  ///
  /// In pl, this message translates to:
  /// **'Informacje'**
  String get infoSection;

  /// news_card.dart - Read more label shown at the bottom of news card preview.
  ///
  /// In pl, this message translates to:
  /// **'Czytaj dalej'**
  String get readMore;

  /// No description provided for @whatsNewTitle.
  ///
  /// In pl, this message translates to:
  /// **'Co nowego'**
  String get whatsNewTitle;

  /// No description provided for @whatsNewGotIt.
  ///
  /// In pl, this message translates to:
  /// **'Super!'**
  String get whatsNewGotIt;

  /// No description provided for @durationHoursMinutes.
  ///
  /// In pl, this message translates to:
  /// **'{hours} h {minutes} min'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @durationMinutes.
  ///
  /// In pl, this message translates to:
  /// **'{minutes} min'**
  String durationMinutes(int minutes);

  /// No description provided for @roleSelectionTitle.
  ///
  /// In pl, this message translates to:
  /// **'Jak chcesz korzystać z PlanPM?'**
  String get roleSelectionTitle;

  /// No description provided for @roleSelectionSubtitle.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz rolę, która najlepiej opisuje Twoje potrzeby'**
  String get roleSelectionSubtitle;

  /// No description provided for @roleStudentButton.
  ///
  /// In pl, this message translates to:
  /// **'Jestem studentem'**
  String get roleStudentButton;

  /// No description provided for @roleLecturerButton.
  ///
  /// In pl, this message translates to:
  /// **'Jestem wykładowcą'**
  String get roleLecturerButton;

  /// No description provided for @roleStudentSubtitle.
  ///
  /// In pl, this message translates to:
  /// **'Plan według kierunku i grupy'**
  String get roleStudentSubtitle;

  /// No description provided for @roleLecturerSubtitle.
  ///
  /// In pl, this message translates to:
  /// **'Plan według prowadzącego'**
  String get roleLecturerSubtitle;

  /// No description provided for @nextButton.
  ///
  /// In pl, this message translates to:
  /// **'Dalej'**
  String get nextButton;

  /// No description provided for @lecturerSelectionTitle.
  ///
  /// In pl, this message translates to:
  /// **'Wybierz prowadzącego'**
  String get lecturerSelectionTitle;

  /// No description provided for @lecturerSelectionSubtitle.
  ///
  /// In pl, this message translates to:
  /// **'Wpisz imię, nazwisko lub nazwę przedmiotu'**
  String get lecturerSelectionSubtitle;

  /// No description provided for @lecturerSearchNoResults.
  ///
  /// In pl, this message translates to:
  /// **'Brak wyników'**
  String get lecturerSearchNoResults;

  /// No description provided for @lecturerLabel.
  ///
  /// In pl, this message translates to:
  /// **'Wykładowca'**
  String get lecturerLabel;

  /// No description provided for @roleSectionTitle.
  ///
  /// In pl, this message translates to:
  /// **'Rola'**
  String get roleSectionTitle;

  /// No description provided for @roleStudentViewTitle.
  ///
  /// In pl, this message translates to:
  /// **'Widok studenta'**
  String get roleStudentViewTitle;

  /// No description provided for @roleViewingAsStudent.
  ///
  /// In pl, this message translates to:
  /// **'Przeglądasz aktualnie plan jako student.'**
  String get roleViewingAsStudent;

  /// No description provided for @roleViewingAsLecturer.
  ///
  /// In pl, this message translates to:
  /// **'Przeglądasz aktualnie plan jako wykładowca.'**
  String get roleViewingAsLecturer;

  /// No description provided for @roleLecturerViewTitle.
  ///
  /// In pl, this message translates to:
  /// **'Widok wykładowcy'**
  String get roleLecturerViewTitle;

  /// No description provided for @debugRoleSelector.
  ///
  /// In pl, this message translates to:
  /// **'Wybór roli'**
  String get debugRoleSelector;

  /// No description provided for @debugClearCache.
  ///
  /// In pl, this message translates to:
  /// **'Wyczyść cache'**
  String get debugClearCache;

  /// No description provided for @debugCacheCleared.
  ///
  /// In pl, this message translates to:
  /// **'Cache wyczyszczony'**
  String get debugCacheCleared;

  /// No description provided for @debugSevenDayMode.
  ///
  /// In pl, this message translates to:
  /// **'Tryb 7-dniowy'**
  String get debugSevenDayMode;

  /// No description provided for @newsNoDataDescription.
  ///
  /// In pl, this message translates to:
  /// **'Brak nowych wiadomości. Sprawdź później, aby zobaczyć aktualizacje.'**
  String get newsNoDataDescription;

  /// No description provided for @searchHint.
  ///
  /// In pl, this message translates to:
  /// **'Szukaj...'**
  String get searchHint;

  /// settings_page.dart - Debug button label to preview the GDPR consent screen.
  ///
  /// In pl, this message translates to:
  /// **'Pokaż ekran zgody RODO'**
  String get debugShowGdpr;

  /// gdpr_consent_page.dart - Title for the GDPR consent screen.
  ///
  /// In pl, this message translates to:
  /// **'Prywatność i dane'**
  String get gdprTitle;

  /// gdpr_consent_page.dart - Accept button label on the GDPR consent screen.
  ///
  /// In pl, this message translates to:
  /// **'Rozumiem i akceptuję'**
  String get gdprAccept;

  /// gdpr_consent_page.dart - Title of the first info card.
  ///
  /// In pl, this message translates to:
  /// **'Dane uczelniane'**
  String get gdprCard1Title;

  /// gdpr_consent_page.dart - Body of the first info card.
  ///
  /// In pl, this message translates to:
  /// **'Plan PM wyświetla imiona, nazwiska, tytuły naukowe i plany zajęć wykładowców Politechniki Morskiej w Szczecinie. Dane te są pobierane z publicznie dostępnych systemów uczelni.'**
  String get gdprCard1Body;

  /// gdpr_consent_page.dart - Title of the second info card.
  ///
  /// In pl, this message translates to:
  /// **'RODO'**
  String get gdprCard2Title;

  /// gdpr_consent_page.dart - Body of the second info card.
  ///
  /// In pl, this message translates to:
  /// **'Dane te stanowią dane osobowe w rozumieniu Ogólnego Rozporządzenia o Ochronie Danych Osobowych (RODO).'**
  String get gdprCard2Body;

  /// gdpr_consent_page.dart - Title of the third info card.
  ///
  /// In pl, this message translates to:
  /// **'Twoja zgoda'**
  String get gdprCard3Title;

  /// gdpr_consent_page.dart - Body of the third info card.
  ///
  /// In pl, this message translates to:
  /// **'Korzystając z aplikacji potwierdzasz, że rozumiesz cel wyświetlania tych danych i wyrażasz zgodę na ich użycie.'**
  String get gdprCard3Body;

  /// gdpr_consent_page.dart - Footer note below the accept button.
  ///
  /// In pl, this message translates to:
  /// **'Możesz cofnąć zgodę w dowolnym momencie w ustawieniach.'**
  String get gdprRevoke;

  /// notice_page.dart - Title of the unofficial-app notice screen.
  ///
  /// In pl, this message translates to:
  /// **'Od studentów dla studentów'**
  String get noticeTitle;

  /// notice_page.dart - Subtitle under the notice title.
  ///
  /// In pl, this message translates to:
  /// **'Plan PM to nieoficjalna aplikacja tworzona przez członków Koła Naukowego Informatyki.'**
  String get noticeSubtitle;

  /// notice_page.dart - Title of the first notice row.
  ///
  /// In pl, this message translates to:
  /// **'Tworzona przez studentów'**
  String get noticeAuthorsTitle;

  /// notice_page.dart - Body of the first notice row.
  ///
  /// In pl, this message translates to:
  /// **'Aplikację rozwija Koło Naukowe Informatyki Politechniki Morskiej w Szczecinie. Uczelnia nie nadzoruje jej działania.'**
  String get noticeAuthorsBody;

  /// notice_page.dart - Title of the second notice row.
  ///
  /// In pl, this message translates to:
  /// **'Narzędzie dodatkowe'**
  String get noticeSupplementaryTitle;

  /// notice_page.dart - Body of the second notice row.
  ///
  /// In pl, this message translates to:
  /// **'Plan w aplikacji może być nieaktualny. Aplikacja nie zwalnia z obowiązku śledzenia komunikatów na oficjalnej stronie uczelni.'**
  String get noticeSupplementaryBody;

  /// notice_page.dart - Title of the third notice row.
  ///
  /// In pl, this message translates to:
  /// **'Obowiązuje strona uczelni'**
  String get noticeOfficialTitle;

  /// notice_page.dart - Body of the third notice row.
  ///
  /// In pl, this message translates to:
  /// **'Nadrzędnym źródłem informacji jest plan na plany.am.szczecin.pl. Nieaktualny plan w aplikacji nie usprawiedliwia nieobecności na zajęciach.'**
  String get noticeOfficialBody;

  /// Link to plany.am.szczecin.pl (notice screen, About, schedule footer).
  ///
  /// In pl, this message translates to:
  /// **'Otwórz oficjalny plan'**
  String get noticeOpenOfficial;

  /// notice_page.dart - Acknowledge button.
  ///
  /// In pl, this message translates to:
  /// **'Rozumiem'**
  String get noticeAccept;

  /// official_schedule_note.dart - Short notice under the schedule.
  ///
  /// In pl, this message translates to:
  /// **'Nieoficjalna aplikacja KNI. Obowiązuje plan na plany.am.szczecin.pl'**
  String get noticeFooter;

  /// about_page.dart - Header of the official-source section.
  ///
  /// In pl, this message translates to:
  /// **'Źródło danych'**
  String get aboutDataSourceHeader;

  /// about_page.dart - Row opening the notice screen again.
  ///
  /// In pl, this message translates to:
  /// **'Informacja o aplikacji'**
  String get aboutNoticeRow;

  /// Snackbar shown when an external link fails to open.
  ///
  /// In pl, this message translates to:
  /// **'Nie udało się otworzyć linku'**
  String get couldNotOpenLink;

  /// lecture.dart - Screen reader label of the info icon shown when the class has a remark in the schedule.
  ///
  /// In pl, this message translates to:
  /// **'Uwaga do zajęć'**
  String get remarkIconLabel;

  /// lecture.dart - Label of the group row with the class type, e.g. 'Grupa · Laboratorium'.
  ///
  /// In pl, this message translates to:
  /// **'Grupa · {type}'**
  String groupWithTypeLabel(String type);

  /// Class type read from the group code (A).
  ///
  /// In pl, this message translates to:
  /// **'Audytorium'**
  String get classTypeAuditorium;

  /// Class type read from the group code (C).
  ///
  /// In pl, this message translates to:
  /// **'Ćwiczenia'**
  String get classTypeClasses;

  /// Class type read from the group code (L).
  ///
  /// In pl, this message translates to:
  /// **'Laboratorium'**
  String get classTypeLabs;

  /// Class type read from the group code (P).
  ///
  /// In pl, this message translates to:
  /// **'Projekt'**
  String get classTypeProject;

  /// Class type read from the group code (SYM).
  ///
  /// In pl, this message translates to:
  /// **'Symulator'**
  String get classTypeSimulator;

  /// Class type when the group code has no known letter.
  ///
  /// In pl, this message translates to:
  /// **'Inne zajęcia'**
  String get classTypeOther;

  /// Generic cancel action (alerts, sheet close button).
  ///
  /// In pl, this message translates to:
  /// **'Anuluj'**
  String get cancelAction;

  /// Generic destructive confirm button in delete alerts.
  ///
  /// In pl, this message translates to:
  /// **'Usuń'**
  String get deleteAction;

  /// lecture.dart - Label of the user's own note box on the expanded class card.
  ///
  /// In pl, this message translates to:
  /// **'Moja notatka'**
  String get noteMyNote;

  /// lecture.dart - Button on the expanded card that opens the note editor.
  ///
  /// In pl, this message translates to:
  /// **'Dodaj notatkę'**
  String get noteAdd;

  /// note_editor_sheet.dart - Title of the note editor sheet.
  ///
  /// In pl, this message translates to:
  /// **'Notatka'**
  String get noteEditorTitle;

  /// note_editor_sheet.dart - Placeholder of the note text field.
  ///
  /// In pl, this message translates to:
  /// **'Np. termin kolokwium, co przynieść, numer sali do konsultacji'**
  String get noteEditorHint;

  /// note_editor_sheet.dart - Screen reader label of the note text field.
  ///
  /// In pl, this message translates to:
  /// **'Treść notatki'**
  String get noteEditorFieldLabel;

  /// note_editor_sheet.dart - Character counter under the note field.
  ///
  /// In pl, this message translates to:
  /// **'{count} / {max}'**
  String noteEditorCounter(int count, int max);

  /// note_editor_sheet.dart - Red text button at the bottom of the editor (existing notes only).
  ///
  /// In pl, this message translates to:
  /// **'Usuń notatkę'**
  String get noteDelete;

  /// Alert title before deleting a note.
  ///
  /// In pl, this message translates to:
  /// **'Usunąć notatkę?'**
  String get noteDeleteTitle;

  /// Alert message before deleting a note; type is the class type, e.g. Laboratorium.
  ///
  /// In pl, this message translates to:
  /// **'Notatka do przedmiotu {subject} ({type}) zostanie usunięta. Tego nie da się cofnąć.'**
  String noteDeleteMessage(String subject, String type);

  /// note_editor_sheet.dart - Segment: the note applies to this single class only.
  ///
  /// In pl, this message translates to:
  /// **'Tylko te zajęcia'**
  String get noteScopeOneOff;

  /// note_editor_sheet.dart - Segment: the note applies to every class of this subject and class type.
  ///
  /// In pl, this message translates to:
  /// **'Wszystkie zajęcia'**
  String get noteScopeAll;

  /// note_editor_sheet.dart - Hint under the scope switch; date is e.g. 'Wed, Dec 3, 08:00'.
  ///
  /// In pl, this message translates to:
  /// **'Pokaże się tylko przy zajęciach: {date}.'**
  String noteScopeOneOffHint(String date);

  /// note_editor_sheet.dart - Hint under the scope switch; type is the class type, e.g. Laboratorium.
  ///
  /// In pl, this message translates to:
  /// **'Pokaże się przy każdych zajęciach z tego przedmiotu ({type}).'**
  String noteScopeAllHint(String type);

  /// note_editor_sheet.dart - Extra hint when a note for all classes already exists and the user writes one for a single class.
  ///
  /// In pl, this message translates to:
  /// **'Przy tych zajęciach zastąpi notatkę do wszystkich zajęć.'**
  String get noteScopeOneOffOverrides;

  /// note_editor_sheet.dart - Extra hint when a single-class note is switched to all classes and a note for all classes already exists.
  ///
  /// In pl, this message translates to:
  /// **'Zastąpi obecną notatkę do wszystkich zajęć.'**
  String get noteScopeAllReplaces;

  /// lecture.dart - Title of the note box on an expanded class card when the note applies to this class only.
  ///
  /// In pl, this message translates to:
  /// **'Notatka do tych zajęć'**
  String get noteOneOffTitle;

  /// Alert message before deleting a note for a single class; date is e.g. 'Wed, Dec 3, 08:00'.
  ///
  /// In pl, this message translates to:
  /// **'Notatka do zajęć {subject} ({type}), {date}, zostanie usunięta. Tego nie da się cofnąć.'**
  String noteDeleteOneOffMessage(String subject, String type, String date);

  /// Alert title when closing the note editor with unsaved changes.
  ///
  /// In pl, this message translates to:
  /// **'Odrzucić zmiany?'**
  String get noteDiscardTitle;

  /// Alert message when closing the note editor with unsaved changes.
  ///
  /// In pl, this message translates to:
  /// **'Masz niezapisane zmiany w tej notatce. Jeśli zamkniesz arkusz, przepadną.'**
  String get noteDiscardMessage;

  /// Destructive button of the discard-changes alert.
  ///
  /// In pl, this message translates to:
  /// **'Odrzuć zmiany'**
  String get noteDiscardConfirm;

  /// Second button of the discard-changes alert; returns to the editor.
  ///
  /// In pl, this message translates to:
  /// **'Edytuj dalej'**
  String get noteKeepEditing;

  /// Side menu row and title of the screen listing the user's own class notes.
  ///
  /// In pl, this message translates to:
  /// **'Moje notatki'**
  String get myNotesTitle;

  /// my_notes_page.dart - Section with notes whose subject and class type are in the active schedule.
  ///
  /// In pl, this message translates to:
  /// **'W planie'**
  String get myNotesInPlan;

  /// my_notes_page.dart - Section with notes whose classes are no longer in the schedule (e.g. after changing groups).
  ///
  /// In pl, this message translates to:
  /// **'Poza planem'**
  String get myNotesOutsidePlan;

  /// my_notes_page.dart - Footer under the notes list.
  ///
  /// In pl, this message translates to:
  /// **'Notatki są zapisane tylko na tym telefonie. Po odinstalowaniu aplikacji znikną.'**
  String get myNotesFooter;

  /// my_notes_page.dart - Empty state when the user has no notes.
  ///
  /// In pl, this message translates to:
  /// **'Nie masz jeszcze żadnych notatek'**
  String get myNotesEmpty;

  /// lectures_page.dart - Button above the class list that opens plan templates.
  ///
  /// In pl, this message translates to:
  /// **'Szablony'**
  String get templatesButton;

  /// plan_templates_page.dart - Screen title.
  ///
  /// In pl, this message translates to:
  /// **'Szablony planów'**
  String get templatesTitle;

  /// plan_templates_page.dart - Sentence under the title.
  ///
  /// In pl, this message translates to:
  /// **'Przełączaj się między zapisanymi planami'**
  String get templatesIntro;

  /// plan_templates_page.dart - Role label on a student template card (shown uppercase).
  ///
  /// In pl, this message translates to:
  /// **'Student'**
  String get templateRoleStudent;

  /// plan_templates_page.dart - Role label on a lecturer template card (shown uppercase).
  ///
  /// In pl, this message translates to:
  /// **'Wykładowca'**
  String get templateRoleLecturer;

  /// plan_templates_page.dart - Name of a student template.
  ///
  /// In pl, this message translates to:
  /// **'{course} · {year}. rok'**
  String templateStudentName(String course, int year);

  /// plan_templates_page.dart - Badge on the active template.
  ///
  /// In pl, this message translates to:
  /// **'Aktywny'**
  String get templateActive;

  /// plan_templates_page.dart - Bottom button that switches to the selected template and goes back.
  ///
  /// In pl, this message translates to:
  /// **'Zatwierdź'**
  String get templateConfirm;

  /// plan_templates_page.dart - "+" in the app bar and the tile after the last template.
  ///
  /// In pl, this message translates to:
  /// **'Dodaj szablon'**
  String get templateAdd;

  /// plan_templates_page.dart - Screen reader label of the X button on a template card.
  ///
  /// In pl, this message translates to:
  /// **'Usuń szablon'**
  String get templateDelete;

  /// Alert title before deleting a template.
  ///
  /// In pl, this message translates to:
  /// **'Usunąć szablon?'**
  String get templateDeleteTitle;

  /// Alert message before deleting a template.
  ///
  /// In pl, this message translates to:
  /// **'„{name}” zniknie z listy. Zawsze możesz dodać ten plan ponownie.'**
  String templateDeleteMessage(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pl', 'uk'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pl':
      return AppLocalizationsPl();
    case 'uk':
      return AppLocalizationsUk();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
