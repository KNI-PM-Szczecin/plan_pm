// Notatka usera do zajęć — NIE mylić z uwagą z planu uczelni (pole `notes`
// zajęć, na karcie wiersz „Uwagi"). Notatkę pisze user, trzymamy ją tylko na
// telefonie ([LectureNotesNotifier]).
//
// Notatka jest przypięta do pary przedmiot + typ zajęć, np. „Elektrotechnika
// i elektronika" + laboratorium: pokazuje się przy każdych takich zajęciach,
// niezależnie od dnia, sali i prowadzącego, ale nie przy wykładzie z tego
// samego przedmiotu.
//
// Notatka „tylko te zajęcia" ([LectureNote.occurrence]) dotyczy jednego
// terminu tej pary (dzień + godzina rozpoczęcia) i działa jak wyjątek w
// kalendarzu: przy tym terminie zastępuje notatkę do wszystkich zajęć, przy
// pozostałych nic nie zmienia ([LectureNotesNotifier.noteForLecture]).
//
// Klucz pary ([lectureNoteKey]): plan nie ma identyfikatora przedmiotu (id
// zajęć jest inne dla każdego terminu), a typ zajęć nie jest osobnym polem —
// czytamy go z kodu grupy ([classTypeOf]: L01 → laboratorium, obieralne
// P0L06 → laboratorium). Nazwę normalizujemy (spacje, wielkość liter), bo
// uczelnia potrafi tę samą nazwę wpisać z podwójną spacją.
import 'package:plan_pm/service/group_categories.dart';

/// Stabilny klucz notatki: znormalizowana nazwa przedmiotu + typ zajęć.
String lectureNoteKey(String subject, GroupKind classType) =>
    '${normalizeSubjectName(subject)}|${classType.name}';

/// Klucz notatki do jednego terminu zajęć ([LectureOccurrence]).
String lectureOccurrenceNoteKey(
  String subject,
  GroupKind classType,
  LectureOccurrence occurrence,
) => '${lectureNoteKey(subject, classType)}|${occurrence.id}';

/// Nazwa przedmiotu do porównań: pojedyncze spacje, bez spacji na końcach,
/// małe litery.
String normalizeSubjectName(String subject) =>
    subject.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Jeden termin zajęć: dzień i godzina rozpoczęcia z planu (`HH:mm`). Plan
/// nie ma stałego id terminu (id zajęć zmienia się przy każdym syncu), a ta
/// para jest stała, dopóki uczelnia nie przesunie zajęć.
class LectureOccurrence {
  LectureOccurrence({required DateTime day, required this.startTime})
    : day = DateTime(day.year, day.month, day.day);

  final DateTime day;
  final String startTime;

  /// `2026-12-03 08:00` — część klucza i zapis w SharedPreferences.
  String get id =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')} $startTime';

  /// Początek zajęć — do sortowania notatek w „Moich notatkach".
  DateTime get start {
    final parts = startTime.split(':');
    return day.add(
      Duration(
        hours: int.tryParse(parts.first) ?? 0,
        minutes: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      ),
    );
  }

  static LectureOccurrence? tryParse(Object? id) {
    if (id is! String) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2}) (\d{1,2}:\d{2})$')
        .firstMatch(id);
    if (match == null) return null;
    return LectureOccurrence(
      day: DateTime(
        int.parse(match[1]!),
        int.parse(match[2]!),
        int.parse(match[3]!),
      ),
      startTime: match[4]!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LectureOccurrence && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class LectureNote {
  const LectureNote({
    required this.subject,
    required this.classType,
    required this.text,
    this.occurrence,
  });

  /// Twardy limit treści.
  static const int maxLength = 500;

  /// Nazwa przedmiotu jak w planie — do wyświetlenia w „Moich notatkach",
  /// także gdy przedmiotu nie ma już w planie.
  final String subject;
  final GroupKind classType;
  final String text;

  /// Termin, którego dotyczy notatka „tylko te zajęcia"; `null` = notatka do
  /// wszystkich zajęć pary.
  final LectureOccurrence? occurrence;

  bool get isOneOff => occurrence != null;

  String get key => occurrence == null
      ? lectureNoteKey(subject, classType)
      : lectureOccurrenceNoteKey(subject, classType, occurrence!);

  LectureNote copyWith({String? text}) => LectureNote(
    subject: subject,
    classType: classType,
    text: text ?? this.text,
    occurrence: occurrence,
  );

  Map<String, dynamic> toJson() => {
    'subject': subject,
    'classType': classType.name,
    'text': text,
    // Brak pola = notatka do wszystkich zajęć — tak zapisywały ją wersje
    // sprzed notatek do jednych zajęć, więc stary zapis czyta się bez zmian.
    if (occurrence != null) 'occurrence': occurrence!.id,
  };

  /// `null` dla uszkodzonego wpisu — taki pomijamy, zamiast tracić resztę.
  static LectureNote? fromJson(Object? json) {
    if (json is! Map) return null;
    final subject = json['subject'];
    final text = json['text'];
    final type = GroupKind.values
        .where((kind) => kind.name == json['classType'])
        .firstOrNull;
    if (subject is! String || text is! String || type == null) return null;
    final occurrence = LectureOccurrence.tryParse(json['occurrence']);
    // Uszkodzony termin: lepiej pominąć wpis, niż zrobić z niego notatkę do
    // wszystkich zajęć i nadpisać nią prawdziwą.
    if (json['occurrence'] != null && occurrence == null) return null;
    return LectureNote(
      subject: subject,
      classType: type,
      text: text,
      occurrence: occurrence,
    );
  }
}
