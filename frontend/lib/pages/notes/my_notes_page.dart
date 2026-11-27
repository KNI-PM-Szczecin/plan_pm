// „Moje notatki" (makieta 10h): wszystkie notatki usera w jednym miejscu,
// wejście z menu bocznego. Dwie sekcje: „W planie" — notatki, których para
// przedmiot + typ zajęć występuje w planie aktywnego szablonu (cały plan
// wczytany do SQLite), i „Poza planem" — pozostałe, np. po zmianie grup,
// żeby nie przepadły bez śladu. Tap w wiersz otwiera edytor notatki.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/api/models/lecture_model.dart';
import 'package:plan_pm/global/models/lecture_note.dart';
import 'package:plan_pm/global/notifiers/lecture_notes_notifier.dart';
import 'package:plan_pm/global/theme/colors.dart';
import 'package:plan_pm/global/widgets/app_grouped_page.dart';
import 'package:plan_pm/global/widgets/app_grouped_section.dart';
import 'package:plan_pm/global/widgets/app_list_row.dart';
import 'package:plan_pm/global/widgets/app_section.dart';
import 'package:plan_pm/global/widgets/app_state_card.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/lectures/utils/lecture_utils.dart';
import 'package:plan_pm/pages/notes/note_editor_sheet.dart';
import 'package:plan_pm/service/database_service.dart';
import 'package:plan_pm/service/group_categories.dart';

class MyNotesPage extends StatelessWidget {
  const MyNotesPage({super.key});

  /// Klucze notatek, które mają zajęcia w planie.
  static Set<String> _keysInPlan(List<LectureModel> lectures) => {
    for (final lecture in lectures)
      lectureNoteKey(lecture.name, classTypeOf(lecture.group)),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final database = DatabaseService.instance;
    return FutureBuilder<List<LectureModel>>(
      future: database.fetchLectures(),
      initialData: database.lastLectures,
      builder: (context, snapshot) {
        final inPlanKeys = _keysInPlan(snapshot.data ?? const []);
        return ValueListenableBuilder<Map<String, LectureNote>>(
          valueListenable: lectureNotesNotifier,
          builder: (context, notes, _) {
            final sorted = notes.values.toList()
              ..sort(
                (a, b) => normalizeSubjectName(
                  a.subject,
                ).compareTo(normalizeSubjectName(b.subject)),
              );
            final inPlan = [
              for (final note in sorted)
                if (inPlanKeys.contains(note.key)) note,
            ];
            final outsidePlan = [
              for (final note in sorted)
                if (!inPlanKeys.contains(note.key)) note,
            ];

            return AppGroupedPage(
              title: l10n.myNotesTitle,
              children: [
                if (notes.isEmpty)
                  AppStateCard(
                    icon: LucideIcons.notebookPen,
                    title: l10n.myNotesEmpty,
                  ),
                if (inPlan.isNotEmpty)
                  AppSection(
                    header: l10n.myNotesInPlan,
                    footer: outsidePlan.isEmpty ? l10n.myNotesFooter : null,
                    child: _NotesList(notes: inPlan, dot: AppColor.primary),
                  ),
                if (outsidePlan.isNotEmpty)
                  AppSection(
                    header: l10n.myNotesOutsidePlan,
                    footer: l10n.myNotesFooter,
                    child: _NotesList(
                      notes: outsidePlan,
                      dot: AppColor.systemGray,
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _NotesList extends StatelessWidget {
  const _NotesList({required this.notes, required this.dot});

  final List<LectureNote> notes;

  /// Kolor kropki: akcent w planie, szary poza planem. Karta nie ma stałego
  /// koloru przedmiotu (gradient zależy od pozycji w dniu), więc tu go nie
  /// udajemy.
  final Color dot;

  /// Wcięcie separatora pod tekstem: padding 16 + kropka 12 + odstęp 12.
  static const double _dividerIndent = 40;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppGroupedSection(
      dividerIndent: _dividerIndent,
      children: [
        for (final note in notes)
          AppListRow(
            alignTop: true,
            leading: Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(top: 3),
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            label: classTypeLabel(note.classType, l10n),
            title: note.subject,
            subtitle: note.text,
            subtitleMaxLines: 2,
            accessory: AppListRowAccessory.chevron,
            onTap: () => showNoteEditor(
              context,
              subject: note.subject,
              classType: note.classType,
              dot: LinearGradient(colors: [dot, dot]),
            ),
          ),
      ],
    );
  }
}
