// Strona planu zajęć (makieta 2c) — data i wybór dnia pod paskiem tytułu,
// licznik i lista zajęć z bazy lokalnej. Wybrany dzień trzyma
// [LecturesDateController] (strzałki tygodnia są w pasku tytułu powłoki).
import 'package:flutter/material.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/utils/platform.dart';
import 'package:plan_pm/global/widgets/app_state_card.dart';
import 'package:plan_pm/global/widgets/official_schedule_note.dart';
import 'package:plan_pm/pages/lectures/utils/lectures_date_controller.dart';
import 'package:plan_pm/pages/lectures/widgets/day_selection.dart';
import 'package:plan_pm/pages/lectures/widgets/lecture.dart';
import 'package:plan_pm/pages/lectures/widgets/lecture_skeleton.dart';
import 'package:plan_pm/pages/templates/plan_templates_page.dart';
import 'package:plan_pm/service/cache_service.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:plan_pm/l10n/app_localizations.dart';

class LecturesPage extends StatefulWidget {
  const LecturesPage({super.key, required this.dateController});

  /// Wybrany dzień — wspólny ze strzałkami tygodnia w pasku tytułu powłoki.
  final LecturesDateController dateController;

  @override
  State<LecturesPage> createState() => _LecturesPageState();
}

class _LecturesPageState extends State<LecturesPage> {
  LecturesDateController get _dates => widget.dateController;

  DateTime get currentDate => _dates.currentDate;

  @override
  void initState() {
    super.initState();
    _dates.addListener(_onDateChanged);
    // Nowy plan w bazie (np. przełączony szablon) — przeczytaj ją od nowa.
    CacheService().lecturesRevision.addListener(_onDateChanged);
  }

  @override
  void didUpdateWidget(covariant LecturesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dateController != widget.dateController) {
      oldWidget.dateController.removeListener(_onDateChanged);
      widget.dateController.addListener(_onDateChanged);
    }
  }

  @override
  void dispose() {
    _dates.removeListener(_onDateChanged);
    CacheService().lecturesRevision.removeListener(_onDateChanged);
    super.dispose();
  }

  /// Zmiana dnia albo nowe dane w bazie — przebuduj (FutureBuilder czyta
  /// bazę od nowa przy każdym budowaniu).
  void _onDateChanged() => setState(() {});

  static const _animationDuration = Duration(milliseconds: 260);

  /// Lista wjeżdża w stronę ostatniej zmiany daty (dzień lub tydzień).
  Widget _slide(Widget child, Animation<double> animation, Key currentKey) {
    final incoming = child.key == currentKey;
    final dx = (incoming ? _dates.direction : -_dates.direction) * 0.12;
    return SlideTransition(
      position: Tween(
        begin: Offset(dx, 0),
        end: Offset.zero,
      ).animate(animation),
      child: FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final databaseService = DatabaseService.instance;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top,
            left: 16,
            right: 16,
            bottom: 14,
          ),
          child: DaySelection(controller: _dates),
        ),
        FutureBuilder<List<LectureModel>>(
          future: databaseService.fetchLectures(),
          // Ostatni odczyt (rozgrzany przy starcie): plan rysuje się od razu
          // z danymi; szkielet tylko na zimny start.
          initialData: databaseService.lastLectures,
          builder: (context, snapshot) {
            final Widget content;
            final Key contentKey;
            if (snapshot.hasError) {
              contentKey = const ValueKey('error');
              content = Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppStateCard(
                  color: AppColor.surfaceSecondary,
                  icon: LucideIcons.bug,
                  title: l10n.unexpectedError,
                  message: snapshot.error.toString(),
                ),
              );
            } else if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              contentKey = const ValueKey('loading');
              content = Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LectureListSkeleton(
                  count: 3,
                  header: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      l10n.lectureLength(3),
                      style: AppTextStyle.footnote.copyWith(
                        color: AppColor.labelSecondary,
                      ),
                    ),
                  ),
                ),
              );
            } else {
              // Klucz = wybrany dzień: odświeżenie danych tego samego dnia nie
              // animuje, zmiana dnia/tygodnia — tak.
              contentKey = ValueKey(DateUtils.dateOnly(currentDate));
              content = _buildDay(context, l10n, snapshot);
            }

            return Expanded(
              child: AnimatedSwitcher(
                duration: _animationDuration,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                transitionBuilder: (child, animation) =>
                    _slide(child, animation, contentKey),
                child: KeyedSubtree(key: contentKey, child: content),
              ),
            );
          },
        ),
      ],
    );
  }

  /// Zajęcia wybranego dnia: licznik i lista kart albo pusty stan.
  Widget _buildDay(
    BuildContext context,
    AppLocalizations l10n,
    AsyncSnapshot<List<LectureModel>> snapshot,
  ) {
    final unfilteredLectures = snapshot.data ?? [];

    final lectures = unfilteredLectures.where((lecture) {
      final lectureDate = lecture.date;
      return lectureDate.year == currentDate.year &&
          lectureDate.month == currentDate.month &&
          lectureDate.day == currentDate.day;
    }).toList();

    if (lectures.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            // Wejście do szablonów także w dniu bez zajęć.
            const _ListHeader(),
            AppStateCard(
              color: AppColor.surfaceSecondary,
              icon: LucideIcons.calendarX,
              title: l10n.todayDataNaN,
              message: l10n.lectureWigetHint,
            ),
            const OfficialScheduleNote(),
          ],
        ),
      );
    }

    final countLabel = l10n.lectureLength(lectures.length);
    return SizedBox.expand(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            _ListHeader(count: countLabel),
            Expanded(
              child: Skeletonizer(
                effect: const ShimmerEffect(
                  baseColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                ),
                enabled: snapshot.connectionState == ConnectionState.waiting,
                child: ListView.separated(
                  padding: EdgeInsets.only(
                    bottom:
                        kBottomNavigationBarHeight +
                        MediaQuery.of(context).padding.bottom,
                  ),
                  // +1: stopka z oficjalnym źródłem planu pod ostatnią kartą.
                  itemCount: lectures.length + 1,
                  separatorBuilder: (context, index) {
                    return const SizedBox(height: 12);
                  },
                  itemBuilder: (context, index) {
                    if (index == lectures.length) {
                      return const OfficialScheduleNote();
                    }
                    final lecture = lectures[index];
                    return Lecture(
                      idx: index,
                      isProgressable: DateUtils.isSameDay(
                        lecture.date,
                        DateTime.now(),
                      ),
                      name: lecture.name,
                      timeFrom: lecture.startTime,
                      timeTo: lecture.endTime,
                      location: lecture.location,
                      professor: lecture.professor,
                      group: lecture.group,
                      duration: lecture.duration,
                      programName: lecture.programName,
                      year: lecture.year,
                      degreeLevel: lecture.degreeLevel,
                      notes: lecture.notes,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wiersz nad listą zajęć: licznik (jak nagłówek [AppSection] — wersaliki na
/// iOS, zdanie w akcencie na Androidzie) i po prawej pigułka „Szablony".
class _ListHeader extends StatelessWidget {
  const _ListHeader({this.count});

  /// `null` w dniu bez zajęć — zostaje sama pigułka.
  final String? count;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    return Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: [
          Expanded(
            child: count == null
                ? const SizedBox.shrink()
                : Text(
                    isApplePlatform ? count.toUpperCase() : count,
                    style: isApplePlatform
                        ? AppTextStyle.footnote.copyWith(
                            color: AppColor.labelSecondary,
                          )
                        : AppTextStyle.footnoteEmphasized.copyWith(
                            color: AppColor.primary,
                          ),
                  ),
          ),
          const PlanTemplatesButton(),
        ],
      ),
    );
  }
}
