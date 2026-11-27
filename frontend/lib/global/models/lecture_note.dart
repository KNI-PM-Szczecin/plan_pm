// Notatka usera do zajęć — NIE mylić z uwagą z planu uczelni (pole `notes`
// zajęć, na karcie wiersz „Uwagi"). Notatkę pisze user, trzymamy ją tylko na
// telefonie ([LectureNotesNotifier]).
//
// Notatka jest przypięta do pary przedmiot + typ zajęć, np. „Elektrotechnika
// i elektronika" + laboratorium: pokazuje się przy każdych takich zajęciach,
// niezależnie od dnia, sali i prowadzącego, ale nie przy wykładzie z tego
// samego przedmiotu.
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

/// Nazwa przedmiotu do porównań: pojedyncze spacje, bez spacji na końcach,
/// małe litery.
String normalizeSubjectName(String subject) =>
    subject.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

class LectureNote {
  const LectureNote({
    required this.subject,
    required this.classType,
    required this.text,
  });

  /// Twardy limit treści.
  static const int maxLength = 500;

  /// Nazwa przedmiotu jak w planie — do wyświetlenia w „Moich notatkach",
  /// także gdy przedmiotu nie ma już w planie.
  final String subject;
  final GroupKind classType;
  final String text;

  String get key => lectureNoteKey(subject, classType);

  Map<String, dynamic> toJson() => {
    'subject': subject,
    'classType': classType.name,
    'text': text,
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
    return LectureNote(subject: subject, classType: type, text: text);
  }
}
