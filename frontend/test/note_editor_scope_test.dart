// Przełącznik zakresu w edytorze notatki: „Tylko te zajęcia" zapisuje
// wyjątek dla terminu i nie rusza notatki do wszystkich zajęć, „Wszystkie
// zajęcia" zapisuje notatkę pary i zdejmuje wyjątek tego terminu.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:plan_pm/global/models/lecture_note.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/global/widgets/app_segmented_control.dart';
import 'package:plan_pm/l10n/app_localizations.dart';
import 'package:plan_pm/pages/notes/note_editor_sheet.dart';
import 'package:plan_pm/service/group_categories.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _subject = 'Elektrotechnika';
final _occurrence = LectureOccurrence(
  day: DateTime(2026, 12, 9),
  startTime: '10:15',
);
const _recurring = LectureNote(
  subject: _subject,
  classType: GroupKind.labs,
  text: 'Fartuch',
);
final _oneOff = LectureNote(
  subject: _subject,
  classType: GroupKind.labs,
  text: 'Kolokwium',
  occurrence: _occurrence,
);

Future<void> _openEditor(
  WidgetTester tester, {
  LectureOccurrence? occurrence,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('pl'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showNoteEditor(
              context,
              subject: _subject,
              classType: GroupKind.labs,
              occurrence: occurrence,
              dot: const LinearGradient(colors: [Colors.red, Colors.blue]),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  // Wpisanie treści włącza ✓ dopiero po przebudowie.
  await tester.pump();
  await tester.tap(find.byIcon(LucideIcons.check));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => accentColorNotifier = AccentColorNotifier());

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    lectureNotesNotifier.value = const {};
  });

  testWidgets('nowa notatka domyślnie dotyczy wszystkich zajęć', (
    tester,
  ) async {
    await _openEditor(tester, occurrence: _occurrence);
    expect(
      tester
          .widget<AppSegmentedControl<bool>>(
            find.byType(AppSegmentedControl<bool>),
          )
          .selected,
      isFalse,
    );
    await tester.enterText(find.byType(TextField), 'Fartuch');
    await _save(tester);
    expect(lectureNotesNotifier.value.keys, [_recurring.key]);
  });

  testWidgets('„Tylko te zajęcia" dodaje wyjątek, notatka do wszystkich '
      'zostaje', (tester) async {
    await lectureNotesNotifier.save(_recurring);
    await _openEditor(tester, occurrence: _occurrence);
    expect(find.text('Fartuch'), findsOneWidget);

    await tester.tap(find.text('Tylko te zajęcia'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('zastąpi notatkę do wszystkich zajęć'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Kolokwium');
    await _save(tester);

    expect(lectureNotesNotifier.noteFor(_recurring.key)?.text, 'Fartuch');
    expect(lectureNotesNotifier.noteFor(_oneOff.key)?.text, 'Kolokwium');
  });

  testWidgets('edytor otwiera wyjątek, a „Wszystkie zajęcia" go zdejmuje i '
      'zapisuje treść dla całej pary', (tester) async {
    await lectureNotesNotifier.save(_recurring);
    await lectureNotesNotifier.save(_oneOff);
    await _openEditor(tester, occurrence: _occurrence);
    expect(find.text('Kolokwium'), findsOneWidget);

    await tester.tap(find.text('Wszystkie zajęcia'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Zastąpi obecną notatkę do wszystkich zajęć'),
      findsOneWidget,
    );
    await _save(tester);

    expect(lectureNotesNotifier.value.keys, [_recurring.key]);
    expect(lectureNotesNotifier.noteFor(_recurring.key)?.text, 'Kolokwium');
  });

  testWidgets('sama zmiana zakresu też pyta o odrzucenie zmian', (
    tester,
  ) async {
    await lectureNotesNotifier.save(_recurring);
    await _openEditor(tester, occurrence: _occurrence);
    await tester.tap(find.text('Tylko te zajęcia'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(find.text('Odrzucić zmiany?'), findsOneWidget);
  });

  testWidgets('bez terminu (notatka z „Moich notatek") nie ma przełącznika', (
    tester,
  ) async {
    await lectureNotesNotifier.save(_recurring);
    await _openEditor(tester);
    expect(find.byType(AppSegmentedControl<bool>), findsNothing);
  });

  testWidgets('usunięcie wyjątku zostawia notatkę do wszystkich zajęć', (
    tester,
  ) async {
    await lectureNotesNotifier.save(_recurring);
    await lectureNotesNotifier.save(_oneOff);
    await _openEditor(tester, occurrence: _occurrence);

    await tester.tap(find.text('Usuń notatkę'));
    await tester.pumpAndSettle();
    expect(find.textContaining('zostanie usunięta'), findsOneWidget);
    expect(find.textContaining('śr., 9 gru, 10:15, zostanie'), findsOneWidget);
    await tester.tap(find.text('Usuń'));
    await tester.pumpAndSettle();

    expect(lectureNotesNotifier.value.keys, [_recurring.key]);
  });
}
