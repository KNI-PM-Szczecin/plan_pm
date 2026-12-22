// Notatki usera do zajęć: klucz pary przedmiot + typ zajęć oraz zapis i
// odczyt z SharedPreferences. Notatka „tylko te zajęcia" to wyjątek jednego
// terminu — przy nim zastępuje notatkę do wszystkich zajęć.
import 'dart:convert';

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

  group('notatka do jednych zajęć', () {
    final wednesday = LectureOccurrence(
      day: DateTime(2026, 12, 9, 10, 15),
      startTime: '10:15',
    );
    final nextWeek = LectureOccurrence(
      day: DateTime(2026, 12, 16),
      startTime: '10:15',
    );
    const recurring = LectureNote(
      subject: 'Elektrotechnika',
      classType: GroupKind.labs,
      text: 'Fartuch',
    );
    final oneOff = LectureNote(
      subject: 'Elektrotechnika',
      classType: GroupKind.labs,
      text: 'Kolokwium',
      occurrence: wednesday,
    );

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('termin ma własny klucz, inny dla każdego terminu', () {
      expect(oneOff.key, isNot(recurring.key));
      expect(
        lectureOccurrenceNoteKey('Elektrotechnika', GroupKind.labs, nextWeek),
        isNot(oneOff.key),
      );
      expect(wednesday.id, '2026-12-09 10:15');
    });

    test('przy swoim terminie wyjątek zastępuje notatkę do wszystkich, '
        'przy innych nie', () async {
      final notes = LectureNotesNotifier();
      await notes.save(recurring);
      await notes.save(oneOff);

      expect(
        notes.noteForLecture('Elektrotechnika', GroupKind.labs, wednesday)?.text,
        'Kolokwium',
      );
      expect(
        notes.noteForLecture('Elektrotechnika', GroupKind.labs, nextWeek)?.text,
        'Fartuch',
      );
      expect(
        notes.noteForLecture('Elektrotechnika', GroupKind.labs, null)?.text,
        'Fartuch',
      );
    });

    test('zapis z replacing usuwa zastępowaną notatkę', () async {
      final notes = LectureNotesNotifier();
      await notes.save(oneOff);
      await notes.save(recurring, replacing: oneOff.key);
      expect(notes.value.keys, [recurring.key]);
    });

    test('termin przetrwa ponowne wczytanie', () async {
      final notes = LectureNotesNotifier();
      await notes.save(oneOff);

      final reloaded = LectureNotesNotifier();
      await reloaded.loadFromPrefs();
      expect(reloaded.noteFor(oneOff.key)?.occurrence, wednesday);
    });

    test('zapis sprzed terminów czyta się jako notatka do wszystkich zajęć',
        () async {
      SharedPreferences.setMockInitialValues({
        'lecture_notes': jsonEncode([
          {'subject': 'Fizyka', 'classType': 'labs', 'text': 'Stary zapis'},
        ]),
      });
      final notes = LectureNotesNotifier();
      await notes.loadFromPrefs();
      final note = notes.noteFor(lectureNoteKey('Fizyka', GroupKind.labs));
      expect(note?.text, 'Stary zapis');
      expect(note?.isOneOff, isFalse);
    });

    test('uszkodzony termin pomija wpis, nie robi z niego notatki do '
        'wszystkich zajęć', () async {
      SharedPreferences.setMockInitialValues({
        'lecture_notes': jsonEncode([
          {'subject': 'Fizyka', 'classType': 'labs', 'text': 'Do wszystkich'},
          {
            'subject': 'Fizyka',
            'classType': 'labs',
            'text': 'Zepsuty',
            'occurrence': 'jutro',
          },
        ]),
      });
      final notes = LectureNotesNotifier();
      await notes.loadFromPrefs();
      expect(notes.value.values.single.text, 'Do wszystkich');
    });
  });
}
