// Notatki usera do zajęć ([LectureNote]), po kluczu [lectureNoteKey].
// Zapis lokalny w SharedPreferences (jak pozostałe ustawienia), bez
// synchronizacji z serwerem — przetrwa restart i aktualizację aplikacji,
// znika z odinstalowaniem. Notatki są wspólne dla wszystkich szablonów planu.
//
// Karty zajęć słuchają notifiera, więc zapis i usunięcie od razu odświeżają
// wszystkie widoczne karty, bez przeładowania ekranu.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:plan_pm/global/models/lecture_note.dart';
import 'package:plan_pm/service/group_categories.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LectureNotesNotifier extends ValueNotifier<Map<String, LectureNote>> {
  static const String _key = 'lecture_notes';

  LectureNotesNotifier() : super(const {});

  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    final notes = <String, LectureNote>{};
    try {
      for (final entry in (jsonDecode(raw) as List)) {
        final note = LectureNote.fromJson(entry);
        if (note != null) notes[note.key] = note;
      }
    } on FormatException {
      return;
    } on TypeError {
      return;
    }
    value = Map.unmodifiable(notes);
  }

  LectureNote? noteFor(String key) => value[key];

  /// Notatka widoczna przy jednym terminie zajęć: „tylko te zajęcia", jeśli
  /// jest (wyjątek), w przeciwnym razie notatka do wszystkich zajęć pary.
  LectureNote? noteForLecture(
    String subject,
    GroupKind classType,
    LectureOccurrence? occurrence,
  ) {
    if (occurrence != null) {
      final oneOff =
          value[lectureOccurrenceNoteKey(subject, classType, occurrence)];
      if (oneOff != null) return oneOff;
    }
    return value[lectureNoteKey(subject, classType)];
  }

  /// Zapisuje treść po odcięciu białych znaków z obu końców (najwyżej
  /// [LectureNote.maxLength] znaków). Pusta treść nie jest zapisywana.
  ///
  /// [replacing] — klucz notatki, którą ten zapis zastępuje (zmiana zakresu
  /// w edytorze); usuwana w tym samym zapisie.
  Future<void> save(LectureNote note, {String? replacing}) async {
    final text = note.text.trim();
    if (text.isEmpty) return;
    final trimmed = note.copyWith(
      text: text.length > LectureNote.maxLength
          ? text.substring(0, LectureNote.maxLength)
          : text,
    );
    await _write({...value}
      ..remove(replacing)
      ..[trimmed.key] = trimmed);
  }

  Future<void> delete(String key) async {
    if (!value.containsKey(key)) return;
    await _write({...value}..remove(key));
  }

  Future<void> _write(Map<String, LectureNote> notes) async {
    value = Map.unmodifiable(notes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final note in notes.values) note.toJson()]),
    );
  }
}

/// Gotowy od razu (puste notatki), wczytywany w `main.dart` — jak
/// [sevenDayModeNotifier]; testy kart nie muszą go inicjalizować.
final LectureNotesNotifier lectureNotesNotifier = LectureNotesNotifier();
