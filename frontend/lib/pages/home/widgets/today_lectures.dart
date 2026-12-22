// Widżet zajęć na dziś — pobiera zajęcia z SQLite i wyświetla najbliższe
// (maksymalnie 3) pogrupowane po dniu. Obsługuje pull-to-refresh przez
// [refreshNotifier]. Logika filtrowania wydzielona do [lecture_filters.dart].
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/service/cache_service.dart';
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/theme/typography.dart';
import 'package:plan_pm/global/utils/extensions.dart';
import 'package:plan_pm/global/widgets/app_state_card.dart';
import 'package:plan_pm/pages/home/widgets/home_section.dart';
import 'package:plan_pm/pages/lectures/widgets/lecture.dart';
import 'package:plan_pm/pages/lectures/widgets/lecture_skeleton.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:collection/collection.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/home/utils/lecture_filters.dart';

class TodayLectures extends StatefulWidget {
  final ValueNotifier<int>? refreshNotifier;

  const TodayLectures({super.key, this.refreshNotifier});

  @override
  State<TodayLectures> createState() => _TodayLecturesState();
}

class _TodayLecturesState extends State<TodayLectures> {
  late Future<List<LectureModel>> _lecturesFuture;
  late DateTime currentDate;
  List<LectureModel>? _cachedData;

  @override
  void initState() {
    super.initState();
    widget.refreshNotifier?.addListener(_refreshLectures);
    CacheService().lecturesRevision.addListener(_refreshLectures);
    _fetchData();
  }

  @override
  void dispose() {
    widget.refreshNotifier?.removeListener(_refreshLectures);
    CacheService().lecturesRevision.removeListener(_refreshLectures);
    super.dispose();
  }

  void _refreshLectures() {
    setState(() {
      _fetchData();
    });
  }

  void _fetchData() {
    currentDate = DateTime.now();
    // Ostatni odczyt z bazy (rozgrzany przy starcie) — pierwsza klatka rysuje
    // się już z danymi, szkielet zostaje na zimny start.
    _cachedData ??= DatabaseService.instance.lastLectures;
    _lecturesFuture = DatabaseService.instance.fetchLectures();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return HomeSection(
      title: l10n.recentLecture,
      child: FutureBuilder<List<LectureModel>>(
        future:
            _lecturesFuture, // Używamy zmiennej stanu z zainicjowanym zapytaniem
        builder: (context, snapshot) {
          if (snapshot.hasData) _cachedData = snapshot.data;

          if (snapshot.hasError && _cachedData == null) {
            return AppStateCard(
              color: AppColor.surfaceSecondary,
              icon: LucideIcons.bug,
              title: l10n.unexpectedError,
              message: snapshot.error.toString(),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              _cachedData == null) {
            return LectureListSkeleton(
              count: 2,
              header: _DayLabel(currentDate),
            );
          }
          final unfilteredLectures = snapshot.data ?? _cachedData ?? [];
          if (unfilteredLectures.isEmpty) {
            return AppStateCard(
              color: AppColor.surfaceSecondary,
              icon: LucideIcons.calendarX,
              title: l10n.todayLecturesNaN,
              message: l10n.lectureWigetHint,
            );
          }

          final lectures = getClosestLectures(unfilteredLectures, currentDate);

          if (lectures.isEmpty) {
            return AppStateCard(
              color: AppColor.surfaceSecondary,
              icon: LucideIcons.calendarX,
              title: l10n.todayLecturesNaN,
              message: l10n.lectureWigetHint,
            );
          }

          int idx = 0;
          // Group those lectures by date
          Map<DateTime, List<LectureModel>> groups = groupBy(
            lectures,
            (lecture) => DateTime(
              lecture.date.year,
              lecture.date.month,
              lecture.date.day,
            ),
          );
          return Column(
            spacing: 10,
            children: [
              Skeletonizer(
                effect: lectureSkeletonEffect,
                enabled: snapshot.connectionState == ConnectionState.waiting,
                child: ListView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: groups.keys.length,
                  itemBuilder: (context, index) {
                    final lectures = groups[groups.keys.toList()[index]];
                    final now = DateTime.now();
                    final lecturesWidgets = lectures!.map((lecture) {
                      final bool isToday = DateUtils.isSameDay(
                        lecture.date,
                        now,
                      );
                      return Lecture(
                        idx: idx++,
                        isProgressable: isToday,
                        name: lecture.name,
                        timeFrom: lecture.startTime,
                        timeTo: lecture.endTime,
                        location: lecture.location,
                        professor: lecture.professor,
                        group: lecture.group,
                        duration: lecture.duration,
                      date: lecture.date,
                        programName: lecture.programName,
                        year: lecture.year,
                        degreeLevel: lecture.degreeLevel,
                        notes: lecture.notes,
                      );
                    }).toList();

                    // Karty nie mają własnego marginesu — odstępy ustawiamy
                    // tu: 8 pt od daty, 12 pt między kartami, 16 pt między dniami.
                    return Padding(
                      padding: EdgeInsets.only(top: index == 0 ? 0 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          _DayLabel(groups.keys.toList()[index]),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: lecturesWidgets,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Data dnia nad jego kartami. Wcięta jak nagłówek sekcji ([HomeSection]) —
/// stoi w jednej linii z „Twoje 3 najbliższe zajęcia", nie z krawędzią karty.
/// Pełne nazwy, bez skrótów z kropkami i bez roku — jak data w Zajęciach.
class _DayLabel extends StatelessWidget {
  const _DayLabel(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        DateFormat.MMMMEEEEd(
          Localizations.localeOf(context).toLanguageTag(),
        ).format(date).toCapitalizedFirst,
        style: AppTextStyle.subheadline.copyWith(
          color: AppColor.labelSecondary,
        ),
      ),
    );
  }
}
