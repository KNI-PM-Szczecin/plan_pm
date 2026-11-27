// Notatki usera do zajęć: klucz pary przedmiot + typ zajęć oraz zapis i
// odczyt z SharedPreferences.
import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/global/models/lecture_note.dart';
import 'package:plan_pm/global/notifiers/lecture_notes_notifier.dart';
import 'package:plan_pm/service/group_categories.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('lectureNoteKey', () {
    test('laboratorium i wykład z jednego przedmiotu to różne notatki', () {
      expect(
        lectureNoteKey('Elektrotechnika', classTypeOf('L01/MiE/2024')),
        isNot(lectureNoteKey('Elektrotechnika', classTypeOf('A01/MiE/2024'))),
      );
    });

    test('każde laboratorium z przedmiotu ma ten sam klucz', () {
      expect(
        lectureNoteKey('Elektrotechnika', classTypeOf('L01/MiE/2024')),
        lectureNoteKey('Elektrotechnika', classTypeOf('L03/MiE/2024')),
      );
    });

    test('podwójna spacja i wielkość liter w nazwie nie zmieniają klucza', () {
      expect(
        lectureNoteKey(' Inżynieria  i bezpieczeństwo ', GroupKind.labs),
        lectureNoteKey('inżynieria i Bezpieczeństwo', GroupKind.labs),
      );
    });

    test('obieralne laboratorium dzieli klucz ze zwykłym laboratorium', () {
      expect(
        classTypeOf('P0L06/WIET/2024/2025 ZS'),
        classTypeOf('L01/WIET/2024'),
      );
    });
  });

  group('LectureNotesNotifier', () {
    const note = LectureNote(
      subject: 'Elektrotechnika i elektronika',
      classType: GroupKind.labs,
      text: '  Kolokwium 9.12  ',
    );

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('zapis przycina treść i przetrwa ponowne wczytanie', () async {
      final notes = LectureNotesNotifier();
      await notes.save(note);
      expect(notes.noteFor(note.key)?.text, 'Kolokwium 9.12');

      final reloaded = LectureNotesNotifier();
      await reloaded.loadFromPrefs();
      expect(reloaded.noteFor(note.key)?.text, 'Kolokwium 9.12');
      expect(reloaded.noteFor(note.key)?.subject, note.subject);
    });

    test('pusta treść nie jest zapisywana', () async {
      final notes = LectureNotesNotifier();
      await notes.save(
        const LectureNote(subject: 'X', classType: GroupKind.labs, text: ' '),
      );
      expect(notes.value, isEmpty);
    });

    test('treść ponad limit jest ucinana do 500 znaków', () async {
      final notes = LectureNotesNotifier();
      await notes.save(
        LectureNote(subject: 'X', classType: GroupKind.labs, text: 'a' * 600),
      );
      expect(
        notes.noteFor(lectureNoteKey('X', GroupKind.labs))?.text.length,
        LectureNote.maxLength,
      );
    });

    test('usunięcie znika od razu i po ponownym wczytaniu', () async {
      final notes = LectureNotesNotifier();
      await notes.save(note);
      var notified = false;
      notes.addListener(() => notified = true);
      await notes.delete(note.key);
      expect(notified, isTrue);
      expect(notes.noteFor(note.key), isNull);

      final reloaded = LectureNotesNotifier();
      await reloaded.loadFromPrefs();
      expect(reloaded.value, isEmpty);
    });

    test('uszkodzony zapis nie wywraca odczytu', () async {
      SharedPreferences.setMockInitialValues({'lecture_notes': '{nie json'});
      final notes = LectureNotesNotifier();
      await notes.loadFromPrefs();
      expect(notes.value, isEmpty);
    });
  });
}
