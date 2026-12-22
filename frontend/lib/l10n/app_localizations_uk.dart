// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get welcomeTagline =>
      'Зрозумілий і швидкий розклад занять із переглядом наживо.';

  @override
  String get welcomeButton => 'Ласкаво просимо до Plan PM';

  @override
  String get facultyLabel => 'Факультет';

  @override
  String get facultyHintText => 'Виберіть факультет';

  @override
  String get fieldLabel => 'Напрямок навчання';

  @override
  String get fieldHintText => 'Виберіть напрямок навчання';

  @override
  String get yearLabel => 'Поточний рік';

  @override
  String get specialisationLabel => 'Спеціалізація';

  @override
  String get specialisationHintText => 'Виберіть спеціалізацію';

  @override
  String get typeLabel => 'Форма навчання';

  @override
  String get campusButton => 'Стаціонарна';

  @override
  String get extramuralButton => 'Заочна';

  @override
  String get yearText => 'Рік';

  @override
  String get dataNaN => 'Немає даних';

  @override
  String get studySettings => 'Налаштування навчання';

  @override
  String get skipButton => 'Пропустити';

  @override
  String get groupSelection => 'Вибір групи';

  @override
  String get groupSelectionHint =>
      'Виберіть свій факультет, напрямок і форму, щоб персоналізувати розклад занять';

  @override
  String get groupSelectionIntro =>
      'Виберіть групи, до яких ви належите — розклад показуватиме лише ваші заняття. Без вибору ви побачите заняття всього напряму.';

  @override
  String get groupLoading => 'Завантаження груп...';

  @override
  String get groupSettings => 'Налаштування навчання';

  @override
  String get save => 'Зберегти';

  @override
  String get todayDataNaN => 'Немає занять на сьогодні';

  @override
  String lectureLength(int lecturesLength) {
    String _temp0 = intl.Intl.pluralLogic(
      lecturesLength,
      locale: localeName,
      other: '$lecturesLength заняття',
      many: '$lecturesLength занять',
      few: '$lecturesLength заняття',
      one: '1 заняття',
    );
    return '$_temp0';
  }

  @override
  String get recentLecture => 'Ваші 3 найближчі заняття';

  @override
  String get todayLecturesNaN => 'Немає занять на сьогодні';

  @override
  String get lectureWigetHint =>
      'Ви в курсі! Скористайтеся вільним часом або перегляньте свій розклад.';

  @override
  String get daysShortMon => 'Пн';

  @override
  String get daysShortTue => 'Вт';

  @override
  String get daysShortWed => 'Ср';

  @override
  String get daysShortThu => 'Чт';

  @override
  String get daysShortFri => 'Пт';

  @override
  String get daysShortSat => 'Сб';

  @override
  String get daysShortSun => 'Нд';

  @override
  String get previousWeek => 'Попередній тиждень';

  @override
  String get nextWeek => 'Наступний тиждень';

  @override
  String get selectedGroupsHeader => 'Вибрані групи';

  @override
  String get changeGroupsButton => 'Змінити групи';

  @override
  String get noDataAvailable => 'Дані недоступні';

  @override
  String get academicInfoHeader => 'Академічна інформація';

  @override
  String get lecturerInfoHeader => 'Інформація про викладача';

  @override
  String get editButton => 'Редагувати';

  @override
  String studyYear(int year) {
    return '$year курс';
  }

  @override
  String get studyModeLabel => 'Форма навчання';

  @override
  String get groupTypeAuditorium => 'Лекції';

  @override
  String get groupTypeClasses => 'Практичні заняття';

  @override
  String get groupTypeLabs => 'Лабораторні роботи';

  @override
  String get groupTypeProject => 'Проєкт';

  @override
  String get groupTypeSimulator => 'Симулятор';

  @override
  String get groupTypeElective => 'Вибіркові предмети';

  @override
  String get groupTypeOther => 'Інше';

  @override
  String get selectAllButton => 'Вибрати всі';

  @override
  String get deselectAllButton => 'Зняти всі';

  @override
  String selectedCount(int count) {
    return 'Вибрано: $count';
  }

  @override
  String get pageTitleHome => 'Головна';

  @override
  String get pageTitleLectures => 'Заняття';

  @override
  String get pageTitleSettings => 'Налаштування';

  @override
  String get pageTitleNews => 'Новини';

  @override
  String get debugHeader => 'Налагодження';

  @override
  String get professorLabel => 'Викладач';

  @override
  String get groupLabel => 'Група';

  @override
  String get lengthLabel => 'Тривалість';

  @override
  String get additionalInformation => 'Додаткова інформація';

  @override
  String get remarksLabel => 'Примітки';

  @override
  String get remarksEmpty => 'Немає';

  @override
  String get rectorHoursBadge => 'Ректорські години';

  @override
  String get rectorDayBadge => 'Ректорський день';

  @override
  String get canceledClassBadge => 'Заняття скасовано';

  @override
  String get newsSectionLabel => 'Останні новини';

  @override
  String get feedbackHeader => 'Відгуки та пропозиції';

  @override
  String get sendFeedbackButton => 'Надіслати відгук';

  @override
  String daysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days дня тому',
      many: '$days днів тому',
      few: '$days дні тому',
      one: '1 день тому',
      zero: 'сьогодні',
    );
    return '$_temp0';
  }

  @override
  String get professorNaN => 'Немає викладача';

  @override
  String get roomNaN => 'Немає аудиторії';

  @override
  String get details => 'Деталі';

  @override
  String get universityStructureLoading =>
      'Завантаження структури університету';

  @override
  String get noNews => 'Немає новин';

  @override
  String get universityStructureEmptyTitle => 'Немає даних про університет';

  @override
  String get universityStructureEmpty =>
      'Структура університету порожня. Ви підключені до інтернету?';

  @override
  String get noSpecialisationOption => 'Без спеціалізації';

  @override
  String get noSpecialisationForField =>
      'Немає спеціалізацій для цього напрямку';

  @override
  String get pePageTitle => 'Запис на фізичне виховання';

  @override
  String get studentIdPageTitle => 'Студентський квиток';

  @override
  String get virtualUniversityPageTitle => 'Віртуальний університет';

  @override
  String get academicYearPageTitle => 'Академічний календар';

  @override
  String get degreeLevelLabel => 'Ступінь навчання';

  @override
  String get degreeLevelEngineering => 'Інженер';

  @override
  String get degreeLevelMasters => 'Магістр';

  @override
  String get degreeLevelBachelor => 'Бакалавр';

  @override
  String get unexpectedError => 'Упс! Щось пішло не так.';

  @override
  String get networkErrorDescription =>
      'Перевірте з\'єднання з інтернетом і спробуйте ще раз.';

  @override
  String get retryButton => 'Спробувати ще раз';

  @override
  String get noGroupsAvailable => 'Немає доступних груп';

  @override
  String get noGroupsAvailableDescription =>
      'Для цих налаштувань розклад ще не опубліковано. З другого року заняття зазвичай прив\'язані до спеціалізації — перевірте, чи правильно її вибрано. Можна також продовжити без груп і побачити розклад усього курсу.';

  @override
  String noGroupsAvailableSettings(String settings) {
    return 'Вибрані налаштування: $settings';
  }

  @override
  String get changeStudyDetails => 'Змінити дані навчання';

  @override
  String get announcementDismiss => 'Зрозуміло';

  @override
  String get announcementUpdate => 'Оновити';

  @override
  String get announcementSkip => 'Пропустити';

  @override
  String get appearanceHeader => 'Зовнішній вигляд';

  @override
  String get themeLight => 'Світла';

  @override
  String get themeDark => 'Темна';

  @override
  String get themeSystem => 'Системна';

  @override
  String get personalizationHeader => 'Персоналізація';

  @override
  String get languageHeader => 'Мова';

  @override
  String get languageSystem => 'Системна';

  @override
  String get languagePolish => 'Польська';

  @override
  String get languageEnglish => 'Англійська';

  @override
  String get languageUkrainian => 'Українська';

  @override
  String get languageHint => 'Оберіть мову застосунку';

  @override
  String get activeLanguageLabel => 'Активна мова: ';

  @override
  String get accentColorTitle => 'Колір акценту';

  @override
  String get eventStyleTitle => 'Стиль подій';

  @override
  String get eventStyleCurrent => 'За замовчуванням';

  @override
  String get eventStylePastel => 'Пастельний';

  @override
  String get eventStyleVibrant => 'Яскравий';

  @override
  String get eventStyleMonochrome => 'Монохромний';

  @override
  String get aboutApp => 'Про застосунок';

  @override
  String get version => 'Версія';

  @override
  String get createdBy => 'Створено';

  @override
  String get kniName =>
      'Науковий гурток інформатики\nМорського університету в Щецині';

  @override
  String get openSourceInfo => 'Цей застосунок має відкритий вихідний код';

  @override
  String get openSourceHeader => 'Відкритий код';

  @override
  String get themeSystemHint =>
      'Системна змінюється разом із налаштуваннями телефону.';

  @override
  String get themeHeader => 'Тема';

  @override
  String get githubRepo => 'Відкрити репозиторій на GitHub';

  @override
  String get couldNotOpenRepo => 'Не вдалося відкрити репозиторій';

  @override
  String get appDescription =>
      'Зрозумілий та швидкий розклад із попереднім переглядом наживо. Створений спеціально для студентів Морського університету, щоб полегшити організацію та відстеження щоденних лекцій.';

  @override
  String get debugReturnToWelcome => 'Повернутися до Welcome Screen';

  @override
  String get debugModeUnlocked => 'Ви вже розробник';

  @override
  String debugTapsRemaining(int count) {
    return 'Ще $count натискань, щоб стати розробником';
  }

  @override
  String get debugModeDisable => 'Вимкнути режим розробника';

  @override
  String get debugModeDisabled => 'Режим розробника вимкнено';

  @override
  String get infoSection => 'Інформація';

  @override
  String get readMore => 'Читати далі';

  @override
  String get whatsNewTitle => 'Що нового';

  @override
  String get whatsNewGotIt => 'Чудово!';

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours год $minutes хв';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes хв';
  }

  @override
  String get roleSelectionTitle => 'Як хочете використовувати PlanPM?';

  @override
  String get roleSelectionSubtitle =>
      'Оберіть роль, яка найкраще описує ваші потреби';

  @override
  String get roleStudentButton => 'Я студент';

  @override
  String get roleLecturerButton => 'Я викладач';

  @override
  String get roleStudentSubtitle => 'Розклад за напрямом і групою';

  @override
  String get roleLecturerSubtitle => 'Розклад за викладачем';

  @override
  String get nextButton => 'Далі';

  @override
  String get lecturerSelectionTitle => 'Виберіть викладача';

  @override
  String get lecturerSelectionSubtitle =>
      'Введіть ім\'я, прізвище або назву предмета';

  @override
  String get lecturerSearchNoResults => 'Немає результатів';

  @override
  String get lecturerLabel => 'Викладач';

  @override
  String get roleSectionTitle => 'Роль';

  @override
  String get roleStudentViewTitle => 'Перегляд студента';

  @override
  String get roleViewingAsStudent => 'Ви переглядаєте розклад як студент.';

  @override
  String get roleViewingAsLecturer => 'Ви переглядаєте розклад як викладач.';

  @override
  String get roleLecturerViewTitle => 'Перегляд викладача';

  @override
  String get debugRoleSelector => 'Вибір ролі';

  @override
  String get debugClearCache => 'Очистити кеш';

  @override
  String get debugCacheCleared => 'Кеш очищено';

  @override
  String get debugSevenDayMode => 'Режим 7 днів';

  @override
  String get newsNoDataDescription =>
      'Немає нових повідомлень. Перевірте пізніше для оновлень.';

  @override
  String get searchHint => 'Пошук...';

  @override
  String get debugShowGdpr => 'Показати екран згоди GDPR';

  @override
  String get gdprTitle => 'Конфіденційність і дані';

  @override
  String get gdprAccept => 'Розумію і погоджуюсь';

  @override
  String get gdprCard1Title => 'Університетські дані';

  @override
  String get gdprCard1Body =>
      'Plan PM відображає імена, академічні звання та розклади занять викладачів Морського університету в Щецині. Ці дані отримані з публічно доступних університетських систем.';

  @override
  String get gdprCard2Title => 'GDPR';

  @override
  String get gdprCard2Body =>
      'Ці дані є персональними даними відповідно до Загального регламенту захисту даних (GDPR).';

  @override
  String get gdprCard3Title => 'Ваша згода';

  @override
  String get gdprCard3Body =>
      'Користуючись застосунком, ви підтверджуєте, що розумієте мету відображення цих даних та надаєте на це згоду.';

  @override
  String get gdprRevoke =>
      'Ви можете відкликати згоду в будь-який момент у налаштуваннях.';

  @override
  String get noticeTitle => 'Від студентів для студентів';

  @override
  String get noticeSubtitle =>
      'Plan PM — неофіційний застосунок, створений членами Студентського наукового гуртка інформатики (KNI).';

  @override
  String get noticeAuthorsTitle => 'Створено студентами';

  @override
  String get noticeAuthorsBody =>
      'Застосунок розвиває Студентський науковий гурток інформатики Морського університету в Щецині. Університет не здійснює нагляду за ним.';

  @override
  String get noticeSupplementaryTitle => 'Допоміжний інструмент';

  @override
  String get noticeSupplementaryBody =>
      'Розклад у застосунку може бути неактуальним. Застосунок не звільняє від обов\'язку стежити за повідомленнями на офіційному сайті університету.';

  @override
  String get noticeOfficialTitle => 'Чинним є сайт університету';

  @override
  String get noticeOfficialBody =>
      'Основним джерелом інформації є розклад на plany.am.szczecin.pl. Неактуальний розклад у застосунку не виправдовує відсутності на заняттях.';

  @override
  String get noticeOpenOfficial => 'Відкрити офіційний розклад';

  @override
  String get noticeAccept => 'Зрозуміло';

  @override
  String get noticeFooter =>
      'Неофіційний застосунок KNI. Чинним є розклад на plany.am.szczecin.pl';

  @override
  String get aboutDataSourceHeader => 'Джерело даних';

  @override
  String get aboutNoticeRow => 'Інформація про застосунок';

  @override
  String get couldNotOpenLink => 'Не вдалося відкрити посилання';

  @override
  String get remarkIconLabel => 'Примітка до заняття';

  @override
  String groupWithTypeLabel(String type) {
    return 'Група · $type';
  }

  @override
  String get classTypeAuditorium => 'Лекція';

  @override
  String get classTypeClasses => 'Практичне заняття';

  @override
  String get classTypeLabs => 'Лабораторна робота';

  @override
  String get classTypeProject => 'Проєкт';

  @override
  String get classTypeSimulator => 'Симулятор';

  @override
  String get classTypeOther => 'Інше заняття';

  @override
  String get cancelAction => 'Скасувати';

  @override
  String get deleteAction => 'Видалити';

  @override
  String get noteMyNote => 'Моя нотатка';

  @override
  String get noteAdd => 'Додати нотатку';

  @override
  String get noteEditorTitle => 'Нотатка';

  @override
  String get noteEditorHint =>
      'Наприклад, дата колоквіуму, що принести, аудиторія для консультацій';

  @override
  String get noteEditorFieldLabel => 'Текст нотатки';

  @override
  String noteEditorCounter(int count, int max) {
    return '$count / $max';
  }

  @override
  String get noteDelete => 'Видалити нотатку';

  @override
  String get noteDeleteTitle => 'Видалити нотатку?';

  @override
  String noteDeleteMessage(String subject, String type) {
    return 'Нотатку до предмета $subject ($type) буде видалено. Цю дію не можна скасувати.';
  }

  @override
  String get noteScopeOneOff => 'Лише це заняття';

  @override
  String get noteScopeAll => 'Усі заняття';

  @override
  String noteScopeOneOffHint(String date) {
    return 'Показуватиметься лише на занятті: $date.';
  }

  @override
  String noteScopeAllHint(String type) {
    return 'Показуватиметься на кожному занятті з цього предмета ($type).';
  }

  @override
  String get noteScopeOneOffOverrides =>
      'На цьому занятті замінить нотатку до всіх занять.';

  @override
  String get noteScopeAllReplaces => 'Замінить поточну нотатку до всіх занять.';

  @override
  String get noteOneOffTitle => 'Нотатка до цього заняття';

  @override
  String noteDeleteOneOffMessage(String subject, String type, String date) {
    return 'Нотатку до заняття $subject ($type), $date, буде видалено. Цю дію не можна скасувати.';
  }

  @override
  String get noteDiscardTitle => 'Відхилити зміни?';

  @override
  String get noteDiscardMessage =>
      'У цій нотатці є незбережені зміни. Якщо закрити вікно, вони зникнуть.';

  @override
  String get noteDiscardConfirm => 'Відхилити зміни';

  @override
  String get noteKeepEditing => 'Редагувати далі';

  @override
  String get myNotesTitle => 'Мої нотатки';

  @override
  String get myNotesInPlan => 'У розкладі';

  @override
  String get myNotesOutsidePlan => 'Поза розкладом';

  @override
  String get myNotesFooter =>
      'Нотатки зберігаються лише на цьому телефоні. Після видалення застосунку вони зникнуть.';

  @override
  String get myNotesEmpty => 'У вас ще немає нотаток';

  @override
  String get templatesButton => 'Шаблони';

  @override
  String get templatesTitle => 'Шаблони розкладу';

  @override
  String get templatesIntro => 'Перемикайтеся між збереженими розкладами';

  @override
  String get templateRoleStudent => 'Студент';

  @override
  String get templateRoleLecturer => 'Викладач';

  @override
  String templateStudentName(String course, int year) {
    return '$course · $year курс';
  }

  @override
  String get templateActive => 'Активний';

  @override
  String get templateConfirm => 'Підтвердити';

  @override
  String get templateAdd => 'Додати шаблон';

  @override
  String get templateDelete => 'Видалити шаблон';

  @override
  String get templateDeleteTitle => 'Видалити шаблон?';

  @override
  String templateDeleteMessage(String name) {
    return '«$name» зникне зі списку. Ви завжди можете додати цей розклад знову.';
  }
}
