// Karta pojedynczego zajęcia na liście planu.
// Obsługuje rozwijanie szczegółów oraz animowany pasek postępu dla zajęć aktualnie trwających.
// Gradienty, formatowanie czasu i skracanie grup wydzielone do [lecture_utils.dart].
import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/lecture_note.dart';
import 'package:plan_pm/global/widgets/app_pressable.dart';
import 'package:plan_pm/pages/notes/note_editor_sheet.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/utils/rooms.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/pages/lectures/utils/lecture_utils.dart';
import 'package:plan_pm/pages/lectures/widgets/description_item.dart';
import 'package:plan_pm/service/group_categories.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/lectures/utils/diagonal_stripes_painter.dart';
import 'package:plan_pm/pages/lectures/utils/canceled_reason.dart';

import '../../../env_config.dart';

// Karta pojedynczego zajęcia na liście planu.
// Obsługuje rozwijanie szczegółów oraz animowany pasek postępu dla zajęć aktualnie trwających.
class Lecture extends StatefulWidget {
  const Lecture({
    super.key,
    required this.idx, // pozycja na liście — decyduje o kolorze gradientu
    required this.name,
    required this.timeFrom,
    required this.timeTo,
    this.location,
    this.professor,
    required this.group,
    required this.duration,
    this.date,
    this.notes,
    this.isProgressable = false, // true tylko dla zajęć z dzisiejszego dnia
    this.programName,
    this.year,
    this.degreeLevel,
  });

  final int idx;
  final String name;
  final String timeFrom;
  final String timeTo;
  final String? location;
  final String? professor;
  final String group;
  final String duration;

  /// Dzień zajęć — razem z [timeFrom] wyznacza termin dla notatki „tylko te
  /// zajęcia". Bez niego (szkielet) notatka dotyczy wszystkich zajęć.
  final DateTime? date;
  final String? notes;
  final bool isProgressable;
  final String? programName;
  final int? year;
  final String? degreeLevel;

  @override
  State<Lecture> createState() => _LectureState();
}

class _LectureState extends State<Lecture> {
  // Jak pozostałe karty aplikacji (NewsCard.radius) — jeden promień na obu platformach.
  static const double _cardRadius = 22;
  // Rozwijanie szczegółów: krótko i z wyhamowaniem (easeOut), żeby karta
  // reagowała od razu po tapnięciu — 250 ms z easeInOut odczuwalnie „ciągnęło",
  // 180 ms wciąż było za wolne.
  static const Duration _expandDuration = Duration(milliseconds: 100);
  static const Curve _expandCurve = Curves.easeOutCubic;

  bool expanded = false;
  double _progress = 0.0; // 0.0–1.0, wypełnienie paska postępu
  bool _isInProgress = false; // czy zajęcia aktualnie trwają
  Timer? _timer;

  CanceledReason? canceledReason;
  bool get isCanceledOrRector => canceledReason != null || kDebugRectorHours;

  /// Para przedmiot + typ zajęć, do której przypięta jest notatka usera.
  GroupKind get _classType => classTypeOf(widget.group);
  LectureOccurrence? get _occurrence => widget.date == null
      ? null
      : LectureOccurrence(day: widget.date!, startTime: widget.timeFrom);

  // Zapis/usunięcie notatki odświeża od razu każdą widoczną kartę.
  void _onNotesChanged() => setState(() {});

  void _openNoteEditor(Gradient dot) => showNoteEditor(
    context,
    subject: widget.name,
    classType: _classType,
    occurrence: _occurrence,
    dot: dot,
  );

  @override
  void initState() {
    super.initState();
    lectureNotesNotifier.addListener(_onNotesChanged);
    _determineStatus();

    if (widget.isProgressable && !isCanceledOrRector) {
      _computeProgress();
      _timer = Timer.periodic(const Duration(minutes: 1), (timer) {
        if (mounted) setState(_computeProgress);
      });
    }
  }

  @override
  void didUpdateWidget(covariant Lecture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notes != widget.notes ||
        oldWidget.timeFrom != widget.timeFrom ||
        oldWidget.timeTo != widget.timeTo ||
        oldWidget.isProgressable != widget.isProgressable) {
      _timer?.cancel();
      _timer = null;
      _determineStatus();
      _computeProgress();
      if (widget.isProgressable && !isCanceledOrRector && _progress < 1.0) {
        _timer = Timer.periodic(const Duration(minutes: 1), (timer) {
          if (mounted) setState(_computeProgress);
        });
      }
    }
  }

  void _determineStatus() {
    canceledReason = canceledReasonFromNotes(widget.notes);
  }

  @override
  void dispose() {
    lectureNotesNotifier.removeListener(_onNotesChanged);
    _timer?.cancel();
    super.dispose();
  }

  // Pobiera wynik z czystej funkcji i zapisuje do stanu widgetu.
  // Wywołana bezpośrednio (initState) lub wewnątrz setState (timer).
  void _computeProgress() {
    final r = computeLectureProgress(
      widget.timeFrom,
      widget.timeTo,
      DateTime.now(),
    );
    _progress = r.progress;
    _isInProgress = r.isInProgress;
    if (_progress >= 1.0) _timer?.cancel();
  }

  void switchExpanded() {
    setState(() {
      HapticFeedback.lightImpact();
      expanded = !expanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    // Dobierz gradient/kolor i kolor tekstu na podstawie ustawienia stylu kolorów.
    // Pastel używa ciemnego tekstu bo jasne tło słabo kontrastuje z białym.
    final style = eventColorStyleNotifier.value;
    LinearGradient? cardGradient;
    Color? cardColor;
    Color textColor = AppColor.onPrimary;
    Color progressBarFillColor = Colors.white.withValues(alpha: 0.85);

    switch (style) {
      case EventColorStyle.monochrome:
        cardColor = AppColor.primary;
      case EventColorStyle.pastel:
        cardGradient = pastelGradients[widget.idx % pastelGradients.length];
        textColor = Colors.black87;
        progressBarFillColor = textColor.withValues(alpha: 0.50);
      case EventColorStyle.vibrant:
        cardGradient = vibrantGradients[widget.idx % vibrantGradients.length];
      default:
        cardGradient = defaultGradients[widget.idx % defaultGradients.length];
    }

    // Detekcja godzin rektorskich i nadpisanie kolorów na szaro
    if (isCanceledOrRector) {
      cardGradient = null;
      cardColor = AppColor.rectorHoursBackground(Theme.of(context).brightness);
      textColor = isDarkMode
          ? AppColor.onPrimary.withValues(alpha: 0.7)
          : AppColor.onPrimary;
    }

    // Kolory pochodne od koloru tekstu — na pastelu (ciemny tekst) ciemnieją
    // razem z nim, zamiast zostawać białe na jasnym tle.
    final bool darkText = textColor.computeLuminance() < 0.5;
    final Color separatorColor = textColor.withValues(alpha: 0.2);
    final Color trackColor = darkText
        ? Colors.black.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.25);
    // Ciemne pola (szczegóły, notatka) — 45%, nie 40% z makiety: przy 40%
    // biały tekst na najjaśniejszych gradientach (miętowy, żółty; na iOS
    // gradient ma 90% krycia na jasnym tle) spadał do 4,0:1. 45% trzyma
    // ≥ 4,6:1 na każdym gradiencie (test: lecture_contrast_test.dart).
    final Color detailsBoxColor = lectureBoxColor(darkText: darkText);
    final String? remark = normalizeRemark(widget.notes);
    // Notatka do tych zajęć (wyjątek) albo do wszystkich zajęć pary.
    final LectureNote? note = lectureNotesNotifier.noteForLecture(
      widget.name,
      _classType,
      _occurrence,
    );
    // Kropka przy nazwie przedmiotu w edytorze — kolor tej karty.
    final Gradient noteDot =
        cardGradient ?? LinearGradient(colors: [cardColor!, cardColor]);

    // Kilka sal (zajęcia w jednej z nich) — patrz [splitRooms].
    final List<String> rooms = splitRooms(widget.location);

    bool isInProgress =
        widget.isProgressable &&
        _isInProgress &&
        _progress > 0.0 &&
        _progress < 1.0 &&
        !isCanceledOrRector;

    String getBadgeText() {
      if (kDebugRectorHours && canceledReason == null) {
        return l10n.rectorHoursBadge; // Fallback dla debuga
      }

      switch (canceledReason) {
        case CanceledReason.rectorHours:
          return l10n.rectorHoursBadge; // Np. "Godziny rektorskie"
        case CanceledReason.rectorDay:
          return l10n.rectorDayBadge; // Np. "Dzień rektorski"
        case CanceledReason.canceled:
          return l10n.canceledClassBadge; // Np. "Zajęcia odwołane"
        default:
          return '';
      }
    }

    const FontWeight subTextWeight = FontWeight.normal;

    final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;

    // iOS glass: tinted semi-transparent gradient + backdrop blur + specular border
    final LinearGradient? iosGradient = isIOS && cardGradient != null
        ? LinearGradient(
            begin: cardGradient.begin,
            end: cardGradient.end,
            colors: cardGradient.colors
                .map((c) => c.withValues(alpha: 0.90))
                .toList(),
          )
        : null;
    final Color? iosColor = isIOS ? cardColor?.withValues(alpha: 0.90) : null;

    final cardContainer = Container(
      decoration: BoxDecoration(
        gradient: isIOS ? iosGradient : cardGradient,
        color: isIOS ? iosColor : cardColor,
        border: isIOS
            ? Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 0.5,
              )
            : null,
      ),
      child: ClipRRect(
        // ClipRRect, żeby paski nie wychodziły poza zaokrąglone rogi
        borderRadius: BorderRadius.circular(_cardRadius),
        child: Stack(
          children: [
            // --- TŁO Z PASKAMI DLA GODZIN REKTORSKICH ---
            if (isCanceledOrRector)
              Positioned.fill(
                child: CustomPaint(
                  painter: DiagonalStripesPainter(
                    color: isDarkMode
                        ? Colors.white.withValues(alpha: 0.03)
                        : Colors.black.withValues(alpha: 0.05),
                    stripeWidth: 1.5,
                    spacing: 12.0,
                  ),
                ),
              ),
            Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  // Górna część — tytuł, godzina, sala + opcjonalny pasek
                  // postępu. Tylko ona rozwija/zwija kartę: w rozwiniętej
                  // części są własne przyciski (notatka).
                  Semantics(
                    button: true,
                    expanded: expanded,
                    child: InkWell(
                    radius: 300.0,
                    onTap: switchExpanded,
                    splashColor: Colors.white.withValues(alpha: 0.2),
                    highlightColor: Colors.white.withValues(alpha: 0.08),
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Pastylka "Godziny rektorskie" nad tytułem zajęć — tylko dla zajęć z wykrytymi godzinami rektorskimi
                              if (isCanceledOrRector)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 2.0),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColor
                                          .rectorHoursBadge, // Półprzezroczyste tło pastylki
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.info,
                                          size: 14,
                                          color: Colors.white.withValues(
                                            alpha: 0.8,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          getBadgeText(),
                                          style: AppTextStyle.caption1.copyWith(
                                            color: Colors.white.withValues(
                                              alpha: 0.8,
                                            ),
                                            fontWeight: AppTextWeight.semibold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              // Wiersz: nazwa zajęć, ikona uwagi (tylko gdy
                              // plan uczelni ma uwagę) i strzałka rozwijania.
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 8,
                                children: [
                                  Expanded(
                                    child: Text(
                                      widget.name,
                                      style: AppTextStyle.title3Emphasized.copyWith(
                                        color: textColor,
                                        decoration: isCanceledOrRector
                                            ? TextDecoration.lineThrough
                                            : null,
                                        decorationColor: textColor,
                                        decorationThickness: 2.0,
                                      ),
                                    ),
                                  ),
                                  if (remark != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: _RemarkIcon(
                                        color: textColor,
                                        label: l10n.remarkIconLabel,
                                      ),
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: AnimatedRotation(
                                      turns: expanded ? 0.5 : 0.0,
                                      duration: _expandDuration,
                                      curve: _expandCurve,
                                      child: Icon(
                                        LucideIcons.chevronDown,
                                        size: 16,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              // Wiersz: godzina + sala. Jedna sala siedzi obok
                              // godziny; kilka sal (zajęcia w jednej z nich)
                              // schodzi do własnego wiersza jako pastylki —
                              // jeden ciąg „A,B,C,D" zawijał się na trzy
                              // linijki i zlewał z godziną.
                              // Pary ikona + tekst co 16 pt; przy długiej
                              // nazwie sali wiersz się zawija.
                              Wrap(
                                spacing: 16,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _MetaItem(
                                    icon: LucideIcons.clock,
                                    color: textColor,
                                    text: "${widget.timeFrom}–${widget.timeTo}",
                                    // Cyfry o stałej szerokości — godziny
                                    // kolejnych kart równają się w pionie.
                                    tabularFigures: true,
                                  ),
                                  if (rooms.length <= 1)
                                    _MetaItem(
                                      icon: LucideIcons.mapPin,
                                      color: textColor,
                                      text: rooms.isEmpty
                                          ? l10n.roomNaN
                                          : rooms.first,
                                    ),
                                ],
                              ),
                              if (rooms.length > 1) ...[
                                const SizedBox(height: 6),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 5,
                                  children: [
                                    // top: 2 centruje pinezkę z pierwszą
                                    // linią tekstu.
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Icon(
                                        LucideIcons.mapPin,
                                        size: 16,
                                        color: textColor,
                                      ),
                                    ),
                                    // Linia na budynek: „Willowa – B1 117,
                                    // B4 104, 107" — patrz [groupRoomsByBuilding].
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          for (final line
                                              in groupRoomsByBuilding(rooms))
                                            Text(
                                              line,
                                              style: AppTextStyle.subheadline
                                                  .copyWith(
                                                    color: textColor,
                                                    fontWeight: subTextWeight,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              // Pasek notatki usera: pierwsza linia treści.
                              // Część górnej sekcji — tap rozwija kartę.
                              if (note != null)
                                _NoteBar(
                                  text: note.text,
                                  color: detailsBoxColor,
                                  textColor: textColor,
                                ),
                            ],
                          ),
                        ),
                        // Pasek postępu na dole górnej sekcji — widoczny tylko gdy zajęcia trwają
                        if (isInProgress)
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            height: 5,
                            child: Stack(
                              children: [
                                // Tło paska (półprzezroczyste)
                                Container(color: trackColor),
                                // Wypełnienie paska animowane przy każdej zmianie _progress
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TweenAnimationBuilder<double>(
                                    duration: const Duration(milliseconds: 800),
                                    curve: Curves.easeOutCubic,
                                    tween: Tween<double>(
                                      begin: 0.0,
                                      end: _progress,
                                    ),
                                    builder: (context, value, child) {
                                      return FractionallySizedBox(
                                        widthFactor: value,
                                        child: Container(
                                          color: progressBarFillColor,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    ),
                  ),
                    // Rozwijana sekcja szczegółów
                    AnimatedSize(
                      duration: _expandDuration,
                      curve: _expandCurve,
                      child: expanded
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    height: 1,
                                    margin: const EdgeInsets.only(bottom: 10),
                                    color: separatorColor,
                                  ),
                                  // left: 4 wyrównuje ikonę z górną częścią
                                  // karty (padding 16 vs 12).
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: _MetaItem(
                                      icon: LucideIcons.calendar,
                                      color: textColor,
                                      text:
                                          "${l10n.lengthLabel}: ${formatDuration(widget.duration, l10n)}",
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  LectureInfoBox(
                                    color: detailsBoxColor,
                                    textColor: textColor,
                                    title: l10n.additionalInformation,
                                    children: [
                                      if (AppModeManager.current ==
                                          AppMode.lecturer) ...[
                                        DescriptionItem(
                                          icon: LucideIcons.users,
                                          color: AppColor.systemGreen,
                                          textColor: textColor,
                                          name: l10n.groupWithTypeLabel(
                                            classTypeLabel(
                                              classTypeOf(widget.group),
                                              l10n,
                                            ),
                                          ),
                                          content: longToShort(widget.group),
                                        ),
                                        if (widget.year != null)
                                          DescriptionItem(
                                            icon: LucideIcons.graduationCap,
                                            color: AppColor.systemBlue,
                                            textColor: textColor,
                                            name: l10n.yearLabel,
                                            content: l10n.studyYear(
                                              widget.year!,
                                            ),
                                          ),
                                        if (widget.degreeLevel != null)
                                          DescriptionItem(
                                            icon: LucideIcons.award,
                                            color: AppColor.systemOrange,
                                            textColor: textColor,
                                            name: l10n.degreeLevelLabel,
                                            content: widget.degreeLevel!,
                                          ),
                                        if (widget.programName != null)
                                          DescriptionItem(
                                            icon: LucideIcons.bookOpen,
                                            color: AppColor.systemPurple,
                                            textColor: textColor,
                                            name: l10n.fieldLabel,
                                            content: widget.programName!,
                                          ),
                                      ] else ...[
                                        DescriptionItem(
                                          icon: LucideIcons.user,
                                          color: AppColor.systemBlue,
                                          textColor: textColor,
                                          name: l10n.professorLabel,
                                          content:
                                              widget.professor ??
                                              l10n.professorNaN,
                                        ),
                                        DescriptionItem(
                                          icon: LucideIcons.users,
                                          color: AppColor.systemGreen,
                                          textColor: textColor,
                                          name: l10n.groupWithTypeLabel(
                                            classTypeLabel(
                                              classTypeOf(widget.group),
                                              l10n,
                                            ),
                                          ),
                                          content: longToShort(widget.group),
                                        ),
                                      ],
                                      // Uwaga z planu uczelni (nie notatka
                                      // usera) — u studenta i u wykładowcy.
                                      DescriptionItem(
                                        icon: LucideIcons.stickyNote,
                                        color: AppColor.systemYellow,
                                        iconColor: Colors.black,
                                        textColor: textColor,
                                        name: l10n.remarksLabel,
                                        content: remark ?? l10n.remarksEmpty,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  // Notatka usera: pole „Moja notatka" albo
                                  // „Dodaj notatkę" — oba otwierają edytor
                                  // i nie zwijają karty.
                                  if (note != null)
                                    LectureInfoBox(
                                      color: detailsBoxColor,
                                      textColor: textColor,
                                      title: note.isOneOff
                                          ? l10n.noteOneOffTitle
                                          : l10n.noteMyNote,
                                      onTap: () => _openNoteEditor(noteDot),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        spacing: 5,
                                        children: [
                                          Icon(
                                            LucideIcons.pencil,
                                            size: 13,
                                            color: textColor,
                                          ),
                                          Text(
                                            l10n.editButton,
                                            style: AppTextStyle
                                                .caption1Emphasized
                                                .copyWith(color: textColor),
                                          ),
                                        ],
                                      ),
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            12,
                                            4,
                                            12,
                                            8,
                                          ),
                                          child: Text(
                                            note.text,
                                            style: AppTextStyle.subheadline
                                                .copyWith(color: textColor),
                                          ),
                                        ),
                                      ],
                                    )
                                  else
                                    Semantics(
                                      button: true,
                                      child: AppPressable(
                                        color: detailsBoxColor,
                                        shape: LectureInfoBox.shape,
                                        onTap: () => _openNoteEditor(noteDot),
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minHeight: 48,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            spacing: 6,
                                            children: [
                                              Icon(
                                                LucideIcons.plus,
                                                size: 18,
                                                color: textColor,
                                              ),
                                              Flexible(
                                                child: Text(
                                                  l10n.noteAdd,
                                                  style: AppTextStyle
                                                      .subheadlineEmphasized
                                                      .copyWith(
                                                        color: textColor,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // Bez własnego marginesu — odstępy między kartami ustawia lista.
    return ClipRRect(
      borderRadius: BorderRadius.circular(_cardRadius),
      child: isIOS
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: cardContainer,
            )
          : cardContainer,
    );
  }
}

// Pastylka jednej sali na karcie z kilkoma salami. Kolory pochodne od koloru
// tekstu karty, jak reszta elementów — na pastelu ciemnieje, nie bieleje.

/// Para ikona + tekst w wierszu danych karty (godzina, sala, czas trwania).
class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.color,
    required this.text,
    this.tabularFigures = false,
  });

  final IconData icon;
  final Color color;
  final String text;
  final bool tabularFigures;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Icon(icon, size: 16, color: color),
        Flexible(
          child: Text(
            text,
            style: AppTextStyle.subheadline.copyWith(
              color: color,
              fontFeatures: tabularFigures
                  ? const [FontFeature.tabularFigures()]
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// Ikona uwagi z planu uczelni: wypełnione kółko 18 pt w kolorze tekstu karty
/// z kontrastowym „i". Nie jest osobnym przyciskiem — tap idzie w kartę.
class _RemarkIcon extends StatelessWidget {
  const _RemarkIcon({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final glyph = color.computeLuminance() > 0.5
        ? const Color(0xFF1C1C1E)
        : Colors.white;
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          // Ikona, nie tekst: nie rośnie z czcionką systemu, inaczej
          // wychodzi poza kółko 18 pt.
          child: Text(
            'i',
            textScaler: TextScaler.noScaling,
            style: AppTextStyle.caption1Emphasized.copyWith(
              color: glyph,
              height: 1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pasek notatki na zwiniętej karcie: ikona i pierwsza linia treści,
/// ucięta wielokropkiem. Tylko na kartach, do których user ma notatkę.
class _NoteBar extends StatelessWidget {
  const _NoteBar({
    required this.text,
    required this.color,
    required this.textColor,
  });

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        spacing: 8,
        children: [
          Icon(LucideIcons.notebookPen, size: 16, color: textColor),
          Expanded(
            child: Text(
              // Pierwsza linia — reszta jest w polu „Moja notatka".
              text.split('\n').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote.copyWith(color: textColor),
            ),
          ),
        ],
      ),
    );
  }
}
